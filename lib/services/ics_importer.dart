import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../models/event.dart';
import '../utils.dart';
import 'csv_importer.dart';

/// 구글 캘린더 "내보내기" 파일(.ics, 또는 .ics가 든 .zip) 읽기
/// 반복 일정(RRULE)은 날짜별로 펼치고, 예외 날짜(EXDATE)와
/// 따로 수정된 회차(RECURRENCE-ID)를 반영한다.
class IcsImporter {
  static bool looksLikeIcs(String text) =>
      text.contains('BEGIN:VCALENDAR') || text.contains('BEGIN:VEVENT');

  static bool isZip(Uint8List b) =>
      b.length > 4 && b[0] == 0x50 && b[1] == 0x4B && b[2] == 0x03 && b[3] == 0x04;

  /// zip 안의 .ics / .csv / .txt 파일 내용
  static List<String> textsFromZip(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final out = <String>[];
    for (final f in archive.files) {
      if (!f.isFile) continue;
      final n = f.name.toLowerCase();
      if (!(n.endsWith('.ics') || n.endsWith('.csv') || n.endsWith('.txt'))) {
        continue;
      }
      final data = f.content as List<int>;
      out.add(CsvImporter.decode(Uint8List.fromList(data)));
    }
    return out;
  }

  /// 반복 일정을 펼치는 마지막 날 (내년 말까지)
  static DateTime get _hardLimit =>
      DateTime(DateTime.now().year + 1, 12, 31, 23, 59, 59);

  static ImportResult parse(String text) {
    final lines = _unfold(text);
    final events = <_VEvent>[];
    final stack = <String>[];
    _VEvent? cur;

    for (final line in lines) {
      if (line.isEmpty) continue;
      final upper = line.toUpperCase();
      if (upper.startsWith('BEGIN:')) {
        final comp = upper.substring(6).trim();
        stack.add(comp);
        if (comp == 'VEVENT' && stack.length >= 1) cur = _VEvent();
        continue;
      }
      if (upper.startsWith('END:')) {
        final comp = upper.substring(4).trim();
        if (stack.isNotEmpty) stack.removeLast();
        if (comp == 'VEVENT' && cur != null) {
          events.add(cur);
          cur = null;
        }
        continue;
      }
      if (cur == null || stack.isEmpty || stack.last != 'VEVENT') continue;
      final p = _parseProp(line);
      if (p == null) continue;
      switch (p.name) {
        case 'UID':
          cur.uid = p.value.trim();
        case 'SUMMARY':
          cur.summary = _unescape(p.value).trim();
        case 'DESCRIPTION':
          cur.desc = _unescape(p.value).trim();
        case 'LOCATION':
          cur.loc = _unescape(p.value).trim();
        case 'DTSTART':
          cur.start = _parseTime(p.value, p.params);
        case 'DTEND':
          cur.end = _parseTime(p.value, p.params);
        case 'DURATION':
          cur.dur = _parseDuration(p.value);
        case 'RRULE':
          cur.rrule = p.value.trim();
        case 'EXDATE':
          for (final v in p.value.split(',')) {
            final t = _parseTime(v, p.params);
            if (t != null) cur.exdates.add(t);
          }
        case 'RECURRENCE-ID':
          cur.recurrenceId = _parseTime(p.value, p.params);
        case 'STATUS':
          cur.cancelled = p.value.trim().toUpperCase() == 'CANCELLED';
        case 'CLASS':
          cur.isPrivate = p.value.trim().toUpperCase() != 'PUBLIC';
      }
    }

    // 따로 수정·취소된 회차
    final overrides = <String, Set<String>>{};
    for (final e in events) {
      if (e.recurrenceId != null) {
        overrides.putIfAbsent(e.uid, () => {}).add(_occKey(e.recurrenceId!));
      }
    }

    final out = <CalEvent>[];
    var skipped = 0;
    final limit = _hardLimit;
    for (final e in events) {
      final st = e.start;
      if (st == null) {
        skipped++;
        continue;
      }
      if (e.cancelled) continue;

      if (e.rrule != null && e.recurrenceId == null) {
        final skip = <String>{
          ...e.exdates.map(_occKey),
          ...?overrides[e.uid],
        };
        final occ = _expand(st, e.rrule!, limit);
        for (final t in occ) {
          final it = _IcsTime(t, st.dateOnly);
          if (skip.contains(_occKey(it))) continue;
          out.add(_toEvent(e, it, out.length));
        }
      } else {
        out.add(_toEvent(e, st, out.length));
      }
    }
    return ImportResult(out, skipped);
  }

