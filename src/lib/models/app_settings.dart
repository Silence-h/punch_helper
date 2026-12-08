/// 提醒时段：上班 / 下班。两个时段各自独立记录完成状态。
enum ReminderSlot {
  morning('am', '上班'),
  evening('pm', '下班');

  /// 用于本地存储 key
  final String key;
  /// 用于界面显示
  final String label;

  const ReminderSlot(this.key, this.label);
}

/// 全局设置。所有开关都独立生效，互不影响。
class AppSettings {
  // 上班时间（沿用旧字段名 reminderHour/reminderMinute，兼容旧数据）
  final int reminderHour;
  final int reminderMinute;
  // 下班时间
  final int eveningHour;
  final int eveningMinute;
  // 两个时段各自开关
  final bool morningEnabled;
  final bool eveningEnabled;

  /// 当天还有未完成时，到点是否催办。
  final bool remindOnIncomplete;

  /// 当天全部完成时，到点是否仍发一条"已打完"确认。
  final bool notifyWhenDone;

  /// 完成最后一项时，立刻弹一条确认通知。
  final bool instantConfirm;

  final bool skipWeekends;
  final bool skipHolidays;

  const AppSettings({
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.eveningHour = 19,
    this.eveningMinute = 0,
    this.morningEnabled = true,
    this.eveningEnabled = true,
    this.remindOnIncomplete = true,
    this.notifyWhenDone = false,
    this.instantConfirm = false,
    this.skipWeekends = true,
    this.skipHolidays = true,
  });

  int hourFor(ReminderSlot slot) =>
      slot == ReminderSlot.morning ? reminderHour : eveningHour;

  int minuteFor(ReminderSlot slot) =>
      slot == ReminderSlot.morning ? reminderMinute : eveningMinute;

  bool enabledFor(ReminderSlot slot) =>
      slot == ReminderSlot.morning ? morningEnabled : eveningEnabled;

  String timeLabelFor(ReminderSlot slot) {
    final h = hourFor(slot).toString().padLeft(2, '0');
    final m = minuteFor(slot).toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// 供界面底部一行展示两个时段。
  String get timeLabel =>
      '上班 ${timeLabelFor(ReminderSlot.morning)} / 下班 ${timeLabelFor(ReminderSlot.evening)}';

  AppSettings copyWith({
    int? reminderHour,
    int? reminderMinute,
    int? eveningHour,
    int? eveningMinute,
    bool? morningEnabled,
    bool? eveningEnabled,
    bool? remindOnIncomplete,
    bool? notifyWhenDone,
    bool? instantConfirm,
    bool? skipWeekends,
    bool? skipHolidays,
  }) {
    return AppSettings(
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      eveningHour: eveningHour ?? this.eveningHour,
      eveningMinute: eveningMinute ?? this.eveningMinute,
      morningEnabled: morningEnabled ?? this.morningEnabled,
      eveningEnabled: eveningEnabled ?? this.eveningEnabled,
      remindOnIncomplete: remindOnIncomplete ?? this.remindOnIncomplete,
      notifyWhenDone: notifyWhenDone ?? this.notifyWhenDone,
      instantConfirm: instantConfirm ?? this.instantConfirm,
      skipWeekends: skipWeekends ?? this.skipWeekends,
      skipHolidays: skipHolidays ?? this.skipHolidays,
    );
  }

  Map<String, dynamic> toJson() => {
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
        'eveningHour': eveningHour,
        'eveningMinute': eveningMinute,
        'morningEnabled': morningEnabled,
        'eveningEnabled': eveningEnabled,
        'remindOnIncomplete': remindOnIncomplete,
        'notifyWhenDone': notifyWhenDone,
        'instantConfirm': instantConfirm,
        'skipWeekends': skipWeekends,
        'skipHolidays': skipHolidays,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    // 兼容旧版单时段数据：旧 reminderHour 变成"下班"时间，
    // 新增的"上班"时间默认 09:00，且时段开关默认开。
    final hasV2 = json.containsKey('eveningHour') ||
        json.containsKey('morningEnabled');
    final legacyHour = json['reminderHour'] as int? ?? 19;
    final legacyMinute = json['reminderMinute'] as int? ?? 0;
    return AppSettings(
      reminderHour: hasV2 ? (json['reminderHour'] as int? ?? 9) : 9,
      reminderMinute: hasV2 ? (json['reminderMinute'] as int? ?? 0) : 0,
      eveningHour: hasV2 ? (json['eveningHour'] as int? ?? 19) : legacyHour,
      eveningMinute: hasV2 ? (json['eveningMinute'] as int? ?? 0) : legacyMinute,
      // 旧版单时段数据升级：默认关闭"上班"时段，避免突然多出一条早晨提醒。
      morningEnabled: json['morningEnabled'] as bool? ?? hasV2,
      eveningEnabled: json['eveningEnabled'] as bool? ?? true,
      remindOnIncomplete: json['remindOnIncomplete'] as bool? ?? true,
      notifyWhenDone: json['notifyWhenDone'] as bool? ?? false,
      instantConfirm: json['instantConfirm'] as bool? ?? false,
      skipWeekends: json['skipWeekends'] as bool? ?? true,
      skipHolidays: json['skipHolidays'] as bool? ?? true,
    );
  }
}
