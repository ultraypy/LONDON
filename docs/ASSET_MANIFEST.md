# LONDON 资产清单

## 原型资源 v1

本批资源用于验证固定斜俯视、遮挡、缩放、选中与放置。画面以中世纪晚期伦敦及周边为视觉习作，年代、构造、树种和船型的史料核对均为 **OPEN**。首发时代待定。图像由内置 ImageGen 按下方提示生成，无外部参考图。许可证字段统一为 **OPEN**，待项目方确认发行授权与署名方式。版本统一为 **v1**。

下表路径从 `res://assets/` 起算，目录表示类别，文件名去掉扩展名后为 Asset ID。坐标原点为图片左上角，Pivot 用宽高的比例表示。建筑的落地点位于地基中央附近，图像不另带物理碰撞体，地面占用与可建性由世界层处理。树木、灌木、船只均作环境表现，无碰撞与模拟属性。建筑名描述画面用途，各类生产与机构规则以模拟模块实现进度为准。

| Asset ID 及路径 | 名称及用途 | 来源格（行,列） | 分辨率 px | Pivot |
|---|---|---|---:|---|
| `buildings/house.png` | 木构民宅 | A 1,1 | 346×388 | 0.50, 0.80 |
| `buildings/shop.png` | 商铺 | A 1,2 | 365×403 | 0.50, 0.80 |
| `buildings/bakery.png` | 面包坊 | A 1,3 | 377×365 | 0.50, 0.80 |
| `buildings/mill.png` | 水磨坊 | A 2,1 | 357×366 | 0.50, 0.80 |
| `buildings/market.png` | 市场棚亭 | A 2,2 | 393×339 | 0.50, 0.80 |
| `buildings/farm.png` | 茅顶农舍 | A 2,3 | 379×321 | 0.50, 0.80 |
| `buildings/church.png` | 石砌教堂 | A 3,1 | 398×400 | 0.50, 0.80 |
| `buildings/hall.png` | 行会大厅 | A 3,2 | 394×408 | 0.50, 0.80 |
| `buildings/warehouse.png` | 木构仓库 | A 3,3 | 407×380 | 0.50, 0.80 |
| `vegetation/oak.png` | 橡树 | B 1,1 | 681×677 | 0.50, 0.92 |
| `vegetation/elm.png` | 榆树 | B 1,2 | 502×725 | 0.50, 0.92 |
| `vegetation/willow.png` | 柳树 | B 1,3 | 668×646 | 0.50, 0.92 |
| `decorations/barge.png` | 载货帆船 | C 1,1 | 505×523 | 0.50, 0.80 |
| `decorations/skiff.png` | 褐帆小船 | C 1,2 | 468×486 | 0.50, 0.80 |
| `vegetation/hedge.png` | 树篱 | C 2,1 | 532×293 | 0.50, 0.75 |
| `vegetation/bush.png` | 开花灌木 | C 2,2 | 406×295 | 0.50, 0.75 |

## 切图与检查

原图存放在 `tools/split_assets_sources/`，由 `.gdignore` 排除在 Godot 导入流程之外。每张原图保留透明通道，原图只作切图输入，无碰撞和场景锚点。

| 编号 | 源文件 | 分辨率 px | SHA-256 |
|---|---|---:|---|
| A | buildings.png | 1254×1254 | `8E71377762201A1D86BA9543AA635C5A07EC40AAF31B9D07A411B1253A980EAD` |
| B | vegetation.png | 2172×724 | `E15C1CADC9831F44DBD527E39AFDDF47913598D155A2E34DD29BD288A7FC5A24` |
| C | riverside.png | 1254×1254 | `B0A59D67C3B472F5814003904FAF16E8C135A6AC01F4489E6D064A1EE28370B4` |

在 Windows PowerShell 中从工程根目录执行下列命令可复验，输出目录应为空。默认拒绝覆盖，重新生成原位置的现有资源需要显式指定 `-Replace`。

```powershell
./tools/split_assets.ps1 -Destination ./build/check-sprites
```

