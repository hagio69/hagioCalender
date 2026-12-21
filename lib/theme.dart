import 'package:flutter/material.dart';

import 'models/event.dart';

/// 삼성 캘린더 느낌의 색상표 (다크/라이트)
class CalColors {
  final Color bg, surface, text, sub, divider, sunday, saturday;
  final Color baseBg, baseText, holidayBg, holidayText, changedBg, changedText;
  final Color todayBg, todayText, select, pillBorder, fab, fabIcon;

  const CalColors({
    required this.bg,
    required this.surface,
    required this.text,
    required this.sub,
    required this.divider,
    required this.sunday,
    required this.saturday,
    required this.baseBg,
    required this.baseText,
    required this.holidayBg,
    required this.holidayText,
    required this.changedBg,
    required this.changedText,
    required this.todayBg,
    required this.todayText,
    required this.select,
    required this.pillBorder,
    required this.fab,
    required this.fabIcon,
  });

  static const dark = CalColors(
    bg: Color(0xFF000000),
    surface: Color(0xFF1E1E1E),
    text: Color(0xFFFFFFFF),
    sub: Color(0xFF8E8E93),
    divider: Color(0xFF333333),
    sunday: Color(0xFFF0605A),
    saturday: Color(0xFF5E8FF0),
    baseBg: Color(0xFF3B5A20),
    baseText: Color(0xFFE6EED9),
    holidayBg: Color(0xFF5E2626),
    holidayText: Color(0xFFFFB3AE),
    changedBg: Color(0xFFFFEB3B),
    changedText: Color(0xFFE53935),
    todayBg: Color(0xFFFFFFFF),
    todayText: Color(0xFF000000),
    select: Color(0xFF8E8E93),
    pillBorder: Color(0xFF5A5A5E),
    fab: Color(0xFF3A3A3C),
    fabIcon: Color(0xFFFFFFFF),
  );

  static const light = CalColors(
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFF5F5F7),
    text: Color(0xFF111111),
    sub: Color(0xFF8E8E93),
    divider: Color(0xFFE0E0E0),
    sunday: Color(0xFFE53935),
    saturday: Color(0xFF1E6FE0),
    baseBg: Color(0xFFDDEBC9),
    baseText: Color(0xFF2F4A14),
    holidayBg: Color(0xFFFFE1DF),
    holidayText: Color(0xFFD32F2F),
    changedBg: Color(0xFFFFEB3B),
    changedText: Color(0xFFE53935),
    todayBg: Color(0xFF111111),
    todayText: Color(0xFFFFFFFF),
    select: Color(0xFF9E9E9E),
    pillBorder: Color(0xFFC7C7CC),
    fab: Color(0xFFEDEDED),
    fabIcon: Color(0xFF111111),
  );

  static CalColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  /// 일정 칩 (배경, 글자색)
  (Color, Color) chip(CalEvent e) {
    if (e.holiday) return (holidayBg, holidayText);
    if (e.changed) return (changedBg, changedText);
    return (baseBg, baseText);
  }

  /// 상세 목록 왼쪽 막대 색
  Color bar(CalEvent e) {
    if (e.holiday) return sunday;
    if (e.changed) return changedBg;
    return baseBg;
  }
}

class AppTheme {
  static ThemeData _build(Brightness b, CalColors c) {
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      scaffoldBackgroundColor: c.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF3B5A20),
        brightness: b,
        surface: c.bg,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.bg,
        foregroundColor: c.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      drawerTheme: DrawerThemeData(backgroundColor: c.surface),
      dividerColor: c.divider,
    );
  }

  static ThemeData dark() => _build(Brightness.dark, CalColors.dark);
  static ThemeData light() => _build(Brightness.light, CalColors.light);
}
