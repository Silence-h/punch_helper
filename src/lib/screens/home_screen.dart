import 'package:flutter/material.dart';

import '../models/app_settings.dart';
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

  Future<void> _onCheckin(ReminderSlot slot, CheckinTarget target) async {
    // 1) 点按钮即算该时段完成（无二次确认）
    await widget.store.markDone(_today, slot, target.id);
    setState(() {});

    // 2) 重排通知：当天状态变化即时生效
    await widget.reminders.refreshAfterStateChange();

    // 3) 如果这是该时段最后一项，按需弹即时确认
    if (widget.store.isAllDone(_today, slot)) {
      await widget.reminders.showInstantConfirmIfNeeded(slot);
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

  Future<void> _resetSlot(ReminderSlot slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('重置${slot.label}打卡？'),
        content: Text('${slot.label}时段的完成标记会被清除，可重新走一遍流程。'),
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
    await widget.store.unmarkAll(_today, slot: slot);
    await widget.reminders.refreshAfterStateChange();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final targets = _targets;
    final settings = widget.store.settings;
    final override = widget.store.dateOverride(_today);
    final isWorkday = widget.calendar.isWorkday(_today, settings, override);

    final activeSlots =
        ReminderSlot.values.where((s) => settings.enabledFor(s)).toList();

    // 先算出时段区块列表，避免在 collection-if 的 else 分支里用展开运算符。
    final List<Widget> slotSections;
    if (targets.isEmpty) {
      slotSections = <Widget>[];
    } else if (activeSlots.isEmpty) {
      slotSections = [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              '上班和下班提醒都关闭了，去设置里打开至少一个时段。',
              textAlign: TextAlign.center,
              style: TextStyle(color: colorScheme.onSurface.withOpacity(0.6)),
            ),
          ),
        ),
      ];
    } else {
      slotSections = activeSlots
          .map((slot) => _buildSlotSection(context, colorScheme, slot, settings, targets))
          .toList();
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
            _buildHeader(context, colorScheme, isWorkday, activeSlots),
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
              ...slotSections,
            const SizedBox(height: 20),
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
              '上班 ${settings.timeLabelFor(ReminderSlot.morning)} · '
              '下班 ${settings.timeLabelFor(ReminderSlot.evening)}\n'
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

  /// 单个时段区块：上班 / 下班，各自独立的目标卡片与完成状态。
  Widget _buildSlotSection(
    BuildContext context,
    ColorScheme colorScheme,
    ReminderSlot slot,
    AppSettings settings,
    List<CheckinTarget> targets,
  ) {
    final doneSet = widget.store.doneIds(_today, slot);
    final remaining = widget.store.remainingCount(_today, slot);
    final isAllDone = widget.store.isAllDone(_today, slot);

    // 下一个未完成项：用来高亮
    int? nextIndex;
    for (var i = 0; i < targets.length; i++) {
      if (!doneSet.contains(targets[i].id)) {
        nextIndex = i;
        break;
      }
    }

    return Card(
      color: colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  slot == ReminderSlot.morning
                      ? Icons.wb_sunny_outlined
                      : Icons.nights_stay_outlined,
                  color: colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  '${slot.label}打卡 · ${settings.timeLabelFor(slot)}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                Text(
                  isAllDone ? '已完成' : '还剩 $remaining 项',
                  style: TextStyle(
                    fontSize: 13,
                    color: isAllDone ? colorScheme.primary : colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...List.generate(targets.length, (i) {
              final t = targets[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TargetCard(
                  target: t,
                  order: i + 1,
                  done: doneSet.contains(t.id),
                  isNext: nextIndex == i,
                  onTap: () => _onCheckin(slot, t),
                ),
              );
            }),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _resetSlot(slot),
                icon: const Icon(Icons.restart_alt, size: 14),
                label: Text('重置${slot.label}'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ColorScheme colorScheme,
      bool isWorkday, List<ReminderSlot> activeSlots) {
    final now = DateTime.now();
    final weekday = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'][now.weekday - 1];
    final totalPending = activeSlots.fold<int>(
      0,
      (sum, s) => sum + widget.store.remainingCount(_today, s),
    );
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
              totalPending == 0 ? '今天的任务都完成了' : '还有 $totalPending 项待打卡',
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
