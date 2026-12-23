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

/// 다크 또는 라이트 바탕에서의 테마 색
class ThemeVariant {
  final DayStyle weekday;
  final DayStyle saturday;
  final DayStyle sunday;

  /// 기본 일정(CSV·ICS·동기화) 칩 색
  final Color chipBg;
  final Color chipText;

  const ThemeVariant({
    required this.weekday,
    required this.saturday,
    required this.sunday,
    required this.chipBg,
    required this.chipText,
  });

  ThemeVariant copyWith({DayStyle? weekday, DayStyle? saturday, DayStyle? sunday}) =>
      ThemeVariant(
        weekday: weekday ?? this.weekday,
        saturday: saturday ?? this.saturday,
        sunday: sunday ?? this.sunday,
        chipBg: chipBg,
        chipText: chipText,
      );

  Map<String, dynamic> toJson() => {
        'w': weekday.toJson(),
        'sa': saturday.toJson(),
        'su': sunday.toJson(),
      };

  /// 사용자 정의 테마 (칩 색은 기본 테마 것을 씀)
  factory ThemeVariant.customFromJson(Map<String, dynamic> j, ThemeVariant chipFrom) =>
      ThemeVariant(
        weekday: DayStyle.fromJson(j['w'] as Map<String, dynamic>),
        saturday: DayStyle.fromJson(j['sa'] as Map<String, dynamic>),
        sunday: DayStyle.fromJson(j['su'] as Map<String, dynamic>),
        chipBg: chipFrom.chipBg,
        chipText: chipFrom.chipText,
      );
}

/// 테마 색상 (다크·라이트 두 가지 버전)
class ThemePreset {
  final String id;
  final String name;
  final ThemeVariant dark;
  final ThemeVariant light;

  const ThemePreset(this.id, this.name, this.dark, this.light);

  ThemeVariant variant(Brightness b) => b == Brightness.dark ? dark : light;

  /// 간단히 만드는 도우미
  /// [tint] true면 토·일 칸에 옅은 배경색
  factory ThemePreset.make(
    String id,
    String name, {
    required int satDark,
    required int sunDark,
    required int chipDarkBg,
    required int chipDarkText,
    required int satLight,
    required int sunLight,
    required int chipLightBg,
    required int chipLightText,
    bool tint = false,
    bool boldWeekend = false,
    int weekdayDark = 0xFFFFFFFF,
    int weekdayLight = 0xFF111111,
  }) {
    DayStyle ds(int c, double a) => DayStyle(
          Color(c),
          bold: boldWeekend,
          bg: tint ? Color(c).withValues(alpha: a) : null,
        );
    return ThemePreset(
      id,
      name,
      ThemeVariant(
        weekday: DayStyle(Color(weekdayDark)),
        saturday: ds(satDark, 0.16),
        sunday: ds(sunDark, 0.16),
        chipBg: Color(chipDarkBg),
        chipText: Color(chipDarkText),
      ),
      ThemeVariant(
        weekday: DayStyle(Color(weekdayLight)),
        saturday: ds(satLight, 0.08),
        sunday: ds(sunLight, 0.08),
        chipBg: Color(chipLightBg),
        chipText: Color(chipLightText),
      ),
    );
  }
}

class CalThemes {
  static final ThemePreset basic = ThemePreset.make('basic', '기본 (삼성)',
      satDark: 0xFF5E8FF0, sunDark: 0xFFF0605A,
      chipDarkBg: 0xFF3B5A20, chipDarkText: 0xFFE6EED9,
      satLight: 0xFF1E6FE0, sunLight: 0xFFE53935,
      chipLightBg: 0xFFDDEBC9, chipLightText: 0xFF2F4A14);

