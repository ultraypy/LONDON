# LONDON · 本地导出

在 Windows 使用 PowerShell 7，从包含 `project.godot` 的 LONDON 目录运行。各预设以项目里的 `build/templates/` 为模板源。工具、平台 SDK、构建产物和编辑器缓存均在版本控制之外。

## 准备

1. 从 [Godot 4.8 stable 官方归档](https://godotengine.org/download/archive/4.8-stable/) 获取标准版 Windows x86_64 编辑器与相同版本的导出模板。在 `build/godot/` 放入 `Godot_v4.8-stable_win64.exe` 和 `Godot_v4.8-stable_win64_console.exe`。从模板包取出目标平台对应文件，直接放入 `build/templates/`。
2. Android 使用预编译 APK 模板。项目的 `[rendering]` 需启用 `textures/vram_compression/import_etc2_astc=true`。本次验证使用 Android Studio 自带 JBR 21、Android SDK 的 platform-tools、platforms/android-36、build-tools/36.1.0、cmdline-tools/latest 和标准 Android 调试密钥。其他开发机的完整安装要求见 [Godot Android 导出文档](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)。
3. 脚本默认路径为 `%ProgramFiles%/Android/Android Studio/jbr`、`%LOCALAPPDATA%/Android/Sdk` 和 `%USERPROFILE%/.android/debug.keystore`，可分别传入 `-JavaSdk`、`-AndroidSdk`、`-DebugKeystore`。调试密钥使用 Android 默认别名和口令。路径写入 `build/export-editor/editor_data/`，编辑器副本使用 `_sc_` 隔离配置。[Godot 自包含模式](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html#self-contained-mode)

| 目标 | 模板文件 | build/dist 下的输出 |
| --- | --- | --- |
| Windows x86_64 | windows_release_x86_64.exe | LONDON.exe，内嵌 PCK，未签名 |
| Linux x86_64 | linux_release.x86_64 | LONDON.x86_64，内嵌 PCK，拷贝后可用 chmod +x 赋予执行权限 |
| Android arm64-v8a、x86_64 | android_debug.apk | LONDON-debug.apk，调试签名，原型包名 org.londoncity.prototype，临时桌面图标复用 hall.png |

## 命令

本机原 SDK 的 Build Tools 最高为 36.0.0。为验证 4.8，单独复制平台和平台工具，在 `build/exporttest/build/android-sdk/` 中补齐 Google 官方 Build Tools 36.1.0 和 Command-line Tools 24.0。两个压缩包均已按 [Google SDK 仓库清单](https://dl.google.com/android/repository/repository2-3.xml) 的 SHA-1 校验。下列第一条命令使用本机这份隔离 SDK 构建全部目标。新检出工程在上述默认路径准备好完整 SDK 后，直接运行 `./tools/export.ps1` 即可。

```powershell
./tools/export.ps1 -AndroidSdk ./build/exporttest/build/android-sdk
```

只构建桌面端时可省略 Android 环境。

```powershell
./tools/export.ps1 -Target Windows,Linux
```

只构建 Android 时可单独选择目标。

```powershell
./tools/export.ps1 -Target Android -AndroidSdk ./build/exporttest/build/android-sdk
```

脚本执行资源导入，按选定目标顺序导出，遇到失败退出码或日志中的 ERROR 时中止。导出后计算 SHA-256，Android 另以 apksigner 校验。日志在 `build/export-import.log` 与 `build/export-目标名.log`。各预设包含游戏 JSON，排除 tests、tools、docs 与 build。对同一工程串行运行脚本以免争用导入缓存和同名产物。[Godot 导出说明](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html)

## 2026-12-12 导出链路验证

在 `build/exporttest/` 复制相机主场景与素材，加入游戏和排除目录的 JSON 探针。三个目标均导出成功，导入和导出日志无 ERROR 或 WARNING。桌面打包日志、APK 目录均包含游戏探针，排除目录的探针未打入。Windows 文件以 `--headless --quit-after 5` 启动后正常退出，日志显示 4.8.stable.official.6b1d9928d。Linux 文件头验证为 ELF64 x86_64。Android 的 aapt 检查显示横屏、最低 API 24、目标 API 36、两种预期 ABI，apksigner 验证 v2 和 v3 签名通过。

此处验证范围限于隔离副本的构建链路。整合后的游戏仍需重新导出。Linux 启动、Android 真机输入与性能、iOS 和 macOS 导出、正式包名、发布证书与商店发行均为 OPEN。

整合 Phase 0 后再次执行三平台打包通过。Windows 包以 --headless --quit-after 10 启动退出，日志仅记录版本。Android v2/v3 签名通过。
