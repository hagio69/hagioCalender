import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cal_theme.dart';
import '../providers/calendar_provider.dart';
import '../theme.dart';

/// 디자인 테마 선택 + 사용자 정의 테마 편집
class ThemeScreen extends StatelessWidget {
  const ThemeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<CalendarProvider>();
    final colors = CalColors.of(context);
    final platform = MediaQuery.of(context).platformBrightness;

    return Scaffold(
      appBar: AppBar(title: const Text('디자인 테마')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _sectionTitle('테마 선택', colors),
          for (final t in CalThemes.presets)
            _ThemeTile(
              theme: t,
              resolved: t.resolve(platform),
              selected: prov.themeId == t.id,
              onTap: () => prov.setThemeId(t.id),
            ),
          _ThemeTile(
            theme: prov.customTheme,
            resolved: prov.customTheme,
            selected: prov.themeId == 'custom',
            onTap: () => prov.setThemeId('custom'),
          ),
          const Divider(height: 32),
          _sectionTitle('사용자 정의 테마 만들기', colors),
          const _CustomEditor(),
        ],
      ),
    );
  }

  static Widget _sectionTitle(String t, CalColors c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Text(t,
            style: TextStyle(
                fontSize: 13, color: c.sub, fontWeight: FontWeight.w700)),
      );
}

/// 일~토 한 줄 미리보기
class WeekPreview extends StatelessWidget {
  final CalTheme theme;
  const WeekPreview({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    final dark = theme.brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    const names = ['일', '월', '화', '수', '목', '금', '토'];
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: dark ? const Color(0xFF333333) : const Color(0xFFDDDDDD)),
      ),
      child: Row(
        children: List.generate(7, (i) {
          final ds = i == 0
              ? theme.sunday
              : i == 6
                  ? theme.saturday
                  : theme.weekday;
          return Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: ds.bg,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Column(
                children: [
                  Text(names[i],
                      style: TextStyle(
                          fontSize: 11,
                          color: ds.text,
                          fontWeight:
                              ds.bold ? FontWeight.w800 : FontWeight.w500)),
                  Text('${20 + i}',
                      style: TextStyle(
                          fontSize: 15,
                          color: ds.text,
                          fontWeight:
                              ds.bold ? FontWeight.w800 : FontWeight.w500)),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  final CalTheme theme;
  final CalTheme resolved;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeTile({
    required this.theme,
    required this.resolved,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = CalColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: selected ? colors.text : colors.sub,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(theme.name,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500)),
                  const SizedBox(height: 6),
                  WeekPreview(theme: resolved),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 사용자 정의 테마 편집: 평일·토요일·일요일의 글씨색, 굵기, 배경색
class _CustomEditor extends StatelessWidget {
  const _CustomEditor();

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<CalendarProvider>();
    final colors = CalColors.of(context);
    final t = prov.customTheme;

    void save(CalTheme n) => prov.setCustomTheme(n);

    Widget dayEditor(String label, DayStyle ds, CalTheme Function(DayStyle) apply) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(width: 72, child: Text('글씨색')),
                _Swatch(
                  color: ds.text,
                  onTap: () async {
                    final c = await pickColor(context, '$label 글씨색', ds.text,
                        allowNone: false);
                    if (c != null) save(apply(ds.copyWith(text: c.color)));
                  },
                ),
                const Spacer(),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('보통')),
                    ButtonSegment(
                        value: true,
                        label: Text('진하게',
                            style: TextStyle(fontWeight: FontWeight.w800))),
                  ],
                  selected: {ds.bold},
                  onSelectionChanged: (v) =>
                      save(apply(ds.copyWith(bold: v.first))),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(width: 72, child: Text('배경색')),
                _Swatch(
                  color: ds.bg,
                  onTap: () async {
                    final c = await pickColor(context, '$label 배경색', ds.bg,
                        allowNone: true);
                    if (c == null) return;
                    save(apply(c.color == null
                        ? ds.copyWith(clearBg: true)
                        : ds.copyWith(bg: c.color)));
                  },
                ),
                const SizedBox(width: 10),
                Text(ds.bg == null ? '없음' : '',
                    style: TextStyle(color: colors.sub)),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: WeekPreview(theme: t),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Row(
            children: [
              const SizedBox(width: 72, child: Text('바탕')),
              SegmentedButton<Brightness>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: Brightness.dark, label: Text('다크')),
                  ButtonSegment(value: Brightness.light, label: Text('라이트')),
                ],
                selected: {t.brightness ?? Brightness.dark},
                onSelectionChanged: (v) => save(t.copyWith(brightness: v.first)),
              ),
            ],
          ),
        ),
        dayEditor('평일', t.weekday, (d) => t.copyWith(weekday: d)),
        dayEditor('토요일', t.saturday, (d) => t.copyWith(saturday: d)),
        dayEditor('일요일 · 공휴일', t.sunday, (d) => t.copyWith(sunday: d)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => save(CalThemes.samsungDark.copyWith()
                      ._asCustom()),
                  child: const Text('다크 기본값으로'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => save(CalThemes.samsungLight.copyWith()
                      ._asCustom()),
                  child: const Text('라이트 기본값으로'),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Text('바꾸면 바로 "사용자 정의" 테마가 적용됩니다.',
              style: TextStyle(fontSize: 12, color: colors.sub)),
        ),
      ],
    );
  }
}

