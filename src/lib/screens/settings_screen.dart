import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../models/checkin_target.dart';
import '../services/holiday_calendar.dart';
import '../services/reminder_service.dart';
import '../services/state_store.dart';
import 'target_editor_screen.dart';

class SettingsScreen extends StatefulWidget {
  final StateStore store;
  final HolidayCalendar calendar;
  final ReminderService reminders;

  const SettingsScreen({
    super.key,
    required this.store,
    required this.calendar,
    required this.reminders,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _reload() async {
    setState(() {});
    await widget.reminders.refreshAfterStateChange();
  }

  Future<void> _editTarget(CheckinTarget? existing, int index) async {
    final result = await Navigator.push<CheckinTarget>(
      context,
      MaterialPageRoute(
        builder: (_) => TargetEditorScreen(existing: existing),
      ),
    );
    if (result == null) return;

    final list = widget.store.targets;
    if (existing == null) {
      list.add(result);
    } else {
      list[index] = result;
    }
    await widget.store.saveTargets(list);
    await _reload();
  }

  Future<void> _deleteTarget(int index) async {
    final list = widget.store.targets;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除「${list[index].label}」？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    list.removeAt(index);
    await widget.store.saveTargets(list);
    await _reload();
  }

  Future<void> _moveTarget(int index, int delta) async {
    final list = widget.store.targets;
    final newIndex = index + delta;
    if (newIndex < 0 || newIndex >= list.length) return;
    final item = list.removeAt(index);
    list.insert(newIndex, item);
    await widget.store.saveTargets(list);
    await _reload();
  }

  Future<void> _pickTime(ReminderSlot slot) async {
    final s = widget.store.settings;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: s.hourFor(slot),
        minute: s.minuteFor(slot),
      ),
    );
    if (picked == null) return;
    final next = slot == ReminderSlot.morning
        ? s.copyWith(reminderHour: picked.hour, reminderMinute: picked.minute)
        : s.copyWith(eveningHour: picked.hour, eveningMinute: picked.minute);
    await widget.store.saveSettings(next);
    await _reload();
  }

  Future<void> _setSetting(AppSettingsUpdate update) async {
    final s = widget.store.settings;
    final next = update(s);
    await widget.store.saveSettings(next);
    await _reload();
  }

