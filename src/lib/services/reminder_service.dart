import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/app_settings.dart';
import 'holiday_calendar.dart';
import 'state_store.dart';

/// 定时提醒服务。
///
/// 设计要点（不要改成"到点跑代码判断状态"）：
/// 1. 每次状态/设置变化时，重新排未来 N 天每天的固定时间通知（预约时替换）。
/// 2. 当天全部完成 → 取消当天催办；若开启 notifyWhenDone 则重新排一条"已完成"确认。
/// 3. 即时确认立刻 show()，并用 instantConfirmDate 做当天去重。
class ReminderService {
  static const _channelId = 'checkin_channel';
  static const _channelName = '打卡提醒';
  static const _channelDesc = '每日下班打卡提醒与完成确认';

  /// 当天通知 id 用日期编码，保证唯一且不冲突（如 20261207）。
  static int notificationIdFor(DateTime date) =>
      date.year * 10000 + date.month * 100 + date.day;

  /// 即时确认用独立 id，不与每日通知冲突。
  static const int instantConfirmId = 990001;

  final FlutterLocalNotificationsPlugin _plugin;
  final StateStore _store;
  final HolidayCalendar _calendar;

  ReminderService({
    FlutterLocalNotificationsPlugin? plugin,
    required StateStore store,
    required HolidayCalendar calendar,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _store = store,
        _calendar = calendar;

  FlutterLocalNotificationsPlugin get plugin => _plugin;

  Future<void> initialize() async {
    tzdata.initializeTimeZones();
    // 固定在北京时间；若用户不在中国可在此改 tz.getLocation('...')。
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));
    } catch (_) {
      // 时区数据缺失时退化为系统本地时间，不影响基本功能。
    }

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(initSettings);

    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      // Android 12+ 精确闹钟：部分 ROM 会打开系统设置页让用户授权。
      await android?.requestExactAlarmsPermission();
    }
  }

  NotificationDetails get _details {
    final android = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.max,
      priority: Priority.high,
      ticker: '打卡提醒',
      playSound: true,
      enableVibration: true,
    );
    return NotificationDetails(android: android);
  }

  DateTime _dateAtTime(DateTime date, AppSettings s) => DateTime(
        date.year,
        date.month,
        date.day,
        s.reminderHour,
        s.reminderMinute,
      );

  tz.TZDateTime _tzDateAtTime(DateTime date, AppSettings s) {
    final d = _dateAtTime(date, s);
    return tz.TZDateTime(tz.local, d.year, d.month, d.day, d.hour, d.minute);
  }

  /// 全量重排：先取消已有每日通知，再为未来 [days] 天的工作日排通知。
  /// 这是"预约时替换"的核心——通知内容在排程时就根据当天状态决定好。
  Future<void> rescheduleAll({int days = 60}) async {
    final settings = _store.settings;

    // 一次性取消全部待触发通知，再重排，避免残留旧内容。
    await _plugin.cancelAll();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (var i = 0; i < days; i++) {
      final date = DateTime(today.year, today.month, today.day + i);
      final override = _store.dateOverride(date);
      if (!_calendar.isWorkday(date, settings, override)) continue;

      final targetTime = _dateAtTime(date, settings);
      // 已过时间点就不再补排（避免深夜突然响）。
      if (targetTime.isBefore(now)) continue;

      final allDone = _store.isAllDone(date);
      final remaining = _store.remainingCount(date);

      if (allDone) {
        // 已完成：只有"已完成也通知"开启时才排确认，且即时确认已发过则不再重复。
        if (!settings.notifyWhenDone) continue;
        if (settings.instantConfirm &&
            _store.instantConfirmDate == dateKey(date)) {
          continue;
        }
        await _zonedSchedule(
          id: notificationIdFor(date),
          title: '今日打卡已完成 ✓',
          body: '${settings.timeLabel} · 全部 ${_store.enabledTargets.length} 项都打完了，安心下班。',
          scheduled: _tzDateAtTime(date, settings),
        );
      } else {
        if (!settings.remindOnIncomplete) continue;
        await _zonedSchedule(
          id: notificationIdFor(date),
          title: '该打卡了 ⏰',
          body: '今天还有 $remaining 项没打卡：${_pendingNames(date)}',
          scheduled: _tzDateAtTime(date, settings),
        );
      }
    }
  }

  String _pendingNames(DateTime date) {
    final done = _store.doneIds(date);
    final names = _store.enabledTargets
        .where((t) => !done.contains(t.id))
        .map((t) => t.label)
        .take(3)
        .join('、');
    return names.isEmpty ? '去看看清单' : names;
  }

  Future<void> _zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduled,
  }) async {
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      _details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: null, // 每次都是精确日期，不按"每天同一时间"重复
    );
  }

  /// 用户点了「去打卡」后调用：重排今天 + 未来通知（内容按新状态替换）。
  Future<void> refreshAfterStateChange() => rescheduleAll();

  /// 最后一项完成时，立刻弹一条确认（当天只弹一次）。
  Future<void> showInstantConfirmIfNeeded() async {
    final settings = _store.settings;
    if (!settings.instantConfirm) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_store.instantConfirmDate == dateKey(today)) return; // 当天去重

    await _plugin.show(
      instantConfirmId,
      '今日全部打卡完成 ✓',
      '${_store.enabledTargets.length} 项都打完了，收工！',
      _details,
    );
    await _store.setInstantConfirmDate(today);

    // 如果即时确认发过，19:00 的"已完成也通知"不再重复发。
    await rescheduleAll();
  }

  /// App 回到前台时调用：处理跨天情况，重排一次。
  Future<void> onResumed() async => rescheduleAll();

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}
