import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/cal_theme.dart';
import '../providers/calendar_provider.dart';
import '../theme.dart';

/// 디자인 테마: 바탕(다크/라이트) + 테마 색상 + 사용자 정의
class ThemeScreen extends StatelessWidget {
  const ThemeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<CalendarProvider>();
    final colors = CalColors.of(context);
    final b = prov.mode;

    return Scaffold(
      appBar: AppBar(title: const Text('디자인 테마')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _title('바탕', colors),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SegmentedButton<Brightness>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                    value: Brightness.dark,
                    icon: Icon(Icons.dark_mode_outlined),
                    label: Text('다크')),
                ButtonSegment(
                    value: Brightness.light,
                    icon: Icon(Icons.light_mode_outlined),
                    label: Text('라이트')),
              ],
              selected: {b},
              onSelectionChanged: (v) => prov.setMode(v.first),
            ),
          ),
          _title('테마 색상', colors),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.55,
              children: [
                for (final p in CalThemes.presets)
                  _ThemeCard(
                    name: p.name,
                    variant: p.variant(b),
                    brightness: b,
                    selected: prov.themeId == p.id,
                    onTap: () => prov.setThemeId(p.id),
                  ),
                _ThemeCard(
                  name: '사용자 정의',
                  variant: prov.variantFor(b),
                  previewOverride: prov.customVariant,
                  brightness: b,
                  selected: prov.isCustom,
                  onTap: () => prov.setCustom(prov.customVariant),
                ),
              ],
            ),
          ),
          const Divider(height: 36),
          _title('사용자 정의 테마', colors),
          const _CustomEditor(),
        ],
      ),
    );
  }

  static Widget _title(String t, CalColors c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
        child: Text(t,
            style: TextStyle(
                fontSize: 13, color: c.sub, fontWeight: FontWeight.w700)),
      );
}

/// 일~토 한 줄 + 일정 칩 미리보기
class WeekPreview extends StatelessWidget {
  final ThemeVariant variant;
  final Brightness brightness;
  final bool showChip;
  const WeekPreview({
    super.key,
    required this.variant,
    required this.brightness,
    this.showChip = true,
  });

  @override
  Widget build(BuildContext context) {
    const names = ['일', '월', '화', '수', '목', '금', '토'];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: List.generate(7, (i) {
            final ds = i == 0
                ? variant.sunday
                : i == 6
                    ? variant.saturday
                    : variant.weekday;
            final w = ds.bold ? FontWeight.w800 : FontWeight.w500;
            return Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1),
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: ds.bg,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  children: [
                    Text(names[i],
                        style: TextStyle(
                            fontSize: 10, color: ds.text, fontWeight: w)),
                    Text('${20 + i}',
                        style: TextStyle(
                            fontSize: 13, color: ds.text, fontWeight: w)),
                  ],
                ),
              ),
            );
          }),
        ),
        if (showChip) ...[
          const SizedBox(height: 5),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: variant.chipBg,
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text('일정',
                style: TextStyle(fontSize: 10, color: variant.chipText)),
          ),
        ],
      ],
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final String name;
  final ThemeVariant variant;
  final ThemeVariant? previewOverride;
  final Brightness brightness;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeCard({
    required this.name,
    required this.variant,
    required this.brightness,
    required this.selected,
    required this.onTap,
    this.previewOverride,
  });

  @override
  Widget build(BuildContext context) {
    final colors = CalColors.of(context);
    final dark = brightness == Brightness.dark;
    final v = previewOverride == null
        ? variant
        : ThemeVariant(
            weekday: previewOverride!.weekday,
            saturday: previewOverride!.saturday,
            sunday: previewOverride!.sunday,
            chipBg: variant.chipBg,
            chipText: variant.chipText,
          );
    return Material(
      color: dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? colors.text : colors.divider,
          width: selected ? 2.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: dark ? Colors.white : Colors.black)),
                  ),
                  if (selected)
                    Icon(Icons.check_circle,
                        size: 16, color: dark ? Colors.white : Colors.black),
                ],
              ),
              const Spacer(),
              WeekPreview(variant: v, brightness: brightness),
            ],
          ),
        ),
      ),
    );
  }
}

/// 사용자 정의: 평일·토요일·일요일의 글씨색, 굵기, 배경색
class _CustomEditor extends StatelessWidget {
  const _CustomEditor();

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<CalendarProvider>();
    final colors = CalColors.of(context);
    final t = prov.customVariant;

    void save(ThemeVariant n) => prov.setCustom(n);

