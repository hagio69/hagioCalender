import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/calendar_provider.dart';
import '../theme.dart';
import '../utils.dart';
import 'event_edit_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final colors = CalColors.of(context);
    final prov = context.watch<CalendarProvider>();
    final results = prov.search(_q);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          style: TextStyle(fontSize: 18, color: colors.text),
          decoration: InputDecoration(
            hintText: '일정 검색',
            hintStyle: TextStyle(color: colors.sub),
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _q = v),
        ),
      ),
      body: _q.trim().isEmpty
          ? const SizedBox.shrink()
          : results.isEmpty
              ? Center(
                  child: Text('검색 결과가 없습니다.',
                      style: TextStyle(color: colors.sub)))
              : ListView.separated(
                  itemCount: results.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: colors.divider),
                  itemBuilder: (_, i) {
                    final e = results[i];
                    return ListTile(
                      title: e.changed
                          ? Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: colors.changedBg,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(e.title,
                                    style: TextStyle(
                                        color: colors.changedText,
                                        fontWeight: FontWeight.w700)),
                              ),
                            )
                          : Text(e.title),
                      subtitle: Text('${fmtDate(e.startDate)}  ${e.timeLabel()}',
                          style: TextStyle(color: colors.sub)),
                      onTap: () => openEventEditor(context, event: e),
                    );
                  },
                ),
    );
  }
}