按各原图实际留白选择切线。对每格检查尺寸和非空性，按 Alpha ≥ 24/255 计算可见轮廓。占格面积低于 10% 或边界空隙少于 4 px 则中止。以原像素保留 4 px 边距，树木下方附加透明空间。2026-12-12 检查结果为 16/16 通过，最小可见边距 8 px。三张拼图均检查了主体完整性和顺序，复切后的 16 个 SHA-256 与工程内成品逐一相符。

## 原始提示词

三次生成均启用了透明背景。分辨率以返回文件实测值登记。

<details><summary>A · buildings.png</summary>

```text
Use case: stylized-concept. Asset type: transparent PNG strategy game sprite sheet for an original historical city-builder in late medieval London. A refined, historically grounded gouache painting on transparent film. Intricate yet clean at small scale, soft dry brush detail, natural restrained muted colors. Orthographic isometric three-quarter view from 35 degrees above the ground, parallel lines, very consistent camera, fixed light falling from upper left. No labels, numbers, lines, grid marks, border, text, logo, background, people, ground tile, terrain, or extended shadows. No thick outlines, no cartoon, no 3D plastic look. Each sprite must have its WHOLE silhouette in its own equal cell, precisely centered, with clear transparent space between sprites on every side, no shared lines, no overlapping.
Produce a square 2048x2048 sheet of exactly NINE different isolated individual buildings strictly in 3 evenly spaced rows with exactly THREE buildings in each row and three columns. Each fits within 80% of the width and 80% of the height of its cell, all cells same size, enough transparent gutter to cut at the thirds. Every building has the same pitched roof axis running lower left to upper right, the front faces the viewer on the left, right-hand wall in shade. Natural earthy sienna and weathered muted brick-red tiled roofs, warm pale ochre lime plaster between rich dark oak half timbers, warm grey stone, straw. Distinct structural silhouettes and proportions, calm painterly shadows. Exactly this sequence, reading left to right:
Top row: (1) modest two-storey half-timbered jettied London town house with russet tile gable and tiny leaded windows, (2) prosperous merchant's half-timbered shop with overhanging upper floor, clay tiles and muted sage linen awning over a counter, (3) low tile-roof bakery with broad masonry chimney and visible loaves in open shopfront.
Middle row: (4) compact flour mill with wooden waterwheel attached at right, no water, (5) open timber-framed market pavilion with muted striped red and cream canvas canopy above produce baskets, (6) a small rural single-storey farm cottage with steep straw thatch, weathered timber and a few grain sheaves.
Bottom row: (7) English grey stone parish church with short crenellated square bell tower on the left and pointed arch windows, (8) stately long civic guild hall with tall traceried windows, warm grey stone base, ornate oak framing and red tiled roof, (9) sturdy dark oak timber grain warehouse with prominent loft door and overhanging wooden hoist, weathered dark brown shingle roof and barrels at the entrance.
```

</details>

<details><summary>B · vegetation.png</summary>

```text
Use case: stylized-concept. Asset type: transparent PNG strategy game sprite sheet for an original historical city-builder in late medieval London. A refined, historically grounded gouache painting on transparent film. Intricate yet clean at small scale, soft dry brush detail, natural restrained muted colors. Orthographic isometric three-quarter view from 35 degrees above the ground, parallel lines, very consistent camera, fixed light falling from upper left. No labels, numbers, lines, grid marks, border, text, logo, background, people, ground tile, terrain, or extended shadows. No thick outlines, no cartoon, no 3D plastic look. Each sprite must have its WHOLE silhouette in its own equal cell, precisely centered, with clear transparent space between sprites on every side, no shared lines, no overlapping.
Produce a very wide landscape transparent sprite sheet in exactly one horizontal row with THREE mature individual English trees centered at 1/6, 1/2 and 5/6 of the canvas width, all 3 fully visible, with at least 12% transparent gutters between them. Precisely one tree per third, without crossing boundaries. Trees are shown in full from the same three-quarter high isometric city-builder camera, with textured trunks visible on the bottom and crowns above. Left: mature English oak with spreading, lobed deep olive-green crown and a broad, twisting trunk. Center: tall elegant elm, upright and slender with a soft grey-green vase-like leafy crown. Right: graceful old willow in pale sage green with cascading foliage parting enough to show a short twisted trunk. Soft, layered, atmospheric yet crisp painterly leaves grouped in convincing masses, dappled sunlit upper left branches, muted shaded cool greens in the lower right boughs. Isolate single trees only. No grass, bush, roots sprawling over ground, soil or environmental context.
```

