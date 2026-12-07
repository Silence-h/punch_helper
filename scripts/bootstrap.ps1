# 本地有 Flutter 时（Windows PowerShell）：生成标准 Android 脚手架并覆盖源码
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Host "未找到 flutter 命令，请先安装 Flutter SDK 并加入 PATH。"
  exit 1
}

Write-Host "==> 生成 Android 脚手架"
flutter create --platforms=android --org com.example --project-name punch_helper .

Write-Host "==> 覆盖为打卡助手源码"
Copy-Item -Path "src\lib\*" -Destination "lib\" -Recurse -Force
Copy-Item -Path "src\assets\*" -Destination "assets\" -Recurse -Force
Copy-Item -Path "src\pubspec.yaml" -Destination "pubspec.yaml" -Force
Copy-Item -Path "src\analysis_options.yaml" -Destination "analysis_options.yaml" -Force
Copy-Item -Path "src\android\AndroidManifest.xml" -Destination "android\app\src\main\AndroidManifest.xml" -Force

Write-Host "==> 拉取依赖"
flutter pub get

Write-Host "==> 完成。用 'flutter run' 调试，或 'flutter build apk --release' 出包。"
