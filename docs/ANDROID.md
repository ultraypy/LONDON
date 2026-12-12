# LONDON · Android 运行验证

## Phase 0 隔离环境

2026-12-12 在 Windows 上复制 `build/dist/LONDON-debug.apk` 到 `build/exporttest/runtime/`。本轮样本 SHA-256 为 `94B4082CC9FD6C8945B1510E5C6B1721AF170A19E91904EEFF5C33877BCA438D`。后续构建的验证结果应按新文件哈希单独记录。

使用 Android Emulator 36.1.9、API 36 Google Play x86_64 系统镜像 revision 6、WHPX、2048 MiB 内存、720×1280 屏幕与 240 dpi。通过 `emulator -accel-check` 确认硬件加速。临时 AVD 为 LondonTrial，位于 `build/exporttest/runtime/user/.android/avd/`。模拟器以无窗口、无音频、无快照模式冷启动。ADB 使用单独的 5047 端口，所有设备操作仅指定 `emulator-5622`。

## 运行结果

以 APK 安装结果、ADB 的 `input tap` 触控注入、`exec-out screencap -p` 截图、`run-as` 检查调试包私有文件以及当前进程的 logcat 为依据。坐标均为 1280×720 横屏上的像素。

| 用例 | 观测结果 |
| --- | --- |
| 安装与显示 | 安装成功。中文 HUD 和河岸建筑可见，初始 12 个街区、50 块宅地、39 栋建筑。点按教堂后显示第 6 街区、宅地 24、面积 9199、临街 179.5 |
| 路网围合 | 选择空白地图与道路工具。依次点按 (270,180)、(870,130)、(1030,420)、(290,437) 和起点，生成 1 个不规则街区与 29 块宅地 |
| 宅地合并 | 在合并工具中点按 (338,398) 和 (430,398)，共边消失，剩余 28 块 |
| 分割、放置 | 分割工具中点按 (397,398) 与 (397,330)。选择建造后点按 (350,398)，显示 29 块宅地和 1 栋民居 |
| 持久化 | 点按保存并核实出现成功提示，确认文件 `files/city.json` 为 8149 字节。强制重启应用后先显示河岸样例，点按读取恢复刚才的 1 个街区、29 块宅地、1 栋民居。截图复核分割线和民居位置一致 |

首次以 2 核、SwiftShader OpenGL ES 3.0 运行，场景可见，交互延迟明显。logcat 报告 SceneShaderGLES3 链接失败，片元着色器所用 uniform 超出上限。改用 4 核和主机 GPU 模式（NVIDIA GeForce RTX 4060 Ti，模拟器 OpenGL ES 3.1）后复测，未再出现该链接错误或脚本错误。首次主机 GPU 启动时 `am start -W` 等待超时，随后成功显示完整城市。再次强制冷启动返回 ok，Activity 的 TotalTime 为 5521 ms，日志有一次缓存着色器读取失败并重新编译的警告。应用启动与地图完成绘制应分别观察。

快速连续操作中有一次保存点击未产生可见确认或文件，单独再次点击后成功。原因 OPEN。需在真机复查触控响应、双指缩放、低端性能、内存及热降频。本轮只测模拟器 x86_64，ARM64 真机与其他平台另行验收。

## Phase 6 首次整合包

APK 共 65,491,304 字节，SHA-256 为 `75C599C766E5BB7BCD1BA46D0ED5257F5A8945C76A97F2E5C7192A786015FCAB`。在上述 API 36 主机 GPU 模式模拟器中以 `adb install -r` 覆盖安装。强制冷启动返回 ok，Activity 的 TotalTime 为 3847 ms。应用进程日志中有着色器缓存读取失败后重新编译和 SurfaceSyncGroup 等待超时信息，随后完成绘制。测试期间未见脚本错误或应用崩溃。

| 验证项 | 结果 |
| --- | --- |
| 新界面 | 1280×720 横屏显示中文、行人、河岸地图、城市状态、时间控件、八个侧栏入口与底部建设工具。首次画面短暂出现拆除提示，点按地图后消失 |
| 旧档兼容 | 保留原有 8149 字节的 Phase 0 存档。读取后土地面板确认 4 段道路、1 个街区、29 块宅地、1 栋民居。推进至次日，人口从 9 变为 8，市库从 600 降为 599.8，状态转为缺粮 |
| 战役选择 | 进入“1381 · 六月风潮”，初始市库 230、人口 215。6 月 11 日选择市库代缴 80，6 月 13 日选择担保粮运 120，6 月 15 日市库为 32.3、人口 224 |
| 改革门槛 | 点按“承认席位”出现组织度 32% 和过半代表支持的要求。改选“维持原制”后可继续逐日结算 |
| 结局 | 运行满十二天，第 13 日显示“市民安度危机”。累计缺粮 0 日，市库 36.8，人口 240。纪事面板列出三次选择及外地粮商恢复往来 |

本轮通过 `adb exec-out screencap -p` 截图，文件位于本机构建目录 `build/exporttest/runtime/`。以下哈希仅对应本轮二进制及操作路径。

| 文件 | SHA-256 |
| --- | --- |
| final-city.png | `5BE94A777A7216A6409ED3A5D3DF816A0E9F7D9CABB366EC5B178F058E83A308` |
| final-legacy-day.png | `9CDA56E8FB490389246992A4C92BCAE264E34284C72C54BDD27B2160ED06EC16` |
| final-campaign.png | `0347CCEFDF50F8985E099B781ABB28C55FAE6536FA1E61D9FE36AD5D3F6B946B` |
| final-assert.png | `5E3E72192BE81A40EB0A6EB2BE96D924CC8494B7F61F50CC1A72BA19954E55B9` |
| final-campaign-end.png | `EBFF35514AD893912A3D0A897620F20900C85D650DF50E9CAFDEFB286B5939F4` |

## 复测

下列 PowerShell 7 命令仅适用于本项目的隔离模拟器已启动、私有 ADB 服务仍在线时。先核对 AVD 名为 LondonTrial 和开机标志为 1，再安装指定 APK。其他开发机需使用自己的隔离测试设备及其序列号。APK 的准备工作见[导出文档](EXPORT.md)。

```powershell
$testAdb = (Resolve-Path ./build/exporttest/build/android-sdk/platform-tools/adb.exe).Path
$deviceArgs = @('-P', '5047', '-s', 'emulator-5622')
& $testAdb @deviceArgs emu avd name
& $testAdb @deviceArgs shell getprop sys.boot_completed
```

```powershell
& $testAdb @deviceArgs install -r ./build/exporttest/runtime/LONDON-debug.apk
& $testAdb @deviceArgs shell am start -S -W -n org.londoncity.prototype/com.godot.game.GodotAppLauncher
& $testAdb @deviceArgs shell pidof org.londoncity.prototype
```

完成所有版本的测试后关闭指定的模拟器及专用 ADB 服务。

```powershell
& $testAdb @deviceArgs emu kill
& $testAdb -P 5047 kill-server
```

## 最终优化包复核

SHA-256 为 5A75136D6BD3C2B6242682DEC51EF7FA5B818BD6E29FC91FE9FE3B29DB80E0C2。安装后主机 GPU 模式冷启动 Activity 返回 2125 ms。触控两次倍速按钮和播放按钮，画面达到第 7 日 21 时，人口 228，市库 603.5。暂停点读取并打开土地面板后，早期测试档记录的 4 条路、1 街区、29 块地、1 栋房屋均在。日志仅见缓存着色器重编译警告，运行中未见脚本报错。已关闭专用模拟器和 ADB 服务。