  static final List<ThemePreset> presets = [
    basic,
    ThemePreset.make('forest', '숲',
        satDark: 0xFF7FB2E5, sunDark: 0xFFF08A6C,
        chipDarkBg: 0xFF2E5A2E, chipDarkText: 0xFFDDF0D8,
        satLight: 0xFF2E6FB0, sunLight: 0xFFC0392B,
        chipLightBg: 0xFFCFE8C6, chipLightText: 0xFF24502A,
        tint: true, weekdayDark: 0xFFE8F0DF, weekdayLight: 0xFF22361A),
    ThemePreset.make('ocean', '바다',
        satDark: 0xFF6EC6FF, sunDark: 0xFFFF8A80,
        chipDarkBg: 0xFF0E4C6B, chipDarkText: 0xFFD8F1FF,
        satLight: 0xFF0277BD, sunLight: 0xFFD84315,
        chipLightBg: 0xFFCDEBFA, chipLightText: 0xFF0B4F70),
    ThemePreset.make('pastel', '파스텔',
        satDark: 0xFF8FB4FF, sunDark: 0xFFFF9E9E,
        chipDarkBg: 0xFF4A4270, chipDarkText: 0xFFEDE7FF,
        satLight: 0xFF2F6BD8, sunLight: 0xFFD93A30,
        chipLightBg: 0xFFE8E1FF, chipLightText: 0xFF4A3C8C,
        tint: true, boldWeekend: true),
    ThemePreset.make('lavender', '라벤더',
        satDark: 0xFF9FA8FF, sunDark: 0xFFF48FB1,
        chipDarkBg: 0xFF4A3A6B, chipDarkText: 0xFFEEE4FF,
        satLight: 0xFF3F51B5, sunLight: 0xFFC2185B,
        chipLightBg: 0xFFE7DEFA, chipLightText: 0xFF4B2E83,
        tint: true),
    ThemePreset.make('sunset', '노을',
        satDark: 0xFF80B3FF, sunDark: 0xFFFF8F5A,
        chipDarkBg: 0xFF6B3A1F, chipDarkText: 0xFFFFE5D3,
        satLight: 0xFF1E5BB8, sunLight: 0xFFE65100,
        chipLightBg: 0xFFFFE0CC, chipLightText: 0xFF7A3A12),
    ThemePreset.make('cherry', '체리',
        satDark: 0xFF82A9FF, sunDark: 0xFFFF6B81,
        chipDarkBg: 0xFF6B1E33, chipDarkText: 0xFFFFDDE5,
        satLight: 0xFF2952C4, sunLight: 0xFFC2185B,
        chipLightBg: 0xFFFFD9E2, chipLightText: 0xFF8A1C3A,
        tint: true),
    ThemePreset.make('mint', '민트',
        satDark: 0xFF6FD3FF, sunDark: 0xFFFF8A8A,
        chipDarkBg: 0xFF1D5C50, chipDarkText: 0xFFD8FFF4,
        satLight: 0xFF00838F, sunLight: 0xFFD32F2F,
        chipLightBg: 0xFFC9F2E6, chipLightText: 0xFF0F5C4D),
    ThemePreset.make('vivid', '선명',
        satDark: 0xFF9EC1FF, sunDark: 0xFFFF9E9E,
        chipDarkBg: 0xFF3B5A20, chipDarkText: 0xFFE6EED9,
        satLight: 0xFF1E4FD8, sunLight: 0xFFE00000,
        chipLightBg: 0xFFDDEBC9, chipLightText: 0xFF2F4A14,
        tint: true, boldWeekend: true),
    ThemePreset.make('mono', '모노',
        satDark: 0xFF8E8E93, sunDark: 0xFFFFFFFF,
        chipDarkBg: 0xFF3A3A3C, chipDarkText: 0xFFF2F2F2,
        satLight: 0xFF9E9E9E, sunLight: 0xFF000000,
        chipLightBg: 0xFFE6E6E6, chipLightText: 0xFF222222,
        boldWeekend: true, weekdayDark: 0xFFC7C7CC, weekdayLight: 0xFF555555),
  ];

  static ThemePreset byId(String id) =>
      presets.firstWhere((p) => p.id == id, orElse: () => basic);

  /// 사용자 정의 테마 처음 값
  static ThemeVariant defaultCustom(Brightness b) => basic.variant(b);
}
