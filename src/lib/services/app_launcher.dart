import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/checkin_target.dart';

/// 本机已安装应用（由 Android 原生 MethodChannel 返回）。
class InstalledApp {
  final String appName;
  final String packageName;

  const InstalledApp({
    required this.appName,
    required this.packageName,
  });

  factory InstalledApp.fromMap(Map<dynamic, dynamic> map) => InstalledApp(
        appName: map['appName']?.toString() ?? '',
        packageName: map['packageName']?.toString() ?? '',
      );
}

/// 打开一个打卡目标。返回是否成功发起跳转。
/// 注意：跳转失败不应阻止"标记完成"——用户可能已在别的设备上打过卡。
class AppLauncher {
  static const MethodChannel _channel =
      MethodChannel('com.example.punch_helper/app_launcher');

  static Future<bool> launch(CheckinTarget target) async {
    if (target.type == TargetType.url) {
      final uri = Uri.tryParse(target.value);
      if (uri == null || !uri.hasScheme) return false;
      try {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        return false;
      }
    }

    final packageName = target.value.trim();
    if (packageName.isEmpty) return false;
    try {
      final opened = await _channel.invokeMethod<bool>(
        'openApp',
        <String, dynamic>{'packageName': packageName},
      );
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<List<InstalledApp>> installedApps() async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>('listApps');
      if (raw == null) return <InstalledApp>[];
      return raw
          .map((e) => InstalledApp.fromMap(Map<dynamic, dynamic>.from(e as Map)))
          .where((app) => app.packageName.isNotEmpty)
          .toList();
    } catch (_) {
      return <InstalledApp>[];
    }
  }
}
