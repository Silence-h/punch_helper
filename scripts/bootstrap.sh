#!/usr/bin/env bash
# 本地有 Flutter 时：先生成标准 Android 脚手架，再把 src/ 下的源码覆盖进去。
set -e
cd "$(dirname "$0")/.."

if ! command -v flutter >/dev/null 2>&1; then
  echo "未找到 flutter 命令，请先安装 Flutter SDK 并加入 PATH。"
  exit 1
fi

echo "==> 生成 Android 脚手架"
flutter create --platforms=android --org com.example --project-name punch_helper .

echo "==> 覆盖为打卡助手源码"
cp -r src/lib/. lib/
cp -r src/assets/. assets/
cp src/pubspec.yaml pubspec.yaml
cp src/analysis_options.yaml analysis_options.yaml
cp src/android/AndroidManifest.xml android/app/src/main/AndroidManifest.xml

echo "==> 拉取依赖"
flutter pub get

echo "==> 完成。可用 'flutter run' 调试，或 'flutter build apk --release' 出包。"
