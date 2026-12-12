extends CanvasLayer

const W := preload("res://scripts/ui/widgets.gd")
const Editor := preload("res://scripts/ui/editor.gd")
const Geo := preload("res://scripts/world/geometry.gd")
signal action(id: String)
var base := Control.new()
var editor: Editor
var page := ""
var content: Control

func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","PingFang SC","Noto Sans CJK SC","Noto Sans SC","Droid Sans Fallback","Arial"])
	var skin := Theme.new()
	skin.default_font = font
	base.theme = skin
	add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.resized.connect(refresh)
	refresh()

func _press(id: String) -> void:
	if id == "menu":
		page = "" if page == id else id
		refresh()
		return
	page = ""
	action.emit(id)

func refresh() -> void:
	if not editor or not base.is_inside_tree():
		return
	if content:
		base.remove_child(content)
		content.queue_free()
	content = Control.new()
	base.add_child(content)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var map := editor.game.map
	var top := W.panel(content)
	top.custom_minimum_size.y = 46
	W.icon(top,"crest")
	W.label(top," LONDON  ",21)
	W.divider(top)
	W.label(top,"   泰晤士河北岸   ",17,W.GOLD)
	W.divider(top)
	W.label(top,"   街区  %d     宅地  %d     建筑  %d   " % [map.blocks.size(),map.lots.size(),map.buildings.size()],17)
	W.dock(top,Control.PRESET_TOP_LEFT,Vector2(18,16))
	var file := W.panel(content)
	for id: String in ["undo","redo","save","load","menu"]:
		var caption: String = {"save":"保存","load":"读取"}.get(id,"")
		var btn := W.button(file,id,caption,_press,page == id,id)
		btn.tooltip_text = {"undo":"撤销  Z","redo":"重做  Y","menu":"地图菜单"}.get(id,"")
	W.dock(file,Control.PRESET_TOP_RIGHT,Vector2(-18,16))
	var zoom := W.panel(content,true)
	for id: String in ["plus","home","minus"]:
		W.button(zoom,id,"",_press,false,id)
	W.dock(zoom,Control.PRESET_CENTER_RIGHT,Vector2(-18,0))
	var tools := W.panel(content)
	for id: String in Editor.TOOLS:
		if id in ["straight","split","build"]:
			W.divider(tools)
		var btn := W.button(tools,id,Editor.TOOLS[id],_press,id == editor.tool,id,true)
		btn.custom_minimum_size.x = 76
		btn.tooltip_text = Editor.HELP[id]
	W.dock(tools,Control.PRESET_CENTER_BOTTOM,Vector2(0,-16))
	var caption := editor.message
	if caption.is_empty() and editor.tool != "inspect":
		caption = Editor.HELP[editor.tool]
	if not caption.is_empty():
		var toast := W.panel(content,false,10)
		W.label(toast,"  " + caption + "  ",17,W.TEXT)
		W.dock(toast,Control.PRESET_CENTER_BOTTOM,Vector2(0,-98))
	if page == "menu":
		var menu := W.panel(content,true,10)
		W.button(menu,"empty","空白地图",_press)
		W.button(menu,"sample","重建河岸样例",_press)
		W.label(menu,"可使用撤销恢复",15,W.PALE)
		W.dock(menu,Control.PRESET_TOP_RIGHT,Vector2(-18,84))
	if editor.tool == "build":
		var kinds := W.panel(content)
		for k: String in map.catalogue:
			W.button(kinds,"kind_"+k,map.catalogue[k].name,_press,editor.kind == k)
		W.dock(kinds,Control.PRESET_CENTER_BOTTOM,Vector2(0,-155))
	if editor.tool in ["straight","curve","move"]:
		var options := W.panel(content)
		if editor.tool != "move":
			W.button(options,"width","路宽 %d" % editor.width,_press)
		W.button(options,"grid","网格吸附",_press,editor.snap_grid)
		W.button(options,"angle","45° 约束",_press,editor.constrain)
		W.button(options,"finish","结束",_press,false,"close")
		W.dock(options,Control.PRESET_CENTER_BOTTOM,Vector2(0,-155))
	if editor.tool == "inspect" and editor.selected != -1:
		_inspect()

func _inspect() -> void:
	var map := editor.game.map
	var lot := map.find_lot(editor.selected)
	if lot.is_empty():
		return
	var panel := W.panel(content,true,14)
	var building := map.occupant(lot.id)
	var title := "空地" if building.is_empty() else str(map.catalogue[building.kind].name)
	W.label(panel,"%s  ·  宅地 %d" % [title, lot.id],21,W.GOLD)
	W.label(panel,"第 %d 街区" % (lot.block+1),16,W.PALE)
	W.label(panel,"面积  %.0f    临街  %.1f" % [Geo.area(lot.poly),map.frontage(lot)],17)
	W.dock(panel,Control.PRESET_BOTTOM_LEFT,Vector2(18,-100))
