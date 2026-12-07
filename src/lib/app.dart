import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/holiday_calendar.dart';
import 'services/reminder_service.dart';
import 'services/state_store.dart';

class PunchApp extends StatelessWidget {
  final StateStore store;
  final HolidayCalendar calendar;
  final ReminderService reminders;

  /// 启动阶段收集到的问题；非空时在界面顶部显示，便于定位白屏原因。
  final List<String> startupIssues;

  const PunchApp({
    super.key,
    required this.store,
    required this.calendar,
    required this.reminders,
    this.startupIssues = const <String>[],
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '打卡助手',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D32)),
        useMaterial3: true,
      ),
      home: HomeScreen(store: store, calendar: calendar, reminders: reminders),
      builder: (context, child) {
        if (startupIssues.isEmpty) return child ?? const SizedBox.shrink();
        return Stack(
          children: [
            child ?? const SizedBox.shrink(),
            _StartupIssueBanner(issues: startupIssues),
          ],
        );
      },
    );
  }
}

/// 顶部红色提示条：点箭头展开可查看完整错误，方便把错误文字发我定位。
class _StartupIssueBanner extends StatefulWidget {
  final List<String> issues;

  const _StartupIssueBanner({required this.issues});

  @override
  State<_StartupIssueBanner> createState() => _StartupIssueBannerState();
}

class _StartupIssueBannerState extends State<_StartupIssueBanner> {
  bool _expanded = false;
  bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    return Positioned(
      // 放底部，避免遮住顶部 AppBar 的设置按钮
      bottom: 0,
      left: 0,
      right: 0,
      child: Material(
        color: Colors.red.shade50,
        elevation: 4,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: Icon(Icons.error_outline, color: Colors.red.shade700),
                title: Text(
                  '启动时有 ${widget.issues.length} 项问题，点此展开',
                  style: TextStyle(color: Colors.red.shade900, fontSize: 14),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      color: Colors.red.shade700,
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      color: Colors.red.shade700,
                      tooltip: '关闭提示',
                      onPressed: () => setState(() => _dismissed = true),
                    ),
                  ],
                ),
                onTap: () => setState(() => _expanded = !_expanded),
              ),
              if (_expanded)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  height: 180,
                  child: SingleChildScrollView(
                    child: SelectableText(
                      widget.issues.join('\n\n'),
                      style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
