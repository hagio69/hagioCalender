import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/event.dart';
import '../providers/calendar_provider.dart';
import '../services/holidays.dart';
import '../theme.dart';
import '../utils.dart';
import 'event_edit_screen.dart';
import 'month_screen.dart' show confirmDialog;

/// 날짜를 누르면 뜨는 하루 일정 카드 (좌우로 넘겨 다른 날 보기)
Future<void> showDayDetail(BuildContext context, DateTime day) {
  return showDialog(
    context: context,
    barrierColor: Colors.black54,
    builder: (_) => DayDetailDialog(initial: dateOnly(day)),
  );
}

class DayDetailDialog extends StatefulWidget {
  final DateTime initial;
  const DayDetailDialog({super.key, required this.initial});

  @override
  State<DayDetailDialog> createState() => _DayDetailDialogState();
}

class _DayDetailDialogState extends State<DayDetailDialog> {
  static const int _base = 5000;
  late final PageController _pc =
      PageController(initialPage: _base, viewportFraction: 0.88);

  DateTime _dayAt(int p) => DateTime(
      widget.initial.year, widget.initial.month, widget.initial.day + p - _base);

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 24),
      child: SizedBox(
        width: double.maxFinite,
        height: (h * 0.62).clamp(360.0, 640.0).toDouble(),
        child: PageView.builder(
          controller: _pc,
          onPageChanged: (p) =>
              context.read<CalendarProvider>().select(_dayAt(p)),
          itemBuilder: (_, p) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: _DayCard(day: _dayAt(p)),
          ),
        ),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  final DateTime day;
  const _DayCard({required this.day});

  @override
  Widget build(BuildContext context) {
    final colors = CalColors.of(context);
    final prov = context.watch<CalendarProvider>();
    final events = prov.eventsOn(day);
    final wd = day.weekday % 7;
    final dayColor = (wd == 0 || Holidays.isHoliday(day))
        ? colors.sunday
        : wd == 6
            ? colors.saturday
            : colors.text;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${day.day}',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: dayColor)),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text('${weekdayKo(day)}요일',
                      style: TextStyle(fontSize: 15, color: dayColor)),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('${day.year}년 ${day.month}월',
                      style: TextStyle(fontSize: 14, color: colors.sub)),
                ),
              ],
            ),
          ),
          Expanded(
            child: events.isEmpty
                ? Center(
                    child: Text('일정이 없습니다.',
                        style: TextStyle(color: colors.sub, fontSize: 15)))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: events.length,
                    itemBuilder: (_, i) => _EventTile(e: events[i]),
                  ),
          ),
          Divider(height: 1, color: colors.divider),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                foregroundColor: colors.text,
              ),
              onPressed: () => openEventEditor(context, date: day),
              icon: const Icon(Icons.add),
              label: const Text('일정 추가', style: TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  final CalEvent e;
  const _EventTile({required this.e});

  @override
  Widget build(BuildContext context) {
    final colors = CalColors.of(context);
    final titleStyle = TextStyle(
      fontSize: 15,
      color: e.changed ? colors.changedText : colors.text,
      fontWeight: e.changed ? FontWeight.w700 : FontWeight.w500,
    );
    Widget title = Text(e.title, style: titleStyle);
    if (e.changed) {
      title = Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          color: colors.changedBg,
          borderRadius: BorderRadius.circular(4),
        ),
        child: title,
      );
    }

    return InkWell(
      onTap: e.holiday ? null : () => openEventEditor(context, event: e),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 6, 8),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 36,
              decoration: BoxDecoration(
                color: colors.bar(e),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  const SizedBox(height: 3),
                  Text(e.holiday ? '공휴일' : e.timeLabel(),
                      style: TextStyle(fontSize: 13, color: colors.sub)),
                  if (e.location.isNotEmpty)
                    Text(e.location,
                        style: TextStyle(fontSize: 13, color: colors.sub)),
                ],
              ),
            ),
            if (!e.holiday)
              IconButton(
                icon: Icon(Icons.delete_outline, color: colors.sub),
                tooltip: '삭제',
                onPressed: () async {
                  final prov = context.read<CalendarProvider>();
                  final ok =
                      await confirmDialog(context, '일정 삭제', '"${e.title}" 일정을 삭제할까요?');
                  if (ok) prov.delete(e.id);
                },
              ),
          ],
        ),
      ),
    );
  }
}
