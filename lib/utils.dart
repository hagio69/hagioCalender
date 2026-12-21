/// 날짜·시간 관련 공통 함수
library;

/// 날짜를 "1970-01-01부터 며칠째"인 정수로 바꾼다. (시간대 영향 없음)
int dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

DateTime fromDayNumber(int n) {
  final u = DateTime.fromMillisecondsSinceEpoch(n * 86400000, isUtc: true);
  return DateTime(u.year, u.month, u.day);
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

const List<String> _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

String weekdayKo(DateTime d) => _weekdays[d.weekday - 1];

String _two(int n) => n.toString().padLeft(2, '0');

/// 분(0~1440) → "오전 10:00"
String fmtTime(int minutes) {
  final h = (minutes ~/ 60) % 24;
  final m = minutes % 60;
  final ampm = h < 12 ? '오전' : '오후';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$ampm $h12:${_two(m)}';
}

/// "2026년 12월 21일 (월)"
String fmtDate(DateTime d) =>
    '${d.year}년 ${d.month}월 ${d.day}일 (${weekdayKo(d)})';

/// 저장용 "2026-12-21"
String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

DateTime parseDateKey(String s) {
  final p = s.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

int _idCounter = 0;
String newId() => 'u${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';
