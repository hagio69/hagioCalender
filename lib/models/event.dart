import '../utils.dart';

/// 일정 하나
class CalEvent {
  final String id;
  String title;

  /// 시작 날짜 (시간 없음)
  DateTime startDate;

  /// 종료 날짜 (해당 날짜 포함)
  DateTime endDate;

  bool allDay;

  /// 시작/종료 시각(자정부터 분). 종일 일정이면 null
  int? startMin;
  int? endMin;

  String description;
  String location;
  bool isPrivate;

  /// CSV 또는 구글 동기화로 가져온 기본 일정인지
  final bool base;

  /// 'csv' | 'google' | 'app'
  final String source;

  /// 기본 일정을 앱에서 수정했는지
  bool modified;

  /// 공휴일(저장하지 않음, 수정 불가)
  final bool holiday;

  CalEvent({
    required this.id,
    required this.title,
    required DateTime startDate,
    DateTime? endDate,
    this.allDay = false,
    this.startMin,
    this.endMin,
    this.description = '',
    this.location = '',
    this.isPrivate = false,
    this.base = false,
    String? source,
    this.modified = false,
    this.holiday = false,
  })  : source = source ?? (base ? 'csv' : 'app'),
        startDate = dateOnly(startDate),
        endDate = dateOnly(endDate ?? startDate);

  /// 노랑 바탕 + 빨간 글씨로 표시할 일정 (앱에서 추가했거나 수정한 일정)
  bool get changed => !holiday && (!base || modified);

  int get spanDays {
    final n = dayNumber(endDate) - dayNumber(startDate) + 1;
    return n < 1 ? 1 : n;
  }

  bool get multiDay => spanDays > 1;

  Map<String, dynamic> toJson() => {
        'id': id,
        't': title,
        's': dateKey(startDate),
        'e': dateKey(endDate),
        'ad': allDay,
        'sm': startMin,
        'em': endMin,
        'd': description,
        'l': location,
        'p': isPrivate,
        'b': base,
        'src': source,
        'm': modified,
      };

  factory CalEvent.fromJson(Map<String, dynamic> j) => CalEvent(
        id: j['id'] as String,
        title: (j['t'] ?? '') as String,
        startDate: parseDateKey(j['s'] as String),
        endDate: parseDateKey((j['e'] ?? j['s']) as String),
        allDay: (j['ad'] ?? false) as bool,
        startMin: j['sm'] as int?,
        endMin: j['em'] as int?,
        description: (j['d'] ?? '') as String,
        location: (j['l'] ?? '') as String,
        isPrivate: (j['p'] ?? false) as bool,
        base: (j['b'] ?? false) as bool,
        source: j['src'] as String?,
        modified: (j['m'] ?? false) as bool,
      );

  /// 화면에 보여줄 시간 문자열
  String timeLabel() {
    if (allDay) {
      if (multiDay) {
        return '종일 · ${startDate.month}월 ${startDate.day}일 - ${endDate.month}월 ${endDate.day}일';
      }
      return '종일';
    }
    final s = startMin == null ? '' : fmtTime(startMin!);
    if (endMin == null) return s;
    final endDay = multiDay ? '${endDate.month}월 ${endDate.day}일 ' : '';
    return '$s - $endDay${fmtTime(endMin!)}';
  }
}

/// 하루 안에서의 정렬 순서: 공휴일 → 여러 날 일정 → 종일 → 시작 시간 → 제목
int compareEvents(CalEvent a, CalEvent b) {
  if (a.holiday != b.holiday) return a.holiday ? -1 : 1;
  final sa = a.spanDays, sb = b.spanDays;
  if (sa != sb) return sb.compareTo(sa);
  if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
  final ta = a.startMin ?? -1, tb = b.startMin ?? -1;
  if (ta != tb) return ta.compareTo(tb);
  return a.title.compareTo(b.title);
}
