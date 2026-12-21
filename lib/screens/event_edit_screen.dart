import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/event.dart';
import '../providers/calendar_provider.dart';
import '../theme.dart';
import '../utils.dart';
import 'month_screen.dart' show confirmDialog;

Future<void> openEventEditor(BuildContext context,
    {CalEvent? event, DateTime? date}) {
  return Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => EventEditScreen(event: event, initialDate: date),
    ),
  );
}

/// 일정 추가 / 수정 / 삭제
class EventEditScreen extends StatefulWidget {
  final CalEvent? event;
  final DateTime? initialDate;
  const EventEditScreen({super.key, this.event, this.initialDate});

  @override
  State<EventEditScreen> createState() => _EventEditScreenState();
}

class _EventEditScreenState extends State<EventEditScreen> {
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _desc;
  late bool _allDay;
  late DateTime _startDate;
  late DateTime _endDate;
  late int _startMin;
  int? _endMin;

  bool get _isNew => widget.event == null;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    _title = TextEditingController(text: e?.title ?? '');
    _location = TextEditingController(text: e?.location ?? '');
    _desc = TextEditingController(text: e?.description ?? '');
    if (e != null) {
      _allDay = e.allDay;
      _startDate = e.startDate;
      _endDate = e.endDate;
      _startMin = e.startMin ?? 9 * 60;
      _endMin = e.allDay ? (_startMin + 60) : e.endMin;
    } else {
      final d = dateOnly(widget.initialDate ?? DateTime.now());
      final now = DateTime.now();
      _allDay = false;
      _startDate = d;
      _endDate = d;
      _startMin = ((now.hour + 1) % 24) * 60;
      _endMin = _startMin + 60;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  TimeOfDay _tod(int m) => TimeOfDay(hour: (m ~/ 60) % 24, minute: m % 60);

  Future<void> _pickDate(bool start) async {
    final init = start ? _startDate : _endDate;
    final d = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(1990),
      lastDate: DateTime(2100),
    );
    if (d == null) return;
    setState(() {
      if (start) {
        final shift = dayNumber(d) - dayNumber(_startDate);
        _startDate = d;
        _endDate = fromDayNumber(dayNumber(_endDate) + shift);
      } else {
        if (dayNumber(d) < dayNumber(_startDate)) {
          _toast('종료 날짜는 시작 날짜보다 빠를 수 없습니다.');
          return;
        }
        _endDate = d;
      }
    });
  }

  Future<void> _pickTime(bool start) async {
    final cur = start ? _startMin : (_endMin ?? _startMin + 60);
    final t = await showTimePicker(context: context, initialTime: _tod(cur));
    if (t == null) return;
    setState(() {
      final m = t.hour * 60 + t.minute;
      if (start) {
        final dur = _endMin == null ? null : _endMin! - _startMin;
        _startMin = m;
        if (dur != null && sameDay(_startDate, _endDate)) {
          _endMin = (m + dur).clamp(0, 1440).toInt();
        }
      } else {
        _endMin = m;
      }
    });
  }