  // ───────── 변환 ─────────

  static CalEvent _toEvent(_VEvent e, _IcsTime occStart, int n) {
    final st = e.start!;
    final title = e.summary.isEmpty ? '(제목 없음)' : e.summary;
    if (occStart.dateOnly) {
      // 종료일은 미포함(exclusive)
      var spanDays = 0;
      if (e.end != null) {
        spanDays = dayNumber(e.end!.t) - dayNumber(st.t) - 1;
      } else if (e.dur != null) {
        spanDays = e.dur!.inDays - 1;
      }
      if (spanDays < 0) spanDays = 0;
      final sd = dateOnly(occStart.t);
      return CalEvent(
        id: 'i${e.uid}_${dayNumber(sd)}_$n',
        title: title,
        startDate: sd,
        endDate: fromDayNumber(dayNumber(sd) + spanDays),
        allDay: true,
        description: e.desc,
        location: e.loc,
        isPrivate: e.isPrivate,
        base: true,
        source: 'ics',
      );
    }
    Duration? len;
    if (e.end != null) {
      len = e.end!.t.difference(st.t);
    } else if (e.dur != null) {
      len = e.dur;
    }
    final ls = occStart.t;
    final sd = dateOnly(ls);
    var ed = sd;
    int? em;
    if (len != null && len.inMinutes > 0) {
      final le = ls.add(len);
      ed = dateOnly(le);
      em = le.hour * 60 + le.minute;
      if (em == 0 && dayNumber(ed) > dayNumber(sd)) {
        ed = fromDayNumber(dayNumber(ed) - 1);
        em = 1440;
      }
    }
    return CalEvent(
      id: 'i${e.uid}_${dayNumber(sd)}_${ls.hour * 60 + ls.minute}_$n',
      title: title,
      startDate: sd,
      endDate: ed,
      startMin: ls.hour * 60 + ls.minute,
      endMin: em,
      description: e.desc,
      location: e.loc,
      isPrivate: e.isPrivate,
      base: true,
      source: 'ics',
    );
  }

  static String _occKey(_IcsTime t) => t.dateOnly
      ? 'd${dayNumber(t.t)}'
      : 'd${dayNumber(t.t)}_${t.t.hour * 60 + t.t.minute}';

  // ───────── 반복 규칙 ─────────

  static const Map<String, int> _wd = {
    'MO': 1, 'TU': 2, 'WE': 3, 'TH': 4, 'FR': 5, 'SA': 6, 'SU': 7,
  };