</details>

<details><summary>C · riverside.png</summary>

```text
Use case: stylized-concept. Asset type: transparent PNG strategy game sprite sheet for an original historical city-builder in late medieval London. A refined, historically grounded gouache painting on transparent film. Intricate yet clean at small scale, soft dry brush detail, natural restrained muted colors. Orthographic isometric three-quarter view from 35 degrees above the ground, parallel lines, very consistent camera, fixed light falling from upper left. No labels, numbers, lines, grid marks, border, text, logo, background, people, ground tile, terrain, or extended shadows. No thick outlines, no cartoon, no 3D plastic look. Each sprite must have its WHOLE silhouette in its own equal cell, precisely centered, with clear transparent space between sprites on every side, no shared lines, no overlapping.
Produce a square transparent sprite sheet divided into exactly FOUR equal quadrants, one sprite centered in each quadrant with at least 12% clear transparent inset from each boundary. Exactly TWO small medieval English wooden sailing trade boats typical of a river setting IN THE TOP ROW and TWO low shrub clusters IN THE BOTTOM ROW. All individually isolated with transparent background and enough clearance for splitting. The boats are viewed from above at 35 degrees and a THREE-QUARTER angle, with hulls oriented ALONG DIAGONALS, one directed left and one directed right. Each whole sail, rope, mast, hull and rudder must fit inside the quadrant. Absolutely no water, no reflection, no waves, no ground.
Upper left sprite at (25%, 25%): broad Thames cargo barge with low brown planked hull, a few barrels and one short mast with a single simple square sail of weathered flax canvas in pale bone and the bow on the LOWER LEFT. Upper right sprite at (75%, 25%): narrower timber working skiff with a simple muted russet single sail and coiled rope on board, bow toward the LOWER RIGHT. No flags, cannons or modern equipment.
Lower left sprite at (25%, 75%): low broad informal cluster of irregular olive green leafy hedge shrubs, gently clipping together; lower right sprite at (75%, 75%): a small low rounded soft sage-green hawthorn bush with a few little pale flowers. Each sprite isolated against real transparency in its own quadrant. No other objects.
```

</details>

## 地表资源 v1

地表共用上述年代假设和许可状态。内置 ImageGen 分别生成两张不透明纹理，以文件名为 Asset ID，类别为地表，无碰撞体。锚点按世界投影原点 (0, 0) 连续采样。河道为技术试验曲线，实际历史河岸线及潮汐变化均为 **OPEN**。着色器 `assets/terrain/estuary.gdshader` 结合地表投影和两岸采样值生成浅滩、水线与坡面，`scripts/presentation/terrain.gd` 缓存芦苇笔触。水域判定调用 `scripts/world/river.gd` 的 `wet`。

| 文件 | 名称及用途 | 分辨率 px | SHA-256 |
|---|---|---:|---|
| `terrain/meadow.png` | 草甸与野花，陆地底色及岸边纹理 | 1536×1024 | `E5609B5F9C23B4C9A85ACA01FAC9ACDA697EDF3081BE7DF74DFA0294278BD94A` |
| `terrain/current.png` | 水面与反光，河道纹理 | 1536×1024 | `68B6D802588D5CBB778B3C513BC43B37CDB74CB6B4A902A43441A67D9FDF5CFD` |

<details><summary>meadow.png</summary>

