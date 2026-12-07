import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/checkin_target.dart';

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 本机持久化：目标清单、设置、每天的完成状态、人工覆盖的休息/补班日。
class StateStore {
  static const _kTargets = 'targets_v1';
  static const _kSettings = 'settings_v1';
  static const _kDonePrefix = 'done_v1_';
  static const _kOverridePrefix = 'override_v1_';
  static const _kInstantConfirmDate = 'instant_confirm_date_v1';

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

  // ---------- 完成状态 ----------

  /// 某天已完成的目标 id 集合。
  Set<String> doneIds(DateTime date) {
    final raw = _prefs.getStringList('$_kDonePrefix${dateKey(date)}');
    return raw == null ? <String>{} : raw.toSet();
  }

  Future<void> setDoneIds(DateTime date, Set<String> ids) =>
      _prefs.setStringList('$_kDonePrefix${dateKey(date)}', ids.toList());

  Future<void> markDone(DateTime date, String targetId) async {
    final ids = doneIds(date);
    ids.add(targetId);
    await setDoneIds(date, ids);
  }

  Future<void> unmarkAll(DateTime date) =>
      _prefs.remove('$_kDonePrefix${dateKey(date)}');

  /// 当天是否所有启用的目标都完成了。
  bool isAllDone(DateTime date) {
    final enabled = enabledTargets;
    if (enabled.isEmpty) return false;
    final done = doneIds(date);
    return enabled.every((t) => done.contains(t.id));
  }

  /// 还剩几项没完成。
  int remainingCount(DateTime date) {
    final enabled = enabledTargets;
    final done = doneIds(date);
    return enabled.where((t) => !done.contains(t.id)).length;
  }

  // ---------- 即时确认去重 ----------

  String? get instantConfirmDate => _prefs.getString(_kInstantConfirmDate);

  Future<void> setInstantConfirmDate(DateTime date) =>
      _prefs.setString(_kInstantConfirmDate, dateKey(date));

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
      if (k.startsWith(_kDonePrefix) ||
          k.startsWith(_kOverridePrefix) ||
          k == _kTargets ||
          k == _kSettings ||
          k == _kInstantConfirmDate) {
        await _prefs.remove(k);
      }
    }
  }
}
