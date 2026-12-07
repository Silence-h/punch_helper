import 'package:device_apps/device_apps.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/checkin_target.dart';

/// 打开一个打卡目标。返回是否成功发起跳转。
/// 注意：跳转失败不应阻止"标记完成"——用户可能已在别的设备上打过卡。
class AppLauncher {
  static Future<bool> launch(CheckinTarget target) async {
    if (target.type == TargetType.url) {
      final uri = Uri.tryParse(target.value);
      if (uri == null) return false;
      try {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        return false;
      }
    }

    if (target.value.trim().isEmpty) return false;
    try {
      final opened = await DeviceApps.openApp(target.value.trim());
      return opened;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Application>> installedApps() async {
    try {
      final apps = await DeviceApps.getInstalledApplications(
        onlyAppsWithLaunchIntent: true,
        includeSystemApps: false,
        includeAppIcons: false,
      );
      apps.sort((a, b) => a.appName.compareTo(b.appName));
      return apps;
    } catch (_) {
      return <Application>[];
    }
  }
}
