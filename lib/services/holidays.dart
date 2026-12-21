import '../models/event.dart';
import '../utils.dart';

/// 대한민국 공휴일 (빨간 날 표시용, 저장·수정하지 않음)
class Holidays {
  static final Map<int, Map<int, List<CalEvent>>> _cache = {};

  /// 음력 공휴일 양력 날짜 [설날, 추석, 부처님 오신 날] (월, 일)
  static const Map<int, List<List<int>>> _lunar = {
    2020: [[1, 25], [10, 1], [4, 30]],
    2021: [[2, 12], [9, 21], [5, 19]],
    2022: [[2, 1], [9, 10], [5, 8]],
    2023: [[1, 22], [9, 29], [5, 27]],
    2024: [[2, 10], [9, 17], [5, 15]],
    2025: [[1, 29], [10, 6], [5, 5]],
    2026: [[2, 17], [9, 25], [5, 24]],
    2027: [[2, 7], [9, 15], [5, 13]],
  };

  static List<CalEvent> on(DateTime d) {
    final map = _forYear(d.year);
    return map[dayNumber(d)] ?? const [];
  }

  static bool isHoliday(DateTime d) => on(d).isNotEmpty;

  static Map<int, List<CalEvent>> _forYear(int y) {
    return _cache.putIfAbsent(y, () {
      final map = <int, List<CalEvent>>{};
      void add(DateTime d, String name) {
        final n = dayNumber(d);
        map.putIfAbsent(n, () => []).add(CalEvent(
              id: 'h${n}_${map[n]!.length}',
              title: name,
              startDate: d,
              allDay: true,
              holiday: true,
            ));
      }

      add(DateTime(y, 1, 1), '신정');
      add(DateTime(y, 3, 1), '삼일절');
      add(DateTime(y, 5, 5), '어린이날');
      add(DateTime(y, 6, 6), '현충일');
      add(DateTime(y, 8, 15), '광복절');
      add(DateTime(y, 10, 3), '개천절');
      add(DateTime(y, 10, 9), '한글날');
      add(DateTime(y, 12, 25), '크리스마스');

      final l = _lunar[y];
      if (l != null) {
        final seol = DateTime(y, l[0][0], l[0][1]);
        add(DateTime(seol.year, seol.month, seol.day - 1), '설날 연휴');
        add(seol, '설날');
        add(DateTime(seol.year, seol.month, seol.day + 1), '설날 연휴');
        final chu = DateTime(y, l[1][0], l[1][1]);
        add(DateTime(chu.year, chu.month, chu.day - 1), '추석 연휴');
        add(chu, '추석');
        add(DateTime(chu.year, chu.month, chu.day + 1), '추석 연휴');
        add(DateTime(y, l[2][0], l[2][1]), '부처님 오신 날');
      }
      return map;
    });
  }
}
