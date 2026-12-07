import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'services/holiday_calendar.dart';
import 'services/reminder_service.dart';
import 'services/state_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 收集启动阶段的问题，展示在界面上，避免 release 模式下静默白屏。
  // 定时排程一次会排 60 天，同类错误会重复几十次，这里去重并限量，避免刷屏。
  final startupIssues = <String>[];
  void addIssue(String message) {
    if (startupIssues.length >= 30) return;
    if (!startupIssues.contains(message)) startupIssues.add(message);
  }

  FlutterError.onError = (details) {
    addIssue(details.exceptionAsString());
    FlutterError.presentError(details);
  };
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    addIssue(error.toString());
    return true;
  };

  // 1. 本地存储：失败时用内存存储兜底，保证一定能进入界面。
  StateStore? store;
  try {
    store = await StateStore.create();
  } catch (e) {
    addIssue('本地存储读取失败：$e');
    try {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      store = await StateStore.create();
    } catch (e2) {
      addIssue('内存存储也失败：$e2');
    }
  }

  // 2. 节假日表：加载失败不影响主流程。
  HolidayCalendar calendar;
  try {
    calendar = await HolidayCalendar.load();
  } catch (e) {
    addIssue('节假日表加载失败：$e');
    calendar = HolidayCalendar(
      holidays: const <String>{},
      workdays: const <String>{},
      source: '未加载',
    );
  }

  // 3. 极端情况：存储完全不可用，至少显示可读的错误页而不是白屏。
  if (store == null) {
    runApp(_StartupFailureApp(issues: startupIssues));
    return;
  }

  final reminders = ReminderService(store: store, calendar: calendar);

  // 4. 通知初始化：任何失败都不能挡住主界面。
  try {
    await reminders.initialize();
  } catch (e) {
    addIssue('通知初始化失败：$e');
  }

  // 5. 排提醒：失败也不能挡住主界面。
  try {
    await reminders.rescheduleAll();
  } catch (e) {
    addIssue('提醒排程失败：$e');
  }

  // 6. 无论如何都进入主界面；如有问题，顶部显示提示条。
  runApp(
    PunchApp(
      store: store,
      calendar: calendar,
      reminders: reminders,
      startupIssues: startupIssues,
    ),
  );
}

/// 存储完全不可用时的兜底界面，绝不留白屏。
class _StartupFailureApp extends StatelessWidget {
  final List<String> issues;

  const _StartupFailureApp({required this.issues});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('打卡助手 - 启动失败')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('本地存储无法初始化，应用暂时不可用。'),
              const SizedBox(height: 12),
              const Text('请尝试重启手机后重新打开，或卸载重装。'),
              const SizedBox(height: 20),
              Expanded(
                child: SingleChildScrollView(
                  child: SelectableText(issues.join('\n\n')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
