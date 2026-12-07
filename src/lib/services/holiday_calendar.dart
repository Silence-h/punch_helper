import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import 'state_store.dart';

/// 本地节假日表：放假日不提醒，调休补班日（即使是周末）照常提醒。
class HolidayCalendar {
  final Set<String> holidays;
  final Set<String> workdays;
  final String source;

  HolidayCalendar({
    required this.holidays,
    required this.workdays,
    required this.source,
  });

  static Future<HolidayCalendar> load() async {
    try {
      final raw = await rootBundle.loadString('assets/holidays_cn.json');
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return HolidayCalendar(
        holidays: (map['holidays'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toSet(),
        workdays: (map['workdays'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toSet(),
        source: map['source'] as String? ?? '内置节假日表',
      );
    } catch (_) {
      return HolidayCalendar(holidays: {}, workdays: {}, source: '未加载');
    }
  }

  /// 某天是否要打卡（决定是否排通知）。优先人工覆盖，其次节假日表，最后周末规则。
  bool isWorkday(DateTime date, AppSettings settings, String? override) {
    if (override == 'work') return true;
    if (override == 'rest') return false;

    final key = dateKey(date);
    if (settings.skipHolidays) {
      if (holidays.contains(key)) return false;
      if (workdays.contains(key)) return true; // 调休补班优先于周末
    }
    if (settings.skipWeekends) {
      if (date.weekday == DateTime.saturday ||
          date.weekday == DateTime.sunday) {
        return false;
      }
    }
    return true;
  }
}