  bool _differs(CalEvent a, CalEvent b) =>
      a.title != b.title ||
      !sameDay(a.startDate, b.startDate) ||
      !sameDay(a.endDate, b.endDate) ||
      a.allDay != b.allDay ||
      a.startMin != b.startMin ||
      a.endMin != b.endMin ||
      a.description != b.description ||
      a.location != b.location;

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      _toast('제목을 입력해 주세요.');
      return;
    }
    if (!_allDay &&
        _endMin != null &&
        sameDay(_startDate, _endDate) &&
        _endMin! < _startMin) {
      _toast('종료 시간이 시작 시간보다 빠릅니다.');
      return;
    }
    final orig = widget.event;
    final e = CalEvent(
      id: orig?.id ?? newId(),
      title: title,
      startDate: _startDate,
      endDate: _endDate,
      allDay: _allDay,
      startMin: _allDay ? null : _startMin,
      endMin: _allDay ? null : _endMin,
      description: _desc.text.trim(),
      location: _location.text.trim(),
      isPrivate: orig?.isPrivate ?? false,
      base: orig?.base ?? false,
      source: orig?.source,
    );
    if (orig != null) {
      if (!_differs(orig, e)) {
        Navigator.pop(context);
        return;
      }
      e.modified = orig.base;
    }
    context.read<CalendarProvider>().upsert(e);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final prov = context.read<CalendarProvider>();
    final nav = Navigator.of(context);
    final ok = await confirmDialog(
        context, '일정 삭제', '"${widget.event!.title}" 일정을 삭제할까요?');
    if (!ok) return;
    prov.delete(widget.event!.id);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = CalColors.of(context);
    final e = widget.event;
    final label = TextStyle(fontSize: 16, color: colors.text);
    final value = TextStyle(
        fontSize: 16, color: colors.text, fontWeight: FontWeight.w600);

    Widget dateRow(String name, bool start) {
      final d = start ? _startDate : _endDate;
      final m = start ? _startMin : _endMin;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Row(
          children: [
            SizedBox(width: 48, child: Text(name, style: label)),
            TextButton(
              onPressed: () => _pickDate(start),
              child: Text(fmtDate(d), style: value),
            ),
            const Spacer(),
            if (!_allDay)
              TextButton(
                onPressed: () => _pickTime(start),
                child: Text(m == null ? '시간 없음' : fmtTime(m), style: value),
              ),
            if (!_allDay && !start && _endMin != null)
              IconButton(
                icon: Icon(Icons.close, size: 18, color: colors.sub),
                tooltip: '종료 시간 지우기',
                onPressed: () => setState(() => _endMin = null),
              ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(_isNew ? '일정 추가' : '일정 수정'),
        actions: [
          TextButton(
            onPressed: _save,
            child: Text('저장',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.text)),
          ),
        ],
      ),
      body: ListView(
        children: [
          if (e != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: e.changed ? colors.changedBg : colors.baseBg,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      !e.base
                          ? '앱에서 추가한 일정'
                          : e.modified
                              ? '수정된 일정'
                              : e.source == 'google'
                                  ? '구글 캘린더 일정'
                                  : e.source == 'ics'
                                      ? 'ICS 일정'
                                      : 'CSV 일정',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: e.changed ? colors.changedText : colors.baseText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
            child: TextField(
              controller: _title,
              autofocus: _isNew,
              style: TextStyle(fontSize: 22, color: colors.text),
              decoration: InputDecoration(
                hintText: '제목',
                hintStyle: TextStyle(color: colors.sub),
                border: InputBorder.none,
              ),
            ),
          ),
          Divider(color: colors.divider),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            title: Text('종일', style: label),
            value: _allDay,
            onChanged: (v) => setState(() {
              _allDay = v;
              if (!v && _endMin == null) _endMin = _startMin + 60;
            }),
          ),
          dateRow('시작', true),
          dateRow('종료', false),
          Divider(color: colors.divider),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: TextField(
              controller: _location,
              style: TextStyle(color: colors.text),
              decoration: InputDecoration(
                icon: Icon(Icons.place_outlined, color: colors.sub),
                hintText: '장소',
                hintStyle: TextStyle(color: colors.sub),
                border: InputBorder.none,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: TextField(
              controller: _desc,
              minLines: 2,
              maxLines: 8,
              style: TextStyle(color: colors.text),
              decoration: InputDecoration(
                icon: Icon(Icons.notes, color: colors.sub),
                hintText: '메모',
                hintStyle: TextStyle(color: colors.sub),
                border: InputBorder.none,
              ),
            ),
          ),
          if (!_isNew) ...[
            const SizedBox(height: 24),
            Center(
              child: TextButton.icon(
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: const Text('일정 삭제',
                    style: TextStyle(color: Colors.red, fontSize: 16)),
              ),
            ),
          ],
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