    Widget dayEditor(
        String label, DayStyle ds, ThemeVariant Function(DayStyle) apply) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(width: 64, child: Text('글씨색')),
                _Swatch(
                  color: ds.text,
                  onTap: () async {
                    final c = await pickColor(context, '$label 글씨색', ds.text,
                        allowNone: false);
                    if (c != null && c.color != null) {
                      save(apply(ds.copyWith(text: c.color)));
                    }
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
                const SizedBox(width: 64, child: Text('배경색')),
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
                Text(ds.bg == null ? '없음' : _hex(ds.bg!),
                    style: TextStyle(color: colors.sub, fontSize: 13)),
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
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.divider),
            ),
            child: WeekPreview(
                variant: prov.variantFor(prov.mode), brightness: prov.mode),
          ),
        ),
        if (!prov.isCustom)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text('아래에서 바꾸면 "사용자 정의" 테마로 바뀝니다.',
                style: TextStyle(fontSize: 12, color: colors.sub)),
          ),
        dayEditor('평일', t.weekday, (d) => t.copyWith(weekday: d)),
        dayEditor('토요일', t.saturday, (d) => t.copyWith(saturday: d)),
        dayEditor('일요일 · 공휴일', t.sunday, (d) => t.copyWith(sunday: d)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: OutlinedButton(
            onPressed: () => save(prov.isCustom
                ? CalThemes.defaultCustom(prov.mode)
                : prov.variantFor(prov.mode)),
            child: Text(prov.isCustom
                ? '${prov.mode == Brightness.dark ? '다크' : '라이트'} 기본값으로 되돌리기'
                : '지금 테마를 사용자 정의로 복사'),
          ),
        ),
      ],
    );
  }
}

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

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

/// 기본 색 32가지 + 직접 고르기(RGB)
Future<PickedColor?> pickColor(BuildContext context, String title, Color? current,
    {required bool allowNone}) async {
  final r = await showDialog<Object>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (allowNone) _paletteItem(ctx, null, current == null),
                  for (final c in _palette)
                    _paletteItem(
                        ctx, c, current?.toARGB32() == c.toARGB32()),
                ],
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(ctx, 'rgb'),
                icon: const Icon(Icons.tune),
                label: const Text('직접 고르기 (RGB)'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
      ],
    ),
  );
  if (r is PickedColor) return r;
  if (r == 'rgb' && context.mounted) {
    final c = await showDialog<Color>(
      context: context,
      builder: (_) => _RgbDialog(
          initial: current ?? const Color(0xFF5E8FF0), title: title),
    );
    return c == null ? null : PickedColor(c);
  }
  return null;
}

Widget _paletteItem(BuildContext ctx, Color? c, bool selected) {
  return Semantics(
    button: true,
    label: c == null ? '없음' : _hex(c),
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

/// R·G·B 슬라이더 + #RRGGBB 입력
class _RgbDialog extends StatefulWidget {
  final Color initial;
  final String title;
  const _RgbDialog({required this.initial, required this.title});

  @override
  State<_RgbDialog> createState() => _RgbDialogState();
}

class _RgbDialogState extends State<_RgbDialog> {
  late int _r, _g, _b;
  late final TextEditingController _hexCtl;

  @override
  void initState() {
    super.initState();
    final v = widget.initial.toARGB32();
    _r = (v >> 16) & 0xFF;
    _g = (v >> 8) & 0xFF;
    _b = v & 0xFF;
    _hexCtl = TextEditingController(text: _hexStr());
  }

  @override
  void dispose() {
    _hexCtl.dispose();
    super.dispose();
  }

  Color get _color => Color.fromARGB(255, _r, _g, _b);

  String _hexStr() => [_r, _g, _b]
      .map((x) => x.toRadixString(16).padLeft(2, '0'))
      .join()
      .toUpperCase();

  void _syncHex() => _hexCtl.text = _hexStr();

  void _fromHex(String s) {
    s = s.replaceAll('#', '').trim();
    if (s.length != 6) return;
    final v = int.tryParse(s, radix: 16);
    if (v == null) return;
    setState(() {
      _r = (v >> 16) & 0xFF;
      _g = (v >> 8) & 0xFF;
      _b = v & 0xFF;
    });
  }

  Widget _slider(String label, int value, Color tint, ValueChanged<int> on) {
    return Row(
      children: [
        SizedBox(
            width: 18,
            child: Text(label,
                style: TextStyle(fontWeight: FontWeight.w800, color: tint))),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 0,
            max: 255,
            divisions: 255,
            activeColor: tint,
            label: '$value',
            onChanged: (v) {
              setState(() => on(v.round()));
              _syncHex();
            },
          ),
        ),
        SizedBox(
            width: 34,
            child: Text('$value', textAlign: TextAlign.right)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 56,
            decoration: BoxDecoration(
              color: _color,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey),
            ),
          ),
          const SizedBox(height: 12),
          _slider('R', _r, Colors.red, (v) => _r = v),
          _slider('G', _g, Colors.green, (v) => _g = v),
          _slider('B', _b, Colors.blue, (v) => _b = v),
          TextField(
            controller: _hexCtl,
            maxLength: 7,
            decoration: const InputDecoration(
              prefixText: '#',
              labelText: '색 코드 (RRGGBB)',
              counterText: '',
            ),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F#]')),
            ],
            onChanged: _fromHex,
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('취소')),
        TextButton(
            onPressed: () => Navigator.pop(context, _color),
            child: const Text('확인')),
      ],
    );
  }
}