  static List<DateTime> _expand(_IcsTime start, String rule, DateTime limit) {
    final r = <String, String>{};
    for (final part in rule.split(';')) {
      final i = part.indexOf('=');
      if (i > 0) r[part.substring(0, i).toUpperCase()] = part.substring(i + 1);
    }
    final freq = (r['FREQ'] ?? '').toUpperCase();
    final interval = int.tryParse(r['INTERVAL'] ?? '') ?? 1;
    final count = int.tryParse(r['COUNT'] ?? '');
    DateTime? until;
    if (r['UNTIL'] != null) {
      final u = _parseTime(r['UNTIL']!, const {});
      if (u != null) {
        until = u.dateOnly
            ? DateTime(u.t.year, u.t.month, u.t.day, 23, 59, 59)
            : u.t;
      }
    }
    final byday = <(int?, int)>[];
    for (final s in (r['BYDAY'] ?? '').split(',')) {
      final m = RegExp(r'^([+-]?\d+)?(MO|TU|WE|TH|FR|SA|SU)$')
          .firstMatch(s.trim().toUpperCase());
      if (m != null) {
        byday.add((m.group(1) == null ? null : int.parse(m.group(1)!), _wd[m.group(2)]!));
      }
    }
    List<int> ints(String? s) => (s ?? '')
        .split(',')
        .map((x) => int.tryParse(x.trim()))
        .whereType<int>()
        .toList();
    final bymonthday = ints(r['BYMONTHDAY']);
    final bymonth = ints(r['BYMONTH']);

    final st = start.t;
    DateTime at(int y, int m, int d) =>
        DateTime(y, m, d, st.hour, st.minute, st.second);
    final stop = until != null && until.isBefore(limit) ? until : limit;

    final res = <DateTime>[];
    var made = 0;
    bool add(DateTime t) {
      if (t.isBefore(st)) return true;
      if (t.isAfter(stop)) return false;
      res.add(t);
      made++;
      return count == null || made < count;
    }

    int daysIn(int y, int m) => DateTime(y, m + 1, 0).day;

    List<int> monthDays(int y, int m) {
      final dim = daysIn(y, m);
      final out = <int>[];
      if (byday.isNotEmpty) {
        for (final (ord, wd) in byday) {
          final first = DateTime(y, m, 1).weekday;
          final firstDay = 1 + (wd - first + 7) % 7;
          final all = <int>[for (var d = firstDay; d <= dim; d += 7) d];
          if (ord == null) {
            out.addAll(all);
          } else if (ord > 0 && ord <= all.length) {
            out.add(all[ord - 1]);
          } else if (ord < 0 && -ord <= all.length) {
            out.add(all[all.length + ord]);
          }
        }
      } else if (bymonthday.isNotEmpty) {
        for (final d in bymonthday) {
          final day = d < 0 ? dim + 1 + d : d;
          if (day >= 1 && day <= dim) out.add(day);
        }
      } else if (st.day <= dim) {
        out.add(st.day);
      }
      out.sort();
      return out.toSet().toList()..sort();
    }

    const maxPeriods = 20000;
    switch (freq) {
      case 'DAILY':
        for (var k = 0; k < maxPeriods; k++) {
          final d = DateTime(st.year, st.month, st.day + k * interval);
          if (d.isAfter(stop)) break;
          if (bymonth.isNotEmpty && !bymonth.contains(d.month)) continue;
          if (byday.isNotEmpty && !byday.any((b) => b.$2 == d.weekday)) continue;
          if (!add(at(d.year, d.month, d.day))) break;
        }
      case 'WEEKLY':
        final wds = byday.isEmpty
            ? [st.weekday]
            : (byday.map((b) => b.$2).toSet().toList()..sort());
        final weekStart = DateTime(st.year, st.month, st.day - (st.weekday - 1));
        outer:
        for (var k = 0; k < maxPeriods; k++) {
          final base = DateTime(
              weekStart.year, weekStart.month, weekStart.day + k * interval * 7);
          if (base.isAfter(stop)) break;
          for (final wd in wds) {
            final d = DateTime(base.year, base.month, base.day + wd - 1);
            if (!add(at(d.year, d.month, d.day))) break outer;
          }
        }
      case 'MONTHLY':
        outer:
        for (var k = 0; k < maxPeriods; k++) {
          final first = DateTime(st.year, st.month + k * interval, 1);
          if (first.isAfter(stop)) break;
          if (bymonth.isNotEmpty && !bymonth.contains(first.month)) continue;
          for (final d in monthDays(first.year, first.month)) {
            if (!add(at(first.year, first.month, d))) break outer;
          }
        }
      case 'YEARLY':
        outer:
        for (var k = 0; k < maxPeriods; k++) {
          final y = st.year + k * interval;
          if (DateTime(y, 1, 1).isAfter(stop)) break;
          final months = bymonth.isEmpty ? [st.month] : (bymonth.toList()..sort());
          for (final m in months) {
            final days = (byday.isEmpty && bymonthday.isEmpty)
                ? (st.day <= daysIn(y, m) ? [st.day] : <int>[])
                : monthDays(y, m);
            for (final d in days) {
              if (!add(at(y, m, d))) break outer;
            }
          }
        }
      default:
        res.add(st);
    }
    return res;
  }

