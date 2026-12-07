/// 一个打卡目标：可以是指定的 App（包名）或网页（URL）。
enum TargetType { app, url }

class CheckinTarget {
  final String id;
  final String label;
  final TargetType type;
  final String value; // 包名或 URL
  final bool enabled;

  const CheckinTarget({
    required this.id,
    required this.label,
    required this.type,
    required this.value,
    this.enabled = true,
  });

  bool get isApp => type == TargetType.app;

  CheckinTarget copyWith({
    String? id,
    String? label,
    TargetType? type,
    String? value,
    bool? enabled,
  }) {
    return CheckinTarget(
      id: id ?? this.id,
      label: label ?? this.label,
      type: type ?? this.type,
      value: value ?? this.value,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'type': type.name,
        'value': value,
        'enabled': enabled,
      };

  factory CheckinTarget.fromJson(Map<String, dynamic> json) {
    return CheckinTarget(
      id: json['id'] as String,
      label: json['label'] as String,
      type: TargetType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => TargetType.app,
      ),
      value: json['value'] as String,
      enabled: json['enabled'] as bool? ?? true,
    );
  }
}