extension on CalTheme {
  CalTheme _asCustom() => CalTheme(
        id: 'custom',
        name: '사용자 정의',
        brightness: brightness,
        weekday: weekday,
        saturday: saturday,
        sunday: sunday,
      );
}

class _Swatch extends StatelessWidget {
  final Color? color;
  final VoidCallback onTap;
  const _Swatch({required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = CalColors.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        width: 48,
        height: 32,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.sub),
        ),
        child: color == null
            ? Icon(Icons.block, size: 18, color: colors.sub)
            : null,
      ),
    );
  }
}

/// 색 고르기 결과 (color가 null이면 "없음")
class PickedColor {
  final Color? color;
  const PickedColor(this.color);
}

const List<Color> _palette = [
  Color(0xFFFFFFFF), Color(0xFFE0E0E0), Color(0xFF9E9E9E), Color(0xFF616161),
  Color(0xFF333333), Color(0xFF111111), Color(0xFF000000), Color(0xFFF0605A),
  Color(0xFFE53935), Color(0xFFB71C1C), Color(0xFFFF9E9E), Color(0xFFFFF0EE),
  Color(0xFF5E8FF0), Color(0xFF1E6FE0), Color(0xFF0D47A1), Color(0xFF9EC1FF),
  Color(0xFFEEF3FF), Color(0xFF0E1A2E), Color(0xFF3B5A20), Color(0xFF2E7D32),
  Color(0xFF7FA556), Color(0xFFDDEBC9), Color(0xFFEEF4E6), Color(0xFFFFEB3B),
  Color(0xFFFFC107), Color(0xFFFF9800), Color(0xFFFFF8E1), Color(0xFF8E24AA),
  Color(0xFFCE93D8), Color(0xFFF3E5F5), Color(0xFF00897B), Color(0xFF2E1212),
];

Future<PickedColor?> pickColor(BuildContext context, String title, Color? current,
    {required bool allowNone}) {
  return showDialog<PickedColor>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (allowNone)
              _paletteItem(ctx, null, current == null),
            for (final c in _palette)
              _paletteItem(ctx, c, current?.toARGB32() == c.toARGB32()),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
      ],
    ),
  );
}

Widget _paletteItem(BuildContext ctx, Color? c, bool selected) {
  return Semantics(
    button: true,
    label: c == null ? '없음' : '색 선택',
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => Navigator.pop(ctx, PickedColor(c)),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: c,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Colors.orange : Colors.grey,
            width: selected ? 3 : 1,
          ),
        ),
        child: c == null ? const Icon(Icons.block, color: Colors.grey) : null,
      ),
    ),
  );
}
