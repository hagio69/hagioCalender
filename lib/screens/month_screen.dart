import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/event.dart';
import '../providers/calendar_provider.dart';
import '../services/csv_importer.dart';
import '../services/ics_importer.dart';
import '../services/google_sync.dart';
import 'package:device_calendar/device_calendar.dart' as dc;
import '../theme.dart';
import '../utils.dart';
import '../widgets/month_grid.dart';
import 'day_detail.dart';
import 'event_edit_screen.dart';
import 'search_screen.dart';
import 'theme_screen.dart';

class MonthScreen extends StatefulWidget {
  const MonthScreen({super.key});

  @override
  State<MonthScreen> createState() => _MonthScreenState();
}

class _MonthScreenState extends State<MonthScreen> {
  static const int _basePage = 1200;
  late final DateTime _origin;
  late final PageController _pc;
  int _page = _basePage;
  final TextEditingController _quick = TextEditingController();
  final FocusNode _quickFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _origin = DateTime(now.year, now.month);
    _pc = PageController(initialPage: _basePage);
  }

  @override
  void dispose() {
    _pc.dispose();
    _quick.dispose();
    _quickFocus.dispose();
    super.dispose();
  }

  DateTime _monthFor(int page) =>
      DateTime(_origin.year, _origin.month + (page - _basePage), 1);

  void _goTo(int year, int month) {
    final page =
        _basePage + (year - _origin.year) * 12 + (month - _origin.month);
    _pc.jumpToPage(page);
  }

  void _goToday() {
    final now = DateTime.now();
    context.read<CalendarProvider>().select(now);
    final target = _basePage +
        (now.year - _origin.year) * 12 +
        (now.month - _origin.month);
    if ((target - _page).abs() <= 2) {
      _pc.animateToPage(target,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    } else {
      _pc.jumpToPage(target);
    }
  }

  void _onDayTap(DateTime d) {
    _quickFocus.unfocus();
    context.read<CalendarProvider>().select(d);
    showDayDetail(context, d);
  }

  void _quickAdd(String text) {
    final title = text.trim();
    if (title.isEmpty) return;
    final prov = context.read<CalendarProvider>();
    prov.upsert(CalEvent(
      id: newId(),
      title: title,
      startDate: prov.selected,
      allDay: true,
    ));
    _quick.clear();
    _quickFocus.unfocus();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('${prov.selected.month}월 ${prov.selected.day}일에 "$title" 일정을 추가했습니다.'),
      duration: const Duration(seconds: 2),
    ));
  }

  // ───────── 파일 불러오기 (CSV·TXT·ICS·ZIP) ─────────
  Future<void> _importFile() async {
    final prov = context.read<CalendarProvider>();
    final messenger = ScaffoldMessenger.of(context);
    void toast(String m) =>
        messenger.showSnackBar(SnackBar(content: Text(m)));

    FilePickerResult? res;
    try {
      // 확장자와 상관없이 고르고, 내용으로 형식을 판단한다 (.csv .txt .ics .zip)
      res = await FilePicker.platform
          .pickFiles(type: FileType.any, withData: true);
    } catch (e) {
      toast('파일을 열 수 없습니다: $e');
      return;
    }
    if (res == null || res.files.isEmpty) return;
    final pf = res.files.single;
    Uint8List? bytes = pf.bytes;
    if (bytes == null && pf.path != null) {
      bytes = await File(pf.path!).readAsBytes();
    }
    if (bytes == null) {
      toast('파일을 읽지 못했습니다.');
      return;
    }

    final events = <CalEvent>[];
    var skipped = 0;
    var hasIcs = false;
    try {
      final texts = IcsImporter.isZip(bytes)
          ? IcsImporter.textsFromZip(bytes)
          : [CsvImporter.decode(bytes)];
      for (final t in texts) {
        final r = IcsImporter.looksLikeIcs(t)
            ? IcsImporter.parse(t)
            : CsvImporter.parse(t);
        if (IcsImporter.looksLikeIcs(t)) hasIcs = true;
        events.addAll(r.events);
        skipped += r.skipped;
      }
    } catch (e) {
      toast('파일 내용을 읽지 못했습니다: $e');
      return;
    }
    if (events.isEmpty) {
      toast('불러올 일정이 없습니다. CSV(TXT) 또는 ICS 파일인지 확인해 주세요.');
      return;
    }
    if (!mounted) return;

    final result = ImportResult(events, skipped);
    final counts = result.countsByYear;
    final thisYear = DateTime.now().year;
    // 기본: 올해 이전 년도만 체크 (올해는 동기화 버튼 사용)
    final chosen = <int>{
      ...counts.keys.where((y) => y < thisYear),
    };
    if (chosen.isEmpty) chosen.addAll(counts.keys);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        return AlertDialog(
          title: Text(hasIcs ? 'ICS 불러오기' : 'CSV 불러오기'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                Text('파일: ${pf.name}'),
                const SizedBox(height: 4),
                const Text('불러올 년도를 고르세요.',
                    style: TextStyle(fontSize: 13)),
                for (final e in counts.entries)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: chosen.contains(e.key),
                    onChanged: (v) => setD(() {
                      if (v == true) {
                        chosen.add(e.key);
                      } else {
                        chosen.remove(e.key);
                      }
                    }),
                    title: Text('${e.key}년  ${e.value}개'),
                    subtitle: prov.countYear(e.key) > 0
                        ? Text('기존 ${prov.countYear(e.key)}개 삭제')
                        : null,
                  ),
                if (skipped > 0)
                  Text('읽지 못한 항목 $skipped개는 건너뜁니다.',
                      style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 8),
                const Text(
                    '고른 년도의 기존 일정(동기화·앱에서 추가·수정한 일정 포함)은 모두 지우고 파일 내용으로 바꿉니다.',
                    style: TextStyle(fontSize: 13)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('취소')),
            TextButton(
                onPressed: chosen.isEmpty ? null : () => Navigator.pop(ctx, true),
                child: const Text('불러오기')),
          ],
        );
      }),
    );
    if (ok != true || chosen.isEmpty) return;
    final picked = events.where((e) => chosen.contains(e.startDate.year)).toList();
    prov.replaceYears(chosen, picked, hasIcs ? 'ics' : 'csv');
    toast('${picked.length}개 일정을 불러왔습니다.');
    final firstYear = (chosen.toList()..sort()).first;
    if (_monthFor(_page).year != firstYear) _goTo(firstYear, 1);
  }

  // ───────── 구글 캘린더 동기화 (올해만) ─────────
  final GoogleSync _sync = GoogleSync();
  bool _syncing = false;

  /// 동기화할 캘린더 고르기. 취소하면 null
  Future<List<String>?> _pickCalendars(
      List<dc.Calendar> cals, List<String>? current) async {
    final chosen = <String>{
      ...(current ??
          cals
              .where(GoogleSync.isGoogle)
              .map((c) => c.id ?? '')
              .where((id) => id.isNotEmpty))
    };
    return showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        return AlertDialog(
          title: const Text('동기화할 캘린더'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final c in cals)
                  if (c.id != null)
                    CheckboxListTile(
                      value: chosen.contains(c.id),
                      onChanged: (v) => setD(() {
                        if (v == true) {
                          chosen.add(c.id!);
                        } else {
                          chosen.remove(c.id);
                        }
                      }),
                      secondary: Icon(Icons.circle,
                          size: 14,
                          color: c.color == null ? Colors.grey : Color(c.color!)),
                      title: Text(c.name ?? '(이름 없음)'),
                      subtitle: Text(c.accountName ?? ''),
                    ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
            TextButton(
                onPressed: chosen.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, chosen.toList()),
                child: const Text('확인')),
          ],
        );
      }),
    );
  }

  Future<void> _chooseCalendars() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await _sync.ensurePermission()) {
      messenger.showSnackBar(
          const SnackBar(content: Text('캘린더 권한을 허용해 주세요.')));
      return;
    }
    final cals = await _sync.calendars();
    if (cals.isEmpty) {
      messenger.showSnackBar(const SnackBar(
          content: Text('휴대폰에 캘린더가 없습니다. 구글 계정 동기화를 확인해 주세요.')));
      return;
    }
    if (!mounted) return;
    final ids = await _pickCalendars(cals, await _sync.savedIds());
    if (ids != null) await _sync.saveIds(ids);
  }

  Future<void> _syncGoogle() async {
    if (_syncing) return;
    final prov = context.read<CalendarProvider>();
    final messenger = ScaffoldMessenger.of(context);
    void toast(String m) =>
        messenger.showSnackBar(SnackBar(content: Text(m)));
    final year = DateTime.now().year;

    setState(() => _syncing = true);
    try {
      if (!await _sync.ensurePermission()) {
        toast('캘린더 권한을 허용해 주세요.');
        return;
      }
      final cals = await _sync.calendars();
      if (cals.isEmpty) {
        toast('휴대폰에 캘린더가 없습니다. 구글 계정 동기화를 확인해 주세요.');
        return;
      }
      final valid = cals.map((c) => c.id).whereType<String>().toSet();
      var ids = (await _sync.savedIds())?.where(valid.contains).toList();
      if (ids == null || ids.isEmpty) {
        if (!mounted) return;
        ids = await _pickCalendars(cals, null);
        if (ids == null) return;
        await _sync.saveIds(ids);
      }

      final events = await _sync.fetchYear(ids, year);
      if (!mounted) return;
      final existing = prov.countYear(year);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('$year년 구글 캘린더 동기화'),
          content: Text(
            '구글 캘린더에서 일정 ${events.length}개를 가져왔습니다.\n\n'
            '${existing > 0 ? '지금 있는 $year년 일정 $existing개(CSV·앱에서 추가·수정한 일정 포함)를 지우고 ' : ''}'
            '구글 캘린더 내용으로 바꿀까요?',
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('취소')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('동기화')),
          ],
        ),
      );
      if (ok != true) return;
      prov.replaceYears({year}, events, 'google');
      toast('$year년 일정 ${events.length}개를 동기화했습니다.');
    } catch (e) {
      toast('동기화 중 오류가 났습니다: $e');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  // ───────── 년/월 선택 ─────────
  Future<void> _pickMonth() async {
    final cur = _monthFor(_page);
    var year = cur.year;
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        return AlertDialog(
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                  onPressed: () => setD(() => year--),
                  icon: const Icon(Icons.chevron_left)),
              Text('$year년'),
              IconButton(
                  onPressed: () => setD(() => year++),
                  icon: const Icon(Icons.chevron_right)),
            ],
          ),
          content: SizedBox(
            width: 280,
            child: GridView.count(
              shrinkWrap: true,
              crossAxisCount: 4,
              childAspectRatio: 1.4,
              children: List.generate(12, (i) {
                final isCur = year == cur.year && i + 1 == cur.month;
                return TextButton(
                  onPressed: () => Navigator.pop(ctx, DateTime(year, i + 1)),
                  child: Text('${i + 1}월',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight:
                              isCur ? FontWeight.bold : FontWeight.normal)),
                );
              }),
            ),
          ),
        );
      }),
    );
    if (picked != null) _goTo(picked.year, picked.month);
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalColors.of(context);
    final prov = context.watch<CalendarProvider>();
    final month = _monthFor(_page);
    final now = DateTime.now();
    final title =
        month.year == now.year ? '${month.month}월' : '${month.year}년 ${month.month}월';
    final sel = prov.selected;

    return Scaffold(
      drawer: AppDrawer(
        onImport: _importFile,
        onSync: _syncGoogle,
        onChooseCalendars: _chooseCalendars,
      ),
      appBar: AppBar(
        toolbarHeight: 50,
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu, size: 24),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        actions: [
          IconButton(
            tooltip: '구글 캘린더 동기화 (올해)',
            onPressed: _syncing ? null : _syncGoogle,
            icon: _syncing
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Icon(Icons.sync, size: 23),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 22),
            tooltip: '일정 추가',
            onPressed: () => openEventEditor(context, date: sel),
          ),
          IconButton(
            icon: const Icon(Icons.search, size: 24),
            tooltip: '검색',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SearchScreen())),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _goToday,
              child: Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: colors.text, width: 1.8),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('${now.day}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.text)),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          GestureDetector(
            onTap: _pickMonth,
            child: Padding(
              padding: const EdgeInsets.only(top: 0, bottom: 8),
              child: Text(title,
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: colors.text)),
            ),
          ),
          _WeekdayHeader(colors: colors),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              // 위아래: 월 이동 / 좌우: 연 이동
              child: GestureDetector(
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v.abs() < 250) return;
                  final m = _monthFor(_page);
                  _goTo(m.year + (v < 0 ? 1 : -1), m.month);
                },
                child: PageView.builder(
                controller: _pc,
                scrollDirection: Axis.vertical,
                onPageChanged: (p) => setState(() => _page = p),
                itemBuilder: (_, p) =>
                    MonthGrid(month: _monthFor(p), onDayTap: _onDayTap),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _quick,
                      focusNode: _quickFocus,
                      textInputAction: TextInputAction.done,
                      onSubmitted: _quickAdd,
                      style: TextStyle(fontSize: 15, color: colors.text),
                      decoration: InputDecoration(
                        hintText: '${sel.month}월 ${sel.day}일에 일정 추가',
                        hintStyle: TextStyle(color: colors.sub, fontSize: 15),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 11),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(32),
                          borderSide:
                              BorderSide(color: colors.pillBorder, width: 1.5),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(32),
                          borderSide: BorderSide(color: colors.text, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Material(
                    color: colors.fab,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      // 입력칸에 내용이 있으면 바로 그날 일정으로 추가,
                      // 비어 있으면 자세히 추가 화면
                      onTap: () {
                        if (_quick.text.trim().isNotEmpty) {
                          _quickAdd(_quick.text);
                        } else {
                          openEventEditor(context, date: sel);
                        }
                      },
                      child: SizedBox(
                        width: 46,
                        height: 46,
                        child: Icon(Icons.add, size: 28, color: colors.fabIcon),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  final CalColors colors;
  const _WeekdayHeader({required this.colors});

  @override
  Widget build(BuildContext context) {
    const names = ['일', '월', '화', '수', '목', '금', '토'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
      child: Row(
        children: List.generate(7, (i) {
          final ds = colors.dayStyle(i);
          return Expanded(
            child: Center(
              child: Text(names[i],
                  style: TextStyle(
                      fontSize: 12,
                      color: i == 0 || i == 6 ? ds.text : ds.text.withValues(alpha: 0.7),
                      fontWeight: ds.bold ? FontWeight.w800 : FontWeight.w600)),
            ),
          );
        }),
      ),
    );
  }
}

/// 왼쪽 위 삼선 메뉴
class AppDrawer extends StatelessWidget {
  final Future<void> Function() onImport;
  final Future<void> Function() onSync;
  final Future<void> Function() onChooseCalendars;
  const AppDrawer({
    super.key,
    required this.onImport,
    required this.onSync,
    required this.onChooseCalendars,
  });

  @override
  Widget build(BuildContext context) {
    final colors = CalColors.of(context);
    final prov = context.watch<CalendarProvider>();
    final years = prov.yearSources;
    final thisYear = DateTime.now().year;

    String two(int n) => n.toString().padLeft(2, '0');

    return Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
              child: Text('hagioCalender',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: colors.text)),
            ),
            ListTile(
              leading: const Icon(Icons.sync),
              title: Text('구글 캘린더 동기화 ($thisYear년)'),
              subtitle: const Text('올해 일정만 구글 캘린더 내용으로 바꿉니다'),
              onTap: () {
                Navigator.pop(context);
                onSync();
              },
            ),
            ListTile(
              leading: const Icon(Icons.checklist),
              title: const Text('동기화할 캘린더 선택'),
              onTap: () {
                Navigator.pop(context);
                onChooseCalendars();
              },
            ),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('CSV 불러오기'),
              subtitle: const Text('구글 캘린더 형식 CSV (.csv, .txt)'),
              onTap: () {
                Navigator.pop(context);
                onImport();
              },
            ),
            ListTile(
              leading: const Icon(Icons.event_note_outlined),
              title: const Text('구글 캘린더 ICS 불러오기'),
              subtitle: const Text('구글 캘린더 웹 → 설정 → 내보내기 파일 (.ics, .zip)'),
              onTap: () {
                Navigator.pop(context);
                onImport();
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('디자인 테마'),
              subtitle: Text('${prov.mode == Brightness.dark ? '다크' : '라이트'} · ${prov.themeLabel}'),
              onTap: () {
                final nav = Navigator.of(context);
                nav.pop();
                nav.push(MaterialPageRoute(builder: (_) => const ThemeScreen()));
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Row(
                children: [
                  const Icon(Icons.format_size, size: 22),
                  const SizedBox(width: 16),
                  const Expanded(child: Text('글씨 크기')),
                  Text('${(prov.textScale * 100).round()}%',
                      style: TextStyle(color: colors.sub)),
                  TextButton(
                    onPressed: () => prov.setTextScale(CalendarProvider.defaultScale),
                    child: const Text('기본'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: '작게',
                    icon: const Icon(Icons.text_decrease),
                    onPressed: () => prov.setTextScale(prov.textScale - 0.05),
                  ),
                  Expanded(
                    child: Slider(
                      value: prov.textScale,
                      min: CalendarProvider.minScale,
                      max: CalendarProvider.maxScale,
                      divisions: 14,
                      label: '${(prov.textScale * 100).round()}%',
                      onChanged: prov.setTextScale,
                    ),
                  ),
                  IconButton(
                    tooltip: '크게',
                    icon: const Icon(Icons.text_increase),
                    onPressed: () => prov.setTextScale(prov.textScale + 0.05),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('글씨를 키우면 하루에 보이는 일정 줄 수가 줄 수 있어요.',
                  style: TextStyle(fontSize: 12, color: colors.sub)),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
              child: Text('년도별 데이터 (마지막에 불러온 것만 표시)',
                  style: TextStyle(fontSize: 13, color: colors.sub)),
            ),
            if (years.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                child: Text('아직 불러온 데이터가 없습니다.',
                    style: TextStyle(color: colors.sub)),
              ),
            for (final e in years)
              ListTile(
                leading: Icon(e.value.src == 'google'
                    ? Icons.sync
                    : e.value.src == 'ics'
                        ? Icons.event_note_outlined
                        : Icons.description_outlined),
                title: Text('${e.key}년'),
                subtitle: Text(
                  '${e.value.src == 'google' ? '구글 동기화' : e.value.src == 'ics' ? 'ICS' : 'CSV'} · '
                  '${e.value.at.month}/${e.value.at.day} '
                  '${two(e.value.at.hour)}:${two(e.value.at.minute)} · '
                  '${prov.countYear(e.key)}개',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: '${e.key}년 데이터 삭제',
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      '${e.key}년 데이터 삭제',
                      '${e.key}년 일정 ${prov.countYear(e.key)}개를 모두 삭제할까요?\n'
                          '(앱에서 추가·수정한 일정 포함)',
                    );
                    if (ok) prov.deleteYear(e.key);
                  },
                ),
              ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: colors.changedBg,
                        borderRadius: BorderRadius.circular(4)),
                    child: Text('변경 일정',
                        style: TextStyle(
                            color: colors.changedText,
                            fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('앱에서 추가·수정한 일정',
                        style: TextStyle(fontSize: 13, color: colors.sub)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> confirmDialog(BuildContext context, String title, String message,
    {String ok = '삭제'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소')),
        TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ok, style: const TextStyle(color: Colors.red))),
      ],
    ),
  );
  return r == true;
}
