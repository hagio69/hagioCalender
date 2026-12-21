import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/event.dart';

/// 년도별로 마지막에 불러온 출처 ('csv' | 'google')와 시각
class YearSource {
  final String src;
  final DateTime at;
  YearSource(this.src, this.at);

  Map<String, dynamic> toJson() => {'src': src, 'at': at.toIso8601String()};

  factory YearSource.fromJson(Map<String, dynamic> j) => YearSource(
        (j['src'] ?? 'csv') as String,
        DateTime.tryParse((j['at'] ?? '') as String) ?? DateTime.now(),
      );
}

class StoredData {
  final List<CalEvent> events;
  final Map<int, YearSource> years;
  StoredData(this.events, this.years);
}

/// 휴대폰 내부(앱 전용 폴더)에 일정을 JSON 파일로 저장
class EventStorage {
  Future<void> _pending = Future.value();

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/hagio_events.json');
  }

  Future<StoredData> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return StoredData([], {});
      final raw = jsonDecode(await f.readAsString());
      List<dynamic> list;
      final years = <int, YearSource>{};
      if (raw is List) {
        list = raw; // 예전 형식
      } else {
        final m = raw as Map<String, dynamic>;
        list = (m['events'] ?? []) as List<dynamic>;
        final y = (m['years'] ?? {}) as Map<String, dynamic>;
        y.forEach((k, v) {
          final year = int.tryParse(k);
          if (year != null) {
            years[year] = YearSource.fromJson(v as Map<String, dynamic>);
          }
        });
      }
      final events = list
          .map((e) => CalEvent.fromJson(e as Map<String, dynamic>))
          .toList();
      return StoredData(events, years);
    } catch (_) {
      return StoredData([], {});
    }
  }

  /// 저장은 순서대로 하나씩 처리 (임시 파일에 쓰고 교체)
  Future<void> save(List<CalEvent> events, Map<int, YearSource> years) {
    final data = jsonEncode({
      'v': 2,
      'events': events.map((e) => e.toJson()).toList(),
      'years': years.map((k, v) => MapEntry('$k', v.toJson())),
    });
    _pending = _pending.then((_) async {
      try {
        final f = await _file();
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsString(data, flush: true);
        await tmp.rename(f.path);
      } catch (_) {}
    });
    return _pending;
  }
}
