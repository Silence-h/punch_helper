package com.example.punch_helper

import android.content.Intent
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.example.punch_helper/app_launcher"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openApp" -> {
                        val packageName = call.argument<String>("packageName")
                        if (packageName.isNullOrBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val intent = packageManager.getLaunchIntentForPackage(packageName.trim())
                        if (intent == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        try {
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "listApps" -> {
                        val pm: PackageManager = packageManager
                        val launcherIntent = Intent(Intent.ACTION_MAIN)
                            .addCategory(Intent.CATEGORY_LAUNCHER)
                        val resolved = pm.queryIntentActivities(launcherIntent, 0)
                        val apps = resolved.map { info ->
                            mapOf<String, Any>(
                                "appName" to info.loadLabel(pm).toString(),
                                "packageName" to info.activityInfo.packageName
                            )
                        }.sortedWith(
                            compareBy(String.CASE_INSENSITIVE_ORDER) { it["appName"] as String }
                        )
                        result.success(apps)
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
