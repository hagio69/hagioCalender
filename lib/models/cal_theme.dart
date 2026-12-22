import 'package:flutter/material.dart';

/// 평일 / 토요일 / 일요일 각각의 표시 방식
class DayStyle {
  final Color text;
  final bool bold;

  /// 날짜 칸 배경색 (null = 없음)
  final Color? bg;

  const DayStyle(this.text, {this.bold = false, this.bg});

  DayStyle copyWith({Color? text, bool? bold, Color? bg, bool clearBg = false}) =>
      DayStyle(
        text ?? this.text,
        bold: bold ?? this.bold,
        bg: clearBg ? null : (bg ?? this.bg),
      );

  Map<String, dynamic> toJson() =>
      {'t': text.toARGB32(), 'b': bold, if (bg != null) 'bg': bg!.toARGB32()};

  factory DayStyle.fromJson(Map<String, dynamic> j) => DayStyle(
        Color((j['t'] ?? 0xFFFFFFFF) as int),
        bold: (j['b'] ?? false) as bool,
        bg: j['bg'] == null ? null : Color(j['bg'] as int),
      );
}

/// 디자인 테마
class CalTheme {
  final String id;
  final String name;

  /// null = 휴대폰 설정(다크/라이트)을 따라감
  final Brightness? brightness;
  final DayStyle weekday;
  final DayStyle saturday;
  final DayStyle sunday;

  const CalTheme({
    required this.id,
    required this.name,
    required this.brightness,
    required this.weekday,
    required this.saturday,
    required this.sunday,
  });

  CalTheme copyWith({
    Brightness? brightness,
    DayStyle? weekday,
    DayStyle? saturday,
    DayStyle? sunday,
  }) =>
      CalTheme(
        id: id,
        name: name,
        brightness: brightness ?? this.brightness,
        weekday: weekday ?? this.weekday,
        saturday: saturday ?? this.saturday,
        sunday: sunday ?? this.sunday,
      );

  /// 실제로 쓸 테마 (시스템 테마는 다크/라이트 기본 테마로 바뀜)
  CalTheme resolve(Brightness platform) {
    if (id != 'system') return this;
    return platform == Brightness.dark ? CalThemes.samsungDark : CalThemes.samsungLight;
  }

  Map<String, dynamic> toJson() => {
        'br': brightness == null
            ? null
            : (brightness == Brightness.dark ? 'dark' : 'light'),
        'w': weekday.toJson(),
        'sa': saturday.toJson(),
        'su': sunday.toJson(),
      };

  factory CalTheme.customFromJson(Map<String, dynamic> j) => CalTheme(
        id: 'custom',
        name: '사용자 정의',
        brightness: j['br'] == 'light' ? Brightness.light : Brightness.dark,
        weekday: DayStyle.fromJson(j['w'] as Map<String, dynamic>),
        saturday: DayStyle.fromJson(j['sa'] as Map<String, dynamic>),
        sunday: DayStyle.fromJson(j['su'] as Map<String, dynamic>),
      );
}

class CalThemes {
  static const system = CalTheme(
    id: 'system',
    name: '자동 (휴대폰 설정)',
    brightness: null,
    weekday: DayStyle(Color(0xFFFFFFFF)),
    saturday: DayStyle(Color(0xFF5E8FF0)),
    sunday: DayStyle(Color(0xFFF0605A)),
  );

  static const samsungDark = CalTheme(
    id: 'samsung_dark',
    name: '삼성 다크',
    brightness: Brightness.dark,
    weekday: DayStyle(Color(0xFFFFFFFF)),
    saturday: DayStyle(Color(0xFF5E8FF0)),
    sunday: DayStyle(Color(0xFFF0605A)),
  );

  static const samsungLight = CalTheme(
    id: 'samsung_light',
    name: '삼성 라이트',
    brightness: Brightness.light,
    weekday: DayStyle(Color(0xFF111111)),
    saturday: DayStyle(Color(0xFF1E6FE0)),
    sunday: DayStyle(Color(0xFFE53935)),
  );

  static const pastel = CalTheme(
    id: 'pastel',
    name: '파스텔',
    brightness: Brightness.light,
    weekday: DayStyle(Color(0xFF333333)),
    saturday: DayStyle(Color(0xFF2F6BD8), bold: true, bg: Color(0xFFEEF3FF)),
    sunday: DayStyle(Color(0xFFD93A30), bold: true, bg: Color(0xFFFFF0EE)),
  );

  static const forest = CalTheme(
    id: 'forest',
    name: '숲 (앱 아이콘 색)',
    brightness: Brightness.light,
    weekday: DayStyle(Color(0xFF2F4A14), bold: true),
    saturday: DayStyle(Color(0xFF2E6FB0), bold: true, bg: Color(0xFFEAF1FB)),
    sunday: DayStyle(Color(0xFFC0392B), bold: true, bg: Color(0xFFFBECEA)),
  );

  static const darkAccent = CalTheme(
    id: 'dark_accent',
    name: '다크 강조',
    brightness: Brightness.dark,
    weekday: DayStyle(Color(0xFFEDEDED)),
    saturday: DayStyle(Color(0xFF9EC1FF), bold: true, bg: Color(0xFF0E1A2E)),
    sunday: DayStyle(Color(0xFFFF9E9E), bold: true, bg: Color(0xFF2E1212)),
  );

  static const defaultCustom = CalTheme(
    id: 'custom',
    name: '사용자 정의',
    brightness: Brightness.dark,
    weekday: DayStyle(Color(0xFFFFFFFF)),
    saturday: DayStyle(Color(0xFF5E8FF0)),
    sunday: DayStyle(Color(0xFFF0605A)),
  );

  static const List<CalTheme> presets = [
    system,
    samsungDark,
    samsungLight,
    pastel,
    forest,
    darkAccent,
  ];
}
