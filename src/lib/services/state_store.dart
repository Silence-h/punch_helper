import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/checkin_target.dart';

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 本机持久化：目标清单、设置、每天×时段的完成状态、人工覆盖的休息/补班日。
class StateStore {
  static const _kTargets = 'targets_v1';
  static const _kSettings = 'settings_v1';
  static const _kDonePrefixV2 = 'done_v2_';
  static const _kDonePrefixV1 = 'done_v1_';
  static const _kOverridePrefix = 'override_v1_';
  static const _kInstantConfirmV2 = 'instant_confirm_v2_';
  static const _kInstantConfirmV1 = 'instant_confirm_date_v1';

  final SharedPreferences _prefs;

  StateStore(this._prefs);

  static Future<StateStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    final store = StateStore(prefs);
    // 首次安装：预置企业微信 + 一个待配置目标
    if (prefs.getString(_kTargets) == null) {
      await store.saveTargets([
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
          value: '', // 用户需在设置里选应用或填 URL
          enabled: false,
        ),
      ]);
    }
    return store;
  }

  // ---------- 目标清单 ----------

  List<CheckinTarget> get targets {
    final raw = _prefs.getString(_kTargets);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => CheckinTarget.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveTargets(List<CheckinTarget> value) =>
      _prefs.setString(_kTargets, jsonEncode(value.map((t) => t.toJson()).toList()));

  List<CheckinTarget> get enabledTargets =>
      targets.where((t) => t.enabled).toList();

  // ---------- 设置 ----------

  AppSettings get settings {
    final raw = _prefs.getString(_kSettings);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings value) =>
      _prefs.setString(_kSettings, jsonEncode(value.toJson()));

  // ---------- 完成状态（按 日期 + 时段） ----------

  String _doneKey(DateTime date, ReminderSlot slot) =>
      '$_kDonePrefixV2${dateKey(date)}_${slot.key}';

  /// 某天某时段已完成的目标 id 集合。
  /// 旧版单时段数据（done_v1_DATE）在升级后视为"下班"时段，避免丢失。
  Set<String> doneIds(DateTime date, ReminderSlot slot) {
    final v2 = _prefs.getStringList(_doneKey(date, slot));
    if (v2 != null) return v2.toSet();
    if (slot == ReminderSlot.evening) {
      final legacy = _prefs.getStringList('$_kDonePrefixV1${dateKey(date)}');
      if (legacy != null) return legacy.toSet();
    }
    return <String>{};
  }

  Future<void> setDoneIds(DateTime date, ReminderSlot slot, Set<String> ids) =>
      _prefs.setStringList(_doneKey(date, slot), ids.toList());

  Future<void> markDone(DateTime date, ReminderSlot slot, String targetId) async {
    final ids = doneIds(date, slot);
    ids.add(targetId);
    await setDoneIds(date, slot, ids);
  }

  /// 重置某一天；slot 为空表示两个时段都重置。
  Future<void> unmarkAll(DateTime date, {ReminderSlot? slot}) async {
    if (slot == null) {
      for (final s in ReminderSlot.values) {
        await _prefs.remove(_doneKey(date, s));
      }
    } else {
      await _prefs.remove(_doneKey(date, slot));
    }
    // 顺带清掉旧版 key，避免升级后"重置不干净"
    await _prefs.remove('$_kDonePrefixV1${dateKey(date)}');
  }

  /// 某天某时段是否所有启用的目标都完成了。
  bool isAllDone(DateTime date, ReminderSlot slot) {
    final enabled = enabledTargets;
    if (enabled.isEmpty) return false;
    final done = doneIds(date, slot);
    return enabled.every((t) => done.contains(t.id));
  }

  /// 某天某时段还剩几项没完成。
  int remainingCount(DateTime date, ReminderSlot slot) {
    final enabled = enabledTargets;
    final done = doneIds(date, slot);
    return enabled.where((t) => !done.contains(t.id)).length;
  }

  // ---------- 即时确认去重（按 日期 + 时段） ----------

  bool instantConfirmSent(DateTime date, ReminderSlot slot) {
    if (_prefs.getBool('$_kInstantConfirmV2${dateKey(date)}_${slot.key}') == true) {
      return true;
    }
    // 旧版单时段记录视为下班时段
    if (slot == ReminderSlot.evening &&
        _prefs.getString(_kInstantConfirmV1) == dateKey(date)) {
      return true;
    }
    return false;
  }

  Future<void> markInstantConfirmSent(DateTime date, ReminderSlot slot) =>
      _prefs.setBool('$_kInstantConfirmV2${dateKey(date)}_${slot.key}', true);

  // ---------- 人工覆盖：今天休息 / 今天补班 ----------

  /// 返回值：'work'（补班，要打卡）/ 'rest'（休息，跳过）/ null（按自动规则）。
  String? dateOverride(DateTime date) =>
      _prefs.getString('$_kOverridePrefix${dateKey(date)}');

  Future<void> setDateOverride(DateTime date, String value) =>
      _prefs.setString('$_kOverridePrefix${dateKey(date)}', value);

  Future<void> clearDateOverride(DateTime date) =>
      _prefs.remove('$_kOverridePrefix${dateKey(date)}');

  Future<void> resetAll() async {
    final keys = _prefs.getKeys();
    for (final k in keys) {
      if (k.startsWith(_kDonePrefixV2) ||
          k.startsWith(_kDonePrefixV1) ||
          k.startsWith(_kOverridePrefix) ||
          k.startsWith(_kInstantConfirmV2) ||
          k == _kTargets ||
          k == _kSettings ||
          k == _kInstantConfirmV1) {
        await _prefs.remove(k);
      }
    }
  }
}