```text
Use case: stylized-concept. Produce a SINGLE seamless texture for the ground layer of a hand-painted historical medieval city builder in a refined English gouache illustration style. Landscape format 1536 x 1024. Orthographic 35 degree bird's eye view, completely flat plane filled edge to edge, no horizon or perspective. Tileable across every edge. Soft daylight from the upper left. Luminous and fresh muted colors, fine dry-brush opaque paint, subtle paper tooth. Quiet, deliberately restrained natural variation suitable for a strategy map with buildings to be added later. No border, text, linework, structures, roads, creatures, props, shadows, frames or watermark. No vignette or gradient in lighting. Please make an absolutely seamless game texture, equal density across the frame, no focal point.
An unbroken carpet of English meadow grass seen from high enough that this area represents a hundred metres of grassland. Warm soft mossy olive green and pale yellow-green spring foliage with subtle mottled patches of golden buff grass and cooler sage. Tiny delicate clumps of fine blades in different orientations, short dry brush flecks over layered broken broad gouache brush strokes. Gentle, sunlit. A few very small sparse dots of cream, white and soft yellow wildflowers in loose natural clusters, scattered unobtrusively. Grass only, no large flowers, no bushes, no trees, no water, no bare dirt patch, no paths, no large objects, no dark spots or sharp contrast.
```

</details>

<details><summary>current.png</summary>

```text
Use case: stylized-concept. Produce a SINGLE seamless texture for the ground layer of a hand-painted historical medieval city builder in a refined English gouache illustration style. Landscape format 1536 x 1024. Orthographic 35 degree bird's eye view, completely flat plane filled edge to edge, no horizon or perspective. Tileable across every edge. Soft daylight from the upper left. Luminous and fresh muted colors, fine dry-brush opaque paint, subtle paper tooth. Quiet, deliberately restrained natural variation suitable for a strategy map with buildings to be added later. No border, text, linework, structures, roads, creatures, props, shadows, frames or watermark. No vignette or gradient in lighting. Please make an absolutely seamless game texture, equal density across the frame, no focal point.
Entire image shows only the calm, broad surface of the River Thames, a hundred metres of gently rippled water. Soft luminous low-saturation midtone slate blue-grey water faintly tending towards teal, subtly mottled deeper and lighter patches. Fine horizontal short broken gouache brush strokes, small delicate pale silver and ivory sunlight glints scattered softly here and there in tiny clusters, lots of watery, calm negative space. Natural silky ripples in muted steel blue and darker cool blue-grey along a gently flowing river. No shore, vegetation, rocks, boats or land. No distinct reflections apart from scattered tiny horizontal glints. No large waves, no whitecaps or foam.
```

</details>

## HUD 矢量图标 v1

以下 29 项均属 UI 图标。项目内原创几何绘制，源文件 `scripts/ui/glyph.gd`，授权随项目代码（发布许可 OPEN）。用于各时期的交互界面。设计画布 24×24 逻辑像素，锚点居中 (0.5, 0.5)，无碰撞体，点击由外层按钮接收。白色笔画由控件的 `modulate` 着色。双塔城门是界面标识，未指定史实建筑。

| Asset ID | 名称及用途 |
|---|---|
| `inspect` | 指针选择 |
| `straight` | 直路 |
| `curve` | 曲线道路 |
| `move` | 移动 |
| `split` | 分割 |
| `join` | 合并 |
| `build` | 建造 |
| `erase` | 擦除 |
| `undo` | 撤销 |
| `redo` | 重做 |
| `save` | 存档 |
| `load` | 读取 |
| `home` | 回到中心 |
| `plus` | 放大 |
| `minus` | 缩小 |
| `menu` | 菜单 |
| `layers` | 图层 |
| `land` | 土地 |
| `economy` | 经济 |
| `politics` | 政治 |
| `military` | 军事 |
| `diplomacy` | 外交 |
| `history` | 历史 |
| `people` | 人口 |
| `clock` | 时钟 |
| `pause` | 暂停 |
| `play` | 播放 |
| `close` | 关闭 |
| `crest` | 双塔城门 |

## 行人资源 v1

内置 ImageGen 生成一张中世纪晚期伦敦成年市民的透明拼图，人物均为虚构。服饰与职业对应关系尚待历史核对，发布许可 **OPEN**。每个角色用于道路行走的远景表现。人物分类为 `characters`，路径 `res://assets/characters/<Asset ID>.png`，无物理碰撞体，脚下锚点 (0.5, 0.95)。每人一张原始姿态，按高度等比缩放。

