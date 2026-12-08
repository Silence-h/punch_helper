import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/app_settings.dart';
import 'holiday_calendar.dart';
import 'state_store.dart';

/// 定时提醒服务。
///
/// 支持"上班 / 下班"两个独立时段：
/// 1. 每个时段各自开关、各自时间、各自完成状态，互不影响。
/// 2. 每次状态/设置变化时，重新排未来 N 天两个时段的通知（预约时替换）。
/// 3. 某时段全部完成 → 取消该时段催办；若开启 notifyWhenDone 则排"已完成"确认。
/// 4. 即时确认立刻 show()，并按 日期+时段 去重。
class ReminderService {
  static const _channelId = 'checkin_channel';
  static const _channelName = '打卡提醒';
  static const _channelDesc = '上下班打卡提醒与完成确认';

  /// 某天某时段的通知 id，保证两个时段不冲突（如 202612081 / 202612082）。
  static int notificationIdFor(DateTime date, ReminderSlot slot) {
    final base = date.year * 10000 + date.month * 100 + date.day;
    return base * 10 + (slot == ReminderSlot.morning ? 1 : 2);
  }

  /// 即时确认用独立 id，不与每日通知冲突，且区分时段。
  static int instantConfirmIdFor(ReminderSlot slot) =>
      slot == ReminderSlot.morning ? 990001 : 990002;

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

  DateTime _dateAtTime(DateTime date, ReminderSlot slot, AppSettings s) =>
      DateTime(
        date.year,
        date.month,
        date.day,
        s.hourFor(slot),
        s.minuteFor(slot),
      );

  tz.TZDateTime _tzDateAtTime(DateTime date, ReminderSlot slot, AppSettings s) {
    final d = _dateAtTime(date, slot, s);
    return tz.TZDateTime(tz.local, d.year, d.month, d.day, d.hour, d.minute);
  }

  /// 全量重排：先取消已有通知，再为未来 [days] 天两个时段排通知。
  /// 每个时段独立判断开关、工作日、时间点与完成状态。
  Future<void> rescheduleAll({int days = 60}) async {
    final settings = _store.settings;

    // 一次性取消全部待触发通知，再重排，避免残留旧内容。
    await _plugin.cancelAll();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (final slot in ReminderSlot.values) {
      if (!settings.enabledFor(slot)) continue; // 关掉的时段完全不排

      for (var i = 0; i < days; i++) {
        final date = DateTime(today.year, today.month, today.day + i);
        final override = _store.dateOverride(date);
        if (!_calendar.isWorkday(date, settings, override)) continue;

        final targetTime = _dateAtTime(date, slot, settings);
        // 已过时间点就不再补排（避免深夜突然响）。
        if (!targetTime.isAfter(now)) continue;

        final allDone = _store.isAllDone(date, slot);
        final remaining = _store.remainingCount(date, slot);
        final slotLabel = slot.label;

        if (allDone) {
          // 已完成：只有"已完成也通知"开启时才排确认。
          if (!settings.notifyWhenDone) continue;
          await _zonedSchedule(
            id: notificationIdFor(date, slot),
            title: '$slotLabel打卡已完成 ✓',
            body: '${settings.timeLabelFor(slot)} · ${slot.label}打卡全部 ${_store.enabledTargets.length} 项已完成。',
            scheduled: _tzDateAtTime(date, slot, settings),
          );
        } else {
          if (!settings.remindOnIncomplete) continue;
          await _zonedSchedule(
            id: notificationIdFor(date, slot),
            title: '该$slotLabel打卡了 ⏰',
            body: '今天$slotLabel还有 $remaining 项没打卡：${_pendingNames(date, slot)}',
            scheduled: _tzDateAtTime(date, slot, settings),
          );
        }
      }
    }
  }

  String _pendingNames(DateTime date, ReminderSlot slot) {
    final done = _store.doneIds(date, slot);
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

  /// 用户点了某时段的「去打卡」后调用：重排两个时段（内容按新状态替换）。
  Future<void> refreshAfterStateChange() => rescheduleAll();

  /// 某时段最后一项完成时，立刻弹一条确认（该时段当天只弹一次）。
  Future<void> showInstantConfirmIfNeeded(ReminderSlot slot) async {
    final settings = _store.settings;
    if (!settings.instantConfirm) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_store.instantConfirmSent(today, slot)) return;

    await _plugin.show(
      instantConfirmIdFor(slot),
      '${slot.label}打卡全部完成 ✓',
      '${_store.enabledTargets.length} 项都打完了，收工！',
      _details,
    );
    await _store.markInstantConfirmSent(today, slot);

    // 即时确认发过，该时段设定时间的"已完成也通知"不再重复发。
    await rescheduleAll();
  }

  /// App 回到前台时调用：处理跨天情况，重排一次。
  Future<void> onResumed() async => rescheduleAll();

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}
