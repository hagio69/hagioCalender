import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/event.dart';
import '../providers/calendar_provider.dart';
import '../services/holidays.dart';
import '../theme.dart';
import '../utils.dart';

/// 한 달 달력 (5~6주, 화면 높이에 맞춰 꽉 채움)
class MonthGrid extends StatelessWidget {
  final DateTime month;
  final void Function(DateTime day) onDayTap;

  const MonthGrid({super.key, required this.month, required this.onDayTap});

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<CalendarProvider>();
    final first = DateTime(month.year, month.month, 1);
    final offset = first.weekday % 7; // 일요일 = 0
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final rows = (offset + daysInMonth + 6) ~/ 7;

    return LayoutBuilder(builder: (context, c) {
      final rowH = c.maxHeight / rows;
      return Column(
        children: List.generate(rows, (r) {
          final days = List.generate(
            7,
            (i) => DateTime(month.year, month.month, 1 - offset + r * 7 + i),
          );
          return SizedBox(
            height: rowH,
            child: WeekRow(
              days: days,
              month: month.month,
              provider: prov,
              onDayTap: onDayTap,
            ),
          );
        }),
      );
    });
  }
}

class _Seg {
  final CalEvent e;
  final int start;
  int end;
  int lane = 0;
  _Seg(this.e, this.start) : end = start;
  int get len => end - start + 1;
}

/// 한 주(7일) 줄. 여러 날 일정은 막대로 이어서 그린다.
class WeekRow extends StatelessWidget {
  final List<DateTime> days;
  final int month;
  final CalendarProvider provider;
  final void Function(DateTime day) onDayTap;

  const WeekRow({
    super.key,
    required this.days,
    required this.month,
    required this.provider,
    required this.onDayTap,
  });


  /// 하루에 보이는 최대 줄 수 (넘치면 마지막 줄에 +N)
  static const int maxVisible = 6;