  // ───────── 텍스트 처리 ─────────

  static List<String> _unfold(String text) {
    final raw = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    final out = <String>[];
    for (final l in raw) {
      if ((l.startsWith(' ') || l.startsWith('\t')) && out.isNotEmpty) {
        out[out.length - 1] += l.substring(1);
      } else {
        out.add(l);
      }
    }
    return out;
  }

  static _Prop? _parseProp(String line) {
    var inQ = false;
    var colon = -1;
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (c == '"') inQ = !inQ;
      if (c == ':' && !inQ) {
        colon = i;
        break;
      }
    }
    if (colon < 0) return null;
    final left = line.substring(0, colon);
    final value = line.substring(colon + 1);
    final parts = left.split(';');
    final params = <String, String>{};
    for (final p in parts.skip(1)) {
      final i = p.indexOf('=');
      if (i > 0) {
        params[p.substring(0, i).toUpperCase()] =
            p.substring(i + 1).replaceAll('"', '');
      }
    }
    return _Prop(parts.first.toUpperCase().trim(), params, value);
  }

  static String _unescape(String v) {
    final sb = StringBuffer();
    for (var i = 0; i < v.length; i++) {
      final c = v[i];
      if (c == '\\' && i + 1 < v.length) {
        final n = v[i + 1];
        if (n == 'n' || n == 'N') {
          sb.write('\n');
        } else {
          sb.write(n);
        }
        i++;
      } else {
        sb.write(c);
      }
    }
    return sb.toString();
  }

  /// 20250110 / 20250110T100000 / 20250110T010000Z
  static _IcsTime? _parseTime(String v, Map<String, String> params) {
    v = v.trim();
    final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?')
        .firstMatch(v);
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (m.group(4) == null || params['VALUE'] == 'DATE') {
      return _IcsTime(DateTime(y, mo, d), true);
    }
    final h = int.parse(m.group(4)!);
    final mi = int.parse(m.group(5)!);
    final s = int.tryParse(m.group(6) ?? '') ?? 0;
    if (m.group(7) != null) {
      return _IcsTime(DateTime.utc(y, mo, d, h, mi, s).toLocal(), false);
    }
    return _IcsTime(DateTime(y, mo, d, h, mi, s), false);
  }

  static Duration? _parseDuration(String v) {
    final m = RegExp(
            r'^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$')
        .firstMatch(v.trim());
    if (m == null) return null;
    int g(int i) => int.tryParse(m.group(i) ?? '') ?? 0;
    return Duration(
      days: g(2) * 7 + g(3),
      hours: g(4),
      minutes: g(5),
      seconds: g(6),
    );
  }
}

class _Prop {
  final String name;
  final Map<String, String> params;
  final String value;
  _Prop(this.name, this.params, this.value);
}

class _IcsTime {
  final DateTime t;
  final bool dateOnly;
  _IcsTime(this.t, this.dateOnly);
}

class _VEvent {
  String uid = '';
  String summary = '';
  String desc = '';
  String loc = '';
  _IcsTime? start;
  _IcsTime? end;
  Duration? dur;
  String? rrule;
  final List<_IcsTime> exdates = [];
  _IcsTime? recurrenceId;
  bool cancelled = false;
  bool isPrivate = false;
}
