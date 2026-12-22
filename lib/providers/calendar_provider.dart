import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cal_theme.dart';
import '../models/event.dart';
import '../services/csv_importer.dart';
import '../services/holidays.dart';
import '../services/storage.dart';
import '../utils.dart';

class CalendarProvider extends ChangeNotifier {
  final EventStorage _storage = EventStorage();
  List<CalEvent> _events = [];
  Map<int, YearSource> _years = {};

  /// dayNumber → 그날 걸쳐 있는 일정들 (정렬됨)
  final Map<int, List<CalEvent>> _byDay = {};

  bool loaded = false;

  /// 앱 전체 글씨 크기 배율 (휴대폰 글꼴 크기 설정 대신 사용)
  double textScale = 1.0;
  static const double minScale = 0.8;
  static const double maxScale = 1.4;

  /// 디자인 테마
  String themeId = 'system';
  CalTheme customTheme = CalThemes.defaultCustom;

  CalTheme get theme {
    if (themeId == 'custom') return customTheme;
    for (final t in CalThemes.presets) {
      if (t.id == themeId) return t;
    }
    return CalThemes.system;
  }

  Future<void> setThemeId(String id) async {
    themeId = id;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('theme_id', id);
  }

  Future<void> setCustomTheme(CalTheme t) async {
    customTheme = t;
    themeId = 'custom';
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('custom_theme', jsonEncode(t.toJson()));
    await p.setString('theme_id', 'custom');
  }

  Future<void> setTextScale(double v) async {
    textScale = (v.clamp(minScale, maxScale) * 100).round() / 100;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setDouble('text_scale', textScale);
  }
  DateTime selected = dateOnly(DateTime.now());

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      textScale = p.getDouble('text_scale') ?? 1.0;
      themeId = p.getString('theme_id') ?? 'system';
      final ct = p.getString('custom_theme');
      if (ct != null) {
        customTheme = CalTheme.customFromJson(
            jsonDecode(ct) as Map<String, dynamic>);
      }
    } catch (_) {}
    final data = await _storage.load();
    _events = data.events;
    _years = data.years;
    _reindex();
    loaded = true;
    notifyListeners();
  }

  void _reindex() {
    _byDay.clear();
    for (final e in _events) {
      final s = dayNumber(e.startDate);
      var en = dayNumber(e.endDate);
      if (en < s) en = s;
      if (en - s > 366) en = s + 366;
      for (var n = s; n <= en; n++) {
        _byDay.putIfAbsent(n, () => []).add(e);
      }
    }
    for (final list in _byDay.values) {
      list.sort(compareEvents);
    }
  }

  void _changed() {
    _reindex();
    notifyListeners();
    _storage.save(List.of(_events), Map.of(_years));
  }

  /// 공휴일 + 일정
  List<CalEvent> eventsOn(DateTime d) {
    final h = Holidays.on(d);
    final list = _byDay[dayNumber(d)];
    if (list == null) return h;
    if (h.isEmpty) return list;
    return [...h, ...list];
  }

  void select(DateTime d) {
    final n = dateOnly(d);
    if (sameDay(n, selected)) return;
    selected = n;
    notifyListeners();
  }

  void upsert(CalEvent e) {
    final i = _events.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      _events[i] = e;
    } else {
      _events.add(e);
    }
    _changed();
  }

  void delete(String id) {
    _events.removeWhere((e) => e.id == id);
    _changed();
  }

  /// 년도별로 마지막에 불러온 출처 (최근 년도 먼저)
  List<MapEntry<int, YearSource>> get yearSources {
    final list = _years.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    return list;
  }

  /// 해당 년도 일정 개수 (CSV·구글·앱에서 추가한 일정 모두)
  int countYear(int year) =>
      _events.where((e) => e.startDate.year == year).length;

  /// 지정한 년도의 일정을 모두 지우고 새 일정으로 바꾼다.
  /// (동기화 또는 CSV 중 마지막에 불러온 것만 남음)
  int replaceYears(Set<int> years, List<CalEvent> events, String src) {
    _events.removeWhere((e) => years.contains(e.startDate.year));
    _events.addAll(events.where((e) => years.contains(e.startDate.year)));
    final now = DateTime.now();
    for (final y in years) {
      _years[y] = YearSource(src, now);
    }
    _changed();
    return events.length;
  }

  int applyImport(ImportResult r) =>
      replaceYears(r.countsByYear.keys.toSet(), r.events, 'csv');

  void deleteYear(int year) {
    _events.removeWhere((e) => e.startDate.year == year);
    _years.remove(year);
    _changed();
  }

  List<CalEvent> search(String q) {
    q = q.trim().toLowerCase();
    if (q.isEmpty) return [];
    final res = _events
        .where((e) =>
            e.title.toLowerCase().contains(q) ||
            e.description.toLowerCase().contains(q) ||
            e.location.toLowerCase().contains(q))
        .toList();
    res.sort((a, b) {
      final c = dayNumber(b.startDate).compareTo(dayNumber(a.startDate));
      return c != 0 ? c : compareEvents(a, b);
    });
    return res.length > 500 ? res.sublist(0, 500) : res;
  }
}
