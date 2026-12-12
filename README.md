# LONDON · 泰晤士河北岸

以 Godot 4.8 stable 和静态类型 GDScript 实现的横屏城市模拟开发版。默认打开可编辑的河岸沙盒，时间暂停。右上角菜单可切换英语、声音、自定义沙盒、空白地图或 1381 年情境。

![LONDON 实机画面 · 泰晤士河北岸沙盒](docs/images/city.png)

## 运行

- 仓库提供源码，安装包需自行导出。本地导出目录为 `build/dist/`。在 Windows 双击 `LONDON.exe`。Android 调试包为 `LONDON-debug.apk`，支持 arm64-v8a 与 x86_64。
- 源码可用 Godot 4.8 标准版导入 `project.godot` 后按 F5。首次运行 CLI 时先导入纹理与音频。
- 需要平台模板和 SDK 的构建流程见[导出说明](docs/EXPORT.md)。本地工具、临时文件和安装包均置于被忽略的 build 目录。

```powershell
godot --headless --path . --import
godot --path .
```

## 开始一局

1. 点击顶部播放键或按空格。按“次日”或 N 可逐日结算。点击左侧“经济”查看进口、产出、库存和单价，在“图层”选择货运核对通行路段。
2. 选择空地并查看地价。切换“建造”，选定类型，点空地落位。建筑和铺路会消耗市库。点建筑可查看员工、住户、经营者及库存。土地有报价时可交易。
3. 从菜单进入“空白地图”。选择“道路”后逐点勾勒边界，最后点回起点。选“分割”时先点地块内部，再点第二点确定直线方向。选“合并”后点两块相邻宅地。建筑占地冲突、临街不足及产权冲突会提示原因。
4. 从菜单进入“1381 · 六月风潮”。在“纪事”处理三次决策，观察十二天内的粮食与债务。可先切到“议会”争取代表支持，再回“纪事”继续决策。目标结算后可继续治理。
5. 手动保存后，重新运行并点“读取”。默认单槽为 `user://city.json`。Windows 路径为 `%APPDATA%/LondonCity/city.json`。启动时显示河岸样例。读取及重开地图可在本次会话撤销，撤销回到编辑前的时间与账本。

## 操作与验证

拖动平移，滚轮或双指缩放，长按查看。R 道路，C 弯道，B 建造，X 分割，M 合并，Esc 或右键退出工具，Z / Y 撤销与重做，Home 归位。游戏内 F5 保存、F9 读取。

根目录 PowerShell 7 执行 `./tools/test.ps1 -Graphics`。如使用系统安装的引擎，可用 `-Engine` 传入控制台可执行文件路径。测试用独立临时文件，结果在 `build/tests/`。

[开发交付报告](docs/REPORT.md) · [系统设计](docs/GDD.md) · [架构](docs/TDD.md) · [验证记录](docs/VALIDATION.md) · [性能](docs/PERFORMANCE.md) · [后续工作](docs/ROADMAP.md) · [史料与推演边界](docs/HISTORY.md)
