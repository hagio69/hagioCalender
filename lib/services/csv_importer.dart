import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';

import '../models/event.dart';
import '../utils.dart';

class ImportResult {
  final List<CalEvent> events;
  final int skipped;

  ImportResult(this.events, this.skipped);

  /// 년도별 일정 개수
  Map<int, int> get countsByYear {
    final m = <int, int>{};
    for (final e in events) {
      m[e.startDate.year] = (m[e.startDate.year] ?? 0) + 1;
    }
    final keys = m.keys.toList()..sort();
    return {for (final k in keys) k: m[k]!};
  }
}

/// 구글 캘린더 형식 CSV
/// Subject, Start Date, Start Time, End Date, End Time, All Day Event,
/// Description, Location, Private
class CsvImporter {
  /// UTF-8(BOM 포함) → 실패하면 EUC-KR(엑셀 저장 파일)로 읽는다.
  static String decode(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      return utf8.decode(bytes.sublist(3), allowMalformed: true);
    }
    try {
      return utf8.decode(bytes);
    } on FormatException {
      try {
        return eucKr.decode(bytes);
      } catch (_) {
        return utf8.decode(bytes, allowMalformed: true);
      }
    }
  }

  /// 따옴표("...") 안의 콤마·줄바꿈을 처리하는 CSV 파서
  static List<List<String>> parseRows(String text) {
    final rows = <List<String>>[];
    var row = <String>[];
    final sb = StringBuffer();
    var inQuotes = false;
    var i = 0;
    while (i < text.length) {
      final c = text[i];
      if (inQuotes) {
        if (c == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            sb.write('"');
            i += 2;
            continue;
          }
          inQuotes = false;
          i++;
          continue;
        }
        sb.write(c);
        i++;
        continue;
      }
      if (c == '"') {
        inQuotes = true;
      } else if (c == ',') {
        row.add(sb.toString());
        sb.clear();
      } else if (c == '\n') {
        row.add(sb.toString());
        sb.clear();
        rows.add(row);
        row = <String>[];
      } else if (c != '\r') {
        sb.write(c);
      }
      i++;
    }
    if (sb.isNotEmpty || row.isNotEmpty) {
      row.add(sb.toString());
      rows.add(row);
    }
    return rows;
  }

  static ImportResult parse(String text) {
    final rows = parseRows(text)
        .where((r) => r.any((f) => f.trim().isNotEmpty))
        .toList();
    if (rows.isEmpty) return ImportResult([], 0);

    // 열 위치 (헤더가 있으면 헤더 이름으로 찾음)
    var idx = <String, int>{
      'subject': 0,
      'start date': 1,
      'start time': 2,
      'end date': 3,
      'end time': 4,
      'all day event': 5,
      'description': 6,
      'location': 7,
      'private': 8,
    };
    var startRow = 0;
    final header = rows.first
        .map((f) => f.replaceAll('\uFEFF', '').trim().toLowerCase())
        .toList();
    if (header.contains('subject') || header.contains('start date')) {
      final found = <String, int>{};
      for (final key in idx.keys) {
        final p = header.indexOf(key);
        if (p >= 0) found[key] = p;
      }
      idx = {...idx, ...found};
      startRow = 1;
    }

    final events = <CalEvent>[];
    var skipped = 0;
    for (var r = startRow; r < rows.length; r++) {
      final row = rows[r];
      String col(String key) {
        final i = idx[key]!;
        return i < row.length ? row[i].trim() : '';
      }

      final title = col('subject');
      final startDate = parseDate(col('start date'));
      if (startDate == null) {
        skipped++;
        continue;
      }
      var st = parseTime(col('start time'));
      var et = parseTime(col('end time'));
      final ed = parseDate(col('end date'));
      final allDay =
          col('all day event').toLowerCase() == 'true' || (st == null && et == null);

      var endDate = ed ?? startDate;
      if (allDay) {
        st = null;
        et = null;
      } else {
        // 종료 날짜 없이 종료 시간이 시작보다 빠르면 다음 날 종료(밤샘 근무 등)
        if (ed == null && st != null && et != null && et < st) {
          endDate = startDate.add(const Duration(days: 1));
        }
        // 다음 날 0:00 종료는 전날 24:00 종료로 처리
        if (et == 0 && dayNumber(endDate) > dayNumber(startDate)) {
          endDate = fromDayNumber(dayNumber(endDate) - 1);
          et = 1440;
        }
      }
      if (dayNumber(endDate) < dayNumber(startDate)) endDate = startDate;

      events.add(CalEvent(
        id: 'b${dayNumber(startDate)}_${r}_${events.length}',
        title: title.isEmpty ? '(제목 없음)' : title,
        startDate: startDate,
        endDate: endDate,
        allDay: allDay,
        startMin: st,
        endMin: et,
        description: col('description'),
        location: col('location'),
        isPrivate: col('private').toLowerCase() == 'true',
        base: true,
        source: 'csv',
      ));
    }
    return ImportResult(events, skipped);
  }

  /// 2025/01/10, 2025-01-10, 2025.1.10, 01/10/2025(미국식)
  static DateTime? parseDate(String s) {
    s = s.trim();
    if (s.isEmpty) return null;
    int y, m, d;
    final a = RegExp(r'^(\d{4})[./-]\s*(\d{1,2})[./-]\s*(\d{1,2})').firstMatch(s);
    final b = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{4})').firstMatch(s);
    if (a != null) {
      y = int.parse(a.group(1)!);
      m = int.parse(a.group(2)!);
      d = int.parse(a.group(3)!);
    } else if (b != null) {
      m = int.parse(b.group(1)!);
      d = int.parse(b.group(2)!);
      y = int.parse(b.group(3)!);
    } else {
      return null;
    }
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    return DateTime(y, m, d);
  }

  /// "10:00 AM", "0:30 PM", "08:00 AM", "13:00", "오후 3:10" → 분
  static int? parseTime(String s) {
    s = s.trim();
    if (s.isEmpty) return null;
    final m = RegExp(r'(오전|오후)?\s*(\d{1,2}):(\d{2})(?::\d{2})?\s*([AaPp][Mm])?')
        .firstMatch(s);
    if (m == null) return null;
    var h = int.parse(m.group(2)!);
    final mi = int.parse(m.group(3)!);
    String? ampm = m.group(4)?.toUpperCase();
    if (ampm == null && m.group(1) != null) {
      ampm = m.group(1) == '오전' ? 'AM' : 'PM';
    }
    if (ampm != null) {
      h = h % 12 + (ampm == 'PM' ? 12 : 0);
    }
    if (h > 24 || mi > 59) return null;
    return h * 60 + mi;
  }
}