  Future<void> _setOverride(String value) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = widget.store.dateOverride(today);
    if (current == value) {
      await widget.store.clearDateOverride(today);
    } else {
      await widget.store.setDateOverride(today, value);
    }
    await _reload();
  }

  Future<void> _confirmResetAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('恢复出厂设置？'),
        content: const Text('会清空所有打卡目标、设置、完成记录，不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认清空'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.store.resetAll();
    // 重新写入预置目标
    await widget.store.saveTargets([
      const CheckinTarget(
        id: 'wework',
        label: '企业微信打卡',
        type: TargetType.app,
        value: 'com.tencent.wework',
      ),
      const CheckinTarget(
        id: 'second',
        label: '第二个打卡软件',
        type: TargetType.app,
        value: '',
        enabled: false,
      ),
    ]);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store.settings;
    final targets = widget.store.targets;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final override = widget.store.dateOverride(today);

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          _sectionTitle('通知时段'),
          SwitchListTile(
            secondary: const Icon(Icons.wb_sunny_outlined),
            title: const Text('上班提醒'),
            subtitle: Text('每天 ${s.timeLabelFor(ReminderSlot.morning)}'),
            value: s.morningEnabled,
            onChanged: (v) => _setSetting((x) => x.copyWith(morningEnabled: v)),
          ),
          ListTile(
            leading: const SizedBox(width: 24),
            title: const Text('上班提醒时间'),
            subtitle: Text(s.timeLabelFor(ReminderSlot.morning)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickTime(ReminderSlot.morning),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.nights_stay_outlined),
            title: const Text('下班提醒'),
            subtitle: Text('每天 ${s.timeLabelFor(ReminderSlot.evening)}'),
            value: s.eveningEnabled,
            onChanged: (v) => _setSetting((x) => x.copyWith(eveningEnabled: v)),
          ),
          ListTile(
            leading: const SizedBox(width: 24),
            title: const Text('下班提醒时间'),
            subtitle: Text(s.timeLabelFor(ReminderSlot.evening)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickTime(ReminderSlot.evening),
          ),

          _sectionTitle('通知内容'),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('未完成提醒'),
            subtitle: const Text('到点还有没打卡的，弹「还剩 N 项」'),
            value: s.remindOnIncomplete,
            onChanged: (v) => _setSetting((x) => x.copyWith(remindOnIncomplete: v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.task_alt),
            title: const Text('已完成也通知'),
            subtitle: const Text('到点已全部完成，弹一条「已打完」确认'),
            value: s.notifyWhenDone,
            onChanged: (v) => _setSetting((x) => x.copyWith(notifyWhenDone: v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.bolt_outlined),
            title: const Text('完成时立刻弹确认'),
            subtitle: const Text('点完某时段最后一项马上弹；每个时段当天各一次'),
            value: s.instantConfirm,
            onChanged: (v) => _setSetting((x) => x.copyWith(instantConfirm: v)),
          ),

          _sectionTitle('打卡清单（顺序即流程）'),
          ...List.generate(targets.length, (i) {
            final t = targets[i];
            return ListTile(
              leading: CircleAvatar(
                radius: 16,
                child: Text('${i + 1}'),
              ),
              title: Text(t.label,
                  style: TextStyle(
                      color: t.enabled ? null : Colors.grey,
                      decoration: t.enabled ? null : TextDecoration.lineThrough)),
              subtitle: Text(
                t.isApp
                    ? 'App · ${t.value.isEmpty ? "未设置" : t.value}'
                    : '网页 · ${t.value.isEmpty ? "未设置" : t.value}',
                style: const TextStyle(fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: '上移',
                    onPressed: i == 0 ? null : () => _moveTarget(i, -1),
                    icon: const Icon(Icons.arrow_upward, size: 18),
                  ),
                  IconButton(
                    tooltip: '下移',
                    onPressed: i == targets.length - 1 ? null : () => _moveTarget(i, 1),
                    icon: const Icon(Icons.arrow_downward, size: 18),
                  ),
                  IconButton(
                    tooltip: '编辑',
                    onPressed: () => _editTarget(t, i),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                  ),
                  IconButton(
                    tooltip: '删除',
                    onPressed: () => _deleteTarget(i),
                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                  ),
                ],
              ),
            );
          }),
          ListTile(
            leading: const Icon(Icons.add_circle_outline),
            title: const Text('添加打卡目标'),
            onTap: () => _editTarget(null, targets.length),
          ),

          _sectionTitle('工作日规则'),
          SwitchListTile(
            secondary: const Icon(Icons.weekend_outlined),
            title: const Text('跳过周末'),
            value: s.skipWeekends,
            onChanged: (v) => _setSetting((x) => x.copyWith(skipWeekends: v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.event_available_outlined),
            title: const Text('跳过法定节假日'),
            subtitle: Text('含调休补班日（周末补班照常提醒）· 当前表：${widget.calendar.source}'),
            value: s.skipHolidays,
            onChanged: (v) => _setSetting((x) => x.copyWith(skipHolidays: v)),
          ),
          ListTile(
            leading: const Icon(Icons.today_outlined),
            title: const Text('今天'),
            subtitle: Text(
              override == 'work'
                  ? '已覆盖为：补班（要打卡）'
                  : override == 'rest'
                      ? '已覆盖为：休息（不提醒）'
                      : '按自动规则判断',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton(
                  onPressed: () => _setOverride('rest'),
                  child: const Text('休息'),
                ),
                const SizedBox(width: 6),
                OutlinedButton(
                  onPressed: () => _setOverride('work'),
                  child: const Text('补班'),
                ),
              ],
            ),
          ),

          _sectionTitle('其他'),
          ListTile(
            leading: const Icon(Icons.battery_saver_outlined),
            title: const Text('通知不响？看这里'),
            subtitle: const Text(
              '国产 ROM 需把本 App 加入自启动/电池优化白名单；'
              'Android 12+ 需允许"精确闹钟"。详见 README。',
            ),
            isThreeLine: true,
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever, color: Colors.red),
            title: const Text('恢复出厂设置',
                style: TextStyle(color: Colors.red)),
            onTap: _confirmResetAll,
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: Colors.grey,
          ),
        ),
      );
}

typedef AppSettingsUpdate = AppSettings Function(AppSettings settings);