  @override
  Widget build(BuildContext context) {
    final colors = CalColors.of(context);
    final today = dateOnly(DateTime.now());
    final selected = provider.selected;

    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      final cellW = w / 7;
      // 글씨 크기에 맞춰 날짜 영역과 일정 한 줄 높이를 정하고,
      // 남는 높이를 6줄에 나눠 채운다.
      final scale = provider.textScale;
      final headerH = 13 * scale * 1.2 + 3.5;
      final minLane = 11 * scale * 1.15 + 1.8;
      final avail = h - headerH - 2;
      var maxLanes = (avail / minLane).floor();
      if (maxLanes > maxVisible) maxLanes = maxVisible;
      if (maxLanes < 0) maxLanes = 0;
      var laneH = maxLanes > 0 ? avail / maxLanes : minLane;
      if (laneH > minLane * 1.4) laneH = minLane * 1.4;

      // 1) 이번 주에 걸친 일정 모으기
      final segMap = <String, _Seg>{};
      for (var col = 0; col < 7; col++) {
        for (final e in provider.eventsOn(days[col])) {
          segMap.putIfAbsent(e.id, () => _Seg(e, col)).end = col;
        }
      }
      final segs = segMap.values.toList()
        ..sort((a, b) {
          if (a.start != b.start) return a.start.compareTo(b.start);
          if (a.len != b.len) return b.len.compareTo(a.len);
          return compareEvents(a.e, b.e);
        });

      // 2) 줄(lane) 배치
      final occ = <List<bool>>[];
      for (final s in segs) {
        var lane = 0;
        while (true) {
          if (lane == occ.length) occ.add(List.filled(7, false));
          var free = true;
          for (var i = s.start; i <= s.end; i++) {
            if (occ[lane][i]) {
              free = false;
              break;
            }
          }
          if (free) {
            for (var i = s.start; i <= s.end; i++) {
              occ[lane][i] = true;
            }
            s.lane = lane;
            break;
          }
          lane++;
        }
      }

      // 3) 넘치는 일정은 "+N"
      final overflowDay = List.filled(7, false);
      for (final s in segs) {
        if (s.lane >= maxLanes) {
          for (var i = s.start; i <= s.end; i++) {
            overflowDay[i] = true;
          }
        }
      }
      bool isHidden(_Seg s) {
        if (maxLanes <= 0) return true;
        if (s.lane >= maxLanes) return true;
        if (s.lane == maxLanes - 1) {
          for (var i = s.start; i <= s.end; i++) {
            if (overflowDay[i]) return true;
          }
        }
        return false;
      }

      final hiddenCount = List.filled(7, 0);
      final children = <Widget>[];

      // 날짜 숫자
      for (var col = 0; col < 7; col++) {
        final d = days[col];
        final inMonth = d.month == month;
        final isToday = sameDay(d, today);
        final ds = colors.dayStyle(col, holiday: Holidays.isHoliday(d));
        if (ds.bg != null) {
          // 요일별 칸 배경 (맨 뒤에 그림)
          children.insert(
            0,
            Positioned(
              left: col * cellW + 0.5,
              top: 0.5,
              width: cellW - 1,
              height: h - 1,
              child: Opacity(
                opacity: inMonth ? 1 : 0.45,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: ds.bg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          );
        }
        Widget num = Text(
          '${d.day}',
          style: TextStyle(
            fontSize: 13,
            height: 1.2,
            fontWeight: ds.bold ? FontWeight.w800 : FontWeight.w500,
            color: isToday ? colors.todayText : ds.text,
          ),
        );
        if (isToday) {
          num = Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
            decoration: BoxDecoration(
              color: colors.todayBg,
              borderRadius: BorderRadius.circular(5),
            ),
            child: num,
          );
        }
        children.add(Positioned(
          left: col * cellW,
          top: 1.5,
          width: cellW,
          height: headerH - 2,
          child: Opacity(
            opacity: inMonth ? 1 : 0.4,
            child: Center(child: num),
          ),
        ));
      }

      // 일정 칩
      for (final s in segs) {
        if (isHidden(s)) {
          for (var i = s.start; i <= s.end; i++) {
            hiddenCount[i]++;
          }
          continue;
        }
        var allOut = true;
        for (var i = s.start; i <= s.end; i++) {
          if (days[i].month == month) allOut = false;
        }
        final (bg, fg) = colors.chip(s.e);
        children.add(Positioned(
          left: s.start * cellW + 1.5,
          width: s.len * cellW - 3,
          top: headerH + s.lane * laneH,
          height: laneH - 1.5,
          child: Opacity(
            opacity: allOut ? 0.4 : 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 2.5),
              alignment: s.len > 1 ? Alignment.center : Alignment.centerLeft,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                s.e.title,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.15,
                  color: fg,
                  fontWeight: s.e.changed ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ));
      }

      // +N
      if (maxLanes >= 1) {
        for (var col = 0; col < 7; col++) {
          if (hiddenCount[col] == 0) continue;
          children.add(Positioned(
            left: col * cellW + 1.5,
            width: cellW - 3,
            top: headerH + (maxLanes - 1) * laneH,
            height: laneH - 1.5,
            child: Opacity(
              opacity: days[col].month == month ? 1 : 0.4,
              child: Padding(
                padding: const EdgeInsets.only(left: 5),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '+${hiddenCount[col]}',
                    style: TextStyle(fontSize: 11, color: colors.sub),
                  ),
                ),
              ),
            ),
          ));
        }
      }

      // 선택된 날 테두리
      for (var col = 0; col < 7; col++) {
        if (!sameDay(days[col], selected)) continue;
        children.add(Positioned(
          left: col * cellW + 0.5,
          top: 1,
          width: cellW - 1,
          height: h - 2,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: colors.select, width: 1.5),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ));
      }

      // 터치 영역
      children.add(Positioned.fill(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: List.generate(
            7,
            (col) => Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onDayTap(days[col]),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ));

      return Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.divider, width: 0.8)),
        ),
        child: ClipRect(child: Stack(children: children)),
      );
    });
  }
}
