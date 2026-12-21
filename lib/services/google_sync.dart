import 'package:device_calendar/device_calendar.dart' as dc;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/event.dart';
import '../utils.dart';

/// 휴대폰에 동기화된 구글 캘린더(기기 캘린더 저장소)에서 일정 읽기
class GoogleSync {
  static const String _prefKey = 'sync_calendar_ids';
  final dc.DeviceCalendarPlugin _plugin = dc.DeviceCalendarPlugin();

  Future<bool> ensurePermission() async {
    var r = await _plugin.hasPermissions();
    if (r.data == true) return true;
    r = await _plugin.requestPermissions();
    return r.data == true;
  }

  Future<List<dc.Calendar>> calendars() async {
    final r = await _plugin.retrieveCalendars();
    return r.data?.toList() ?? [];
  }

  static bool isGoogle(dc.Calendar c) =>
      (c.accountType ?? '').toLowerCase().contains('google') ||
      (c.accountName ?? '').toLowerCase().contains('gmail');

  Future<List<String>?> savedIds() async {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(_prefKey);
  }

  Future<void> saveIds(List<String> ids) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_prefKey, ids);
  }

  /// 선택한 캘린더들의 [year]년 일정 (반복 일정은 하나씩 펼쳐서 옴)
  Future<List<CalEvent>> fetchYear(List<String> calendarIds, int year) async {
    final out = <CalEvent>[];
    final seen = <String>{};
    for (final id in calendarIds) {
      final r = await _plugin.retrieveEvents(
        id,
        dc.RetrieveEventsParams(
          startDate: DateTime(year, 1, 1),
          endDate: DateTime(year + 1, 1, 1),
        ),
      );
      for (final e in r.data ?? <dc.Event>[]) {
        final ce = convert(e, year);
        if (ce != null && seen.add(ce.id)) out.add(ce);
      }
    }
    return out;
  }

  static DateTime _utcDate(int ms) {
    final u = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    return DateTime(u.year, u.month, u.day);
  }

  static CalEvent? convert(dc.Event e, int year) {
    final s = e.start;
    if (s == null) return null;
    final sMs = s.millisecondsSinceEpoch;
    final eMs = (e.end ?? s).millisecondsSinceEpoch;
    final allDay = e.allDay ?? false;

    DateTime sd, ed;
    int? sm, em;
    if (allDay) {
      // Android: UTC 자정 시작, 다음 날 UTC 자정 종료(미포함)
      // iOS: 현지 자정 시작, 현지 23:59:59 종료
      sd = sMs % 86400000 == 0
          ? _utcDate(sMs)
          : dateOnly(DateTime.fromMillisecondsSinceEpoch(sMs));
      if (eMs % 86400000 == 0) {
        ed = fromDayNumber(dayNumber(_utcDate(eMs)) - 1);
      } else {
        final l = DateTime.fromMillisecondsSinceEpoch(eMs);
        ed = dateOnly(l);
        if (l.hour == 0 && l.minute == 0 && eMs > sMs) {
          ed = fromDayNumber(dayNumber(ed) - 1);
        }
      }
    } else {
      final ls = DateTime.fromMillisecondsSinceEpoch(sMs);
      final le = DateTime.fromMillisecondsSinceEpoch(eMs);
      sd = dateOnly(ls);
      ed = dateOnly(le);
      sm = ls.hour * 60 + ls.minute;
      em = le.hour * 60 + le.minute;
      if (em == 0 && dayNumber(ed) > dayNumber(sd)) {
        ed = fromDayNumber(dayNumber(ed) - 1);
        em = 1440;
      }
      if (eMs <= sMs) em = null;
    }
    if (dayNumber(ed) < dayNumber(sd)) ed = sd;
    if (sd.year != year) return null;

    final title = (e.title ?? '').trim();
    return CalEvent(
      id: 'g${e.calendarId}_${e.eventId}_$sMs',
      title: title.isEmpty ? '(제목 없음)' : title,
      startDate: sd,
      endDate: ed,
      allDay: allDay,
      startMin: sm,
      endMin: em,
      description: (e.description ?? '').trim(),
      location: (e.location ?? '').trim(),
      base: true,
      source: 'google',
    );
  }
}
