import 'package:flutter/material.dart';

import '../models/checkin_target.dart';
import '../services/app_launcher.dart';
import '../services/holiday_calendar.dart';
import '../services/reminder_service.dart';
import '../services/state_store.dart';
import '../widgets/target_card.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final StateStore store;
  final HolidayCalendar calendar;
  final ReminderService reminders;

  const HomeScreen({
    super.key,
    required this.store,
    required this.calendar,
    required this.reminders,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late DateTime _today;

  @override
  void initState() {
    super.initState();
    _today = DateTime.now();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 从企微/另一个 App 切回来时，刷新状态并重排通知（跨天也在这里处理）。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final now = DateTime.now();
      final newDay = DateTime(now.year, now.month, now.day);
      if (newDay != _today) {
        setState(() => _today = newDay);
      } else {
        setState(() {});
      }
      widget.reminders.onResumed();
    }
  }

  List<CheckinTarget> get _targets => widget.store.enabledTargets;

  bool get _allDone => widget.store.isAllDone(_today);

  Future<void> _onCheckin(CheckinTarget target) async {
    // 1) 点按钮即算完成（无二次确认）
    await widget.store.markDone(_today, target.id);
    setState(() {});

    // 2) 重排通知：当天状态变化即时生效
    await widget.reminders.refreshAfterStateChange();

    // 3) 如果这是最后一项，按需弹即时确认
    if (widget.store.isAllDone(_today)) {
      await widget.reminders.showInstantConfirmIfNeeded();
    }

    // 4) 跳转目标 App / 网页。失败也保持"已完成"，并给出提示。
    final ok = await AppLauncher.launch(target);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('没能自动打开「${target.label}」，请手动切换到它打卡。'),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _resetToday() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重置今日打卡？'),
        content: const Text('今天所有完成标记会被清除，可重新走一遍流程。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('重置'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.store.unmarkAll(_today);
    await widget.reminders.refreshAfterStateChange();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final targets = _targets;
    final doneIds = widget.store.doneIds(_today);
    final remaining = widget.store.remainingCount(_today);
    final settings = widget.store.settings;
    final override = widget.store.dateOverride(_today);
    final isWorkday = widget.calendar.isWorkday(_today, settings, override);

    // 下一个未完成项：用来高亮
    int? nextIndex;
    for (var i = 0; i < targets.length; i++) {
      if (!doneIds.contains(targets[i].id)) {
        nextIndex = i;
        break;
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('打卡助手'),
        actions: [
          IconButton(
            tooltip: '设置',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(
                    store: widget.store,
                    calendar: widget.calendar,
                    reminders: widget.reminders,
                  ),
                ),
              );
              setState(() {});
            },
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _buildHeader(context, colorScheme, isWorkday, remaining),
            const SizedBox(height: 18),
            if (targets.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(Icons.playlist_add, size: 40,
                          color: colorScheme.onSurface.withOpacity(0.4)),
                      const SizedBox(height: 10),
                      const Text('还没有打卡目标'),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SettingsScreen(
                                store: widget.store,
                                calendar: widget.calendar,
                                reminders: widget.reminders,
                              ),
                            ),
                          );
                          setState(() {});
                        },
                        child: const Text('去设置里添加'),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...List.generate(targets.length, (i) {
                final t = targets[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TargetCard(
                    target: t,
                    order: i + 1,
                    done: doneIds.contains(t.id),
                    isNext: nextIndex == i,
                    onTap: () => _onCheckin(t),
                  ),
                );
              }),
            const SizedBox(height: 8),
            if (_allDone)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.celebration_outlined, color: colorScheme.primary),
                    const SizedBox(width: 8),
                    Text('今日全部完成，安心下班 🎉',
                        style: TextStyle(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            TextButton.icon(
              onPressed: _resetToday,
              icon: const Icon(Icons.restart_alt, size: 16),
              label: const Text('重置今日状态'),
            ),
            const SizedBox(height: 8),
            Center(
              child: OutlinedButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SettingsScreen(
                        store: widget.store,
                        calendar: widget.calendar,
                        reminders: widget.reminders,
                      ),
                    ),
                  );
                  setState(() {});
                },
                icon: const Icon(Icons.settings_outlined, size: 16),
                label: const Text('设置提醒时间 / 打卡目标'),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              '下次提醒：${settings.timeLabel}${isWorkday ? '' : '（今天休息，不提醒）'}\n'
              '数据仅存本机 · 不联网 · 不读取企业微信',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurface.withOpacity(0.5),
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ColorScheme colorScheme,
      bool isWorkday, int remaining) {
    final now = DateTime.now();
    final weekday = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'][now.weekday - 1];
    return Card(
      color: colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${now.month}月${now.day}日 · $weekday',
              style: TextStyle(fontSize: 14, color: colorScheme.onPrimaryContainer.withOpacity(0.75)),
            ),
            const SizedBox(height: 8),
            Text(
              _allDone ? '今天的任务都完成了' : '还有 $remaining 项待打卡',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            if (!isWorkday) ...[
              const SizedBox(height: 6),
              Text('今天是休息日（可在设置里覆盖为补班）',
                  style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onPrimaryContainer.withOpacity(0.7))),
            ],
          ],
        ),
      ),
    );
  }
}