源文件 `tools/split_assets_sources/characters.png`，1254×1254，SHA-256 为 `58E620ECBF50503FC0CFE1E023296A07F3694B17BB602F55D871920F9BB0FBF9`。使用 `tools/split_assets.ps1` 按 3×3 网格切图，9/9 通过，最小可见边距 18 px。加入本组后该脚本共生成 25 张透明 PNG。

| Asset ID | 名称 | 来源格（行,列） | 分辨率 px | 朝向 |
|---|---|---|---:|---|
| person0 | 扛粮袋的搬运工 | 1,1 | 234×366 | 右下 |
| person1 | 提苹果篮的女商贩 | 1,2 | 220×358 | 左下 |
| person2 | 抱布卷的商人 | 1,3 | 246×376 | 右 |
| person3 | 提面包篮的烘焙师 | 2,1 | 231×373 | 左 |
| person4 | 戴兜帽的工人 | 2,2 | 205×381 | 右上 |
| person5 | 抱亚麻布的妇人 | 2,3 | 200×376 | 右下 |
| person6 | 提木桶的码头工 | 3,1 | 243×373 | 左下 |
| person7 | 挎篮的妇人 | 3,2 | 213×383 | 左上 |
| person8 | 抱书的文书 | 3,3 | 208×383 | 右下 |

<details><summary>characters.png</summary>

```text
Use case: stylized-concept. A 3 by 3 sheet of exactly NINE isolated full-body sprites of adult townsfolk walking in late medieval London for an original hand-painted historical city-builder. Square format 1536×1536, transparent PNG with true alpha. 3 evenly spaced rows and 3 evenly spaced columns, one complete person centered in each equal cell. Each character occupies only 75 percent of the HEIGHT of its cell. Keep wide transparent gaps between every person, nothing crosses cell boundaries. No scene, no ground, no text, no lines or labels, no frames or shadows. Consistent scale for all nine.
Every figure is viewed from the SAME high isometric camera 35 DEGREES ABOVE THE GROUND LOOKING DOWN, the tops of their heads, hats and shoulders are clearly visible. Three-quarter profiles walking in natural candid strides in different directions. Each adult is a single sprite, legs fully visible and anatomically correct, no one interacting with another. Restrained, earthy, finely hand-painted historical gouache illustration. The costumes are practical wool and linen in muted moss, woad blue, faded brick red and unbleached canvas with leather footwear. Soft natural light from the upper left. Strong and distinct silhouette per person for excellent legibility when shrunk to 28 pixels. No toy proportions, black outlines or caricature, no weapons, no modern clothing.
Top row left to right: (1) adult porter in light brown tunic and russet wool hood carrying a grain sack over one shoulder walking to lower right, (2) adult market woman in sage kirtle and cream coif and apron carrying a round willow basket with apples walking to lower left, (3) adult bearded merchant in long dark blue gown with a charcoal wool cap carrying a folded cloth walking toward the right.
Middle row: (4) adult baker in cream apron and short clay-red tunic carrying a basket of bread loaves to the left, (5) adult labourer in ochre belted tunic and grey hood walking away toward upper right, (6) adult woman in a muted burgundy gown and soft white veil carrying folded linens walking toward lower right.
Bottom row: (7) adult dockworker with tied leggings and a teal tunic carrying a small wooden pail to the lower left, (8) adult townswoman in dusty blue gown and white headscarf walking away toward the upper left carrying a basket, (9) adult clerk in an ankle-length dark umber robe and soft red cap holding a small closed book walking toward lower right. Exactly 9 separate sprites, no other objects.
```

</details>

Android 调试包暂以 hall.png 兼作启动图标，发行图标 OPEN。

## 声音

[音频登记](AUDIO.md)包含两项原创声音的来源、授权状态、规格、用途与版本。人物贴图导入时边长上限 128 px，保留原始 PNG 与 mipmap。
