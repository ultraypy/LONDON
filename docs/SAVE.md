# 快照存档 v1

`scripts/core/save_manager.gd` 提供静态接口。默认路径为 `user://city.json`，调用方可以传入同一目录下的独立槽位。空字典是读取失败的标记。

- `save(state, path)` 接收非空快照。成功返回空字符串，失败返回中文原因。
- `load_state(path)` 返回独立字典。当前世界须由调用方在领域校验通过后替换。读取本身不修改文件。

## 编码

UTF-8 JSON 根对象包含 `format`（LONDON）、`version`（1）、`sha256`、`state`。字典仅接受字符串键。字符串、布尔值及 null 保留原值。数组首项标示类型，后续元素依次为数据。

| 标签 | 有效载荷 |
| --- | --- |
| array | 递归编码的成员，读回普通 Array |
| int | 十进制有符号 64 位整数字符串，保留超出双精度整数范围的 ID |
| float | Godot encode_double 的 8 字节十六进制文本，保留标量精度 |
| point | Vector2 的 x、y 数值 |
| points | PackedVector2Array 的连续 x、y 对，允许空序列 |

原型拒绝对象、非有限数及未知标签。嵌套上限 48，文件上限 16 MiB，正式阈值待大地图测试。回归时发现 JSON 十进制数 `90.30000305175781` 读回后再输出会变成 `90.3000030517578`。标量使用精确字节表示，向量按引擎坐标精度解码后再编码。SHA-256 校验的是按键排序、完整精度输出的规范化状态，用于发现损坏。校验通过后仍需检查地图几何、对象关系和模拟约束。[Godot JSON](https://docs.godotengine.org/en/stable/classes/class_json.html)

## 写入与恢复

进程内用互斥锁串行存取。在目标文件同一目录创建 `.tmp`，写完后刷新并关闭，再重新读取、验证校验值和状态一致性。仅当主档有效时，才将它改名为 `.bak`。最后用临时文件替换主档。替换失败时尝试恢复原主档。仅剩一份有效临时文件时，先将其保护为备份，再开始下一次写入。[FileAccess](https://docs.godotengine.org/en/stable/classes/class_fileaccess.html) · [DirAccess](https://docs.godotengine.org/en/stable/classes/class_diraccess.html)

按主档、备份、临时文件的顺序读取第一份可验证状态。遇到 LONDON 未支持版本时停止回退，防止静默降版。下一版本应新增显式迁移和往返样本。多进程同时写一个槽位、跨版本迁移与设备断电持久性为 OPEN。

## 回归

项目根目录执行 `godot --headless --path . --script res://tests/test_save.gd`。Godot 4.8 stable 下 67 次断言全部通过。覆盖整型极值、高精度数、嵌套容器与 500 个不规则地面坐标，检查损坏、未知版本、非法标签、对象、循环引用、路径冲突、模拟轮换中断和 4 个线程并发写入。测试使用本次进程专属目录并清理测试文件。
