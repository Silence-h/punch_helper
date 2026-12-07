# 打卡助手（punch_helper）

一个纯本地的 Android 小工具：**下班前按清单逐项点「去打卡」跳到对应 App，全部完成当天就不再催；没完成才会提醒。**

- 不联网、不读企业微信数据、没有账号、没有服务器
- 数据全在手机本机（SharedPreferences）
- 提醒时间可自定义，只提醒一次，不连环催
- 跳过周末/法定节假日（含调休补班日）
- 打卡目标可增删改、改名、排序、切换 App/网页
- 三种通知开关互相独立：未完成提醒 / 已完成也通知 / 完成时立刻弹确认

---

## 一、怎么拿到 APK（本机没装 Flutter 也能出包）

### 方式 A：GitHub Actions 云编译（推荐，零环境）

1. 在 GitHub 新建一个空仓库（比如 `punch_helper`）。
2. 把本目录 `punch_helper/` 下的**全部内容**（含隐藏的 `.github/`）上传/推到仓库 `main` 分支。
3. 打开仓库 → **Actions** 页 → 左侧选 **Build Android APK** → 点 **Run workflow**。
   - 每次 push 到 main 也会自动编译一次。
4. 跑完后点进那次运行，拉到最下面 **Artifacts** → 下载 `punch_helper_apk`（是个 zip）。
5. 解压得到 `app-release.apk`，传到手机安装（见下面第三节）。

### 方式 B：本机装 Flutter 后自己编译

需要先装 [Flutter SDK](https://docs.flutter.dev/get-started/install/windows)（stable）并加入 PATH，然后：

```powershell
# Windows PowerShell
.\scripts\bootstrap.ps1
flutter build apk --release
```

```bash
# macOS / Linux
bash scripts/bootstrap.sh
flutter build apk --release
```

产物在 `build\app\outputs\flutter-apk\app-release.apk`。

> `bootstrap` 脚本做的事：用 `flutter create` 生成标准 Android 脚手架（含 Gradle 二进制 wrapper），再把 `src/` 里的源码覆盖进去。所以**不要手动改根目录的 lib/ 和 pubspec.yaml**，改 `src/` 下的源文件再重跑 bootstrap。

---

## 二、项目结构

```
punch_helper/
├── src/                        # 我们写的源码（改这里）
│   ├── lib/
│   │   ├── main.dart
│   │   ├── app.dart
│   │   ├── models/            # CheckinTarget / AppSettings
│   │   ├── services/          # 存储 / 节假日 / 通知 / 跳转
│   │   ├── screens/           # 首页 / 设置 / 目标编辑
│   │   └── widgets/           # 打卡卡片
│   ├── assets/holidays_cn.json  # 2026 国务院节假日 + 调休补班表
│   ├── android/AndroidManifest.xml  # 权限声明
│   └── pubspec.yaml
├── scripts/                    # 一键补齐脚手架
├── .github/workflows/build-apk.yml   # 云编译
└── README.md
```

---

## 三、手机上安装（侧载）

1. 把 `app-release.apk` 通过微信/QQ/数据线传到手机。
2. 点开安装。系统会提示「**允许安装未知来源应用**」——给文件管理器/浏览器授权即可。
3. 国产 ROM 可能提示「风险应用」「仍要安装」，选继续。
4. 首次打开会申请**通知权限**和**精确闹钟权限**，都点允许。

### ⚠️ 通知不响？必须做这几件事（国产 ROM 尤其重要）

这是这类 App 最常见的坑。装完请逐条确认：

| 事项 | 怎么设 |
|---|---|
| **通知权限** | 系统设置 → 应用管理 → 打卡助手 → 通知 → 允许 |
| **自启动** | 设置 → 应用管理 → 打卡助手 → 自启动 / 允许后台运行 → 开 |
| **电池优化白名单** | 设置 → 电池 → 电池优化 → 选「不允许优化」打卡助手（或"不受限制"） |
| **精确闹钟** | Android 12+ 首次启动会弹系统设置页，打开「允许设置精确闹钟」 |
| **锁定后台** | 小米/红米：多任务界面下拉应用卡片点锁；华为：启动管理设为"手动管理"全开 |

不做白名单的话，系统杀掉后台后定时通知可能不触发——**这不是代码问题，是 ROM 策略**。

---

## 四、怎么用

1. 首页默认有两项：`企业微信打卡`（预置包名 `com.tencent.wework`）和 `第二个打卡软件`（默认关闭、未配置）。
2. 进设置 → 打卡清单 → 点第二个的编辑图标 → 选「打开 App」→ 点右侧图标从已安装应用里选，或手填包名 → 启用。
3. 回车：点第一项「去打卡」→ 自动跳企微 → 打完卡切回来 → 首页第二项自动高亮 → 点它 → 跳第二个 App → 打完切回来 → 显示「今日全部完成」。
4. 中午误点/点错了：首页底部「重置今日状态」重来。
5.  Holiday：设置里有「跳过周末」「跳过法定节假日」开关，以及「今天休息/补班」临时覆盖按钮。

### 三种通知开关

| 开关 | 作用 |
|---|---|
| **未完成提醒**（默认开） | 设定时间（默认 19:00）若还有项没打，弹「还剩 N 项：xxx」 |
| **已完成也通知**（默认关） | 设定时间若已全部完成，弹「今日打卡已完成 ✓」 |
| **完成时立刻弹确认**（默认关） | 点完最后一项立刻弹确认，当天只弹一次；开了它，19:00 的确认不再重复发 |

设置里改开关/时间会**自动重排未来 60 天的通知**，无需重装。

---

## 五、节假日表怎么更新

编辑 `src/assets/holidays_cn.json`：

```json
{
  "holidays": ["2027-01-01", "..."],   // 放假日：不提醒
  "workdays": ["2027-02-xx", "..."]    // 调休补班日：即使是周末也提醒
}
```

改完重新编译即可。当前内置的是 **2026 年国务院公告**（来源写在 `source` 字段）。手动覆盖（设置页「今天休息/补班」）优先级最高，不受表影响。

---

## 六、常见问题

**Q：不需要 Root / 无障碍权限吗？**
不需要。只用普通通知 + 应用跳转权限。

**Q：能读到我是不是真的打卡了吗？**
不能，也不需要。这个工具靠"你点过按钮"作为完成依据，是行为提醒器，不是考勤系统。

**Q：会不会偷偷联网上传数据？**
不会。代码里没有任何网络请求，`INTERNET` 权限都没申请。

**Q：换手机 / 重装数据还在吗？**
不在。数据存在本机，建议只当提醒工具用，打卡记录以企微为准。

**Q：GitHub Actions 编译失败？**
看 Actions 日志。常见原因：`flutter analyze` 有警告（已设为 non-blocking，不影响出包）、或仓库没推全 `.github/` 目录。

---

## 七、技术栈

Flutter 3.x / Dart 3.x · `flutter_local_notifications` · `timezone` · `shared_preferences` · `device_apps` · `url_launcher`

最低 Android 版本由 Flutter 脚手架决定（建议 6.0 / API 23+）。
