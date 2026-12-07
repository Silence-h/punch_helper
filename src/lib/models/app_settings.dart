/// 全局设置。所有开关都独立生效，互不影响。
class AppSettings {
  final int reminderHour;
  final int reminderMinute;

  /// 当天还有未完成时，19:00（设定时间）是否催办。
  final bool remindOnIncomplete;

  /// 当天全部完成时，设定时间是否仍发一条"已打完"确认。
  final bool notifyWhenDone;

  /// 完成最后一项时，立刻弹一条确认通知。
  final bool instantConfirm;

  final bool skipWeekends;
  final bool skipHolidays;

  const AppSettings({
    this.reminderHour = 19,
    this.reminderMinute = 0,
    this.remindOnIncomplete = true,
    this.notifyWhenDone = false,
    this.instantConfirm = false,
    this.skipWeekends = true,
    this.skipHolidays = true,
  });

  String get timeLabel {
    final h = reminderHour.toString().padLeft(2, '0');
    final m = reminderMinute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  AppSettings copyWith({
    int? reminderHour,
    int? reminderMinute,
    bool? remindOnIncomplete,
    bool? notifyWhenDone,
    bool? instantConfirm,
    bool? skipWeekends,
    bool? skipHolidays,
  }) {
    return AppSettings(
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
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
        'remindOnIncomplete': remindOnIncomplete,
        'notifyWhenDone': notifyWhenDone,
        'instantConfirm': instantConfirm,
        'skipWeekends': skipWeekends,
        'skipHolidays': skipHolidays,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      reminderHour: json['reminderHour'] as int? ?? 19,
      reminderMinute: json['reminderMinute'] as int? ?? 0,
      remindOnIncomplete: json['remindOnIncomplete'] as bool? ?? true,
      notifyWhenDone: json['notifyWhenDone'] as bool? ?? false,
      instantConfirm: json['instantConfirm'] as bool? ?? false,
      skipWeekends: json['skipWeekends'] as bool? ?? true,
      skipHolidays: json['skipHolidays'] as bool? ?? true,
    );
  }
}
