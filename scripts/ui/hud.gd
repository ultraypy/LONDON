extends CanvasLayer

const W := preload("res://scripts/ui/widgets.gd")
const Editor := preload("res://scripts/ui/editor.gd")
const Panels := preload("res://scripts/ui/city_panels.gd")
const Language := preload("res://scripts/ui/language.gd")
signal action(id: String)
var base := Control.new()
var editor: Editor
var page := ""
var content: Control
var time_label: Label
var treasury_label: Label
var population_label: Label
var status_label: Label
var active_layer := ""
var audio_enabled := false
var ready_for_drawing := false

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
	ready_for_drawing = true
	refresh()

func _press(id: String) -> void:
	if id == "language":
		Language.english = not Language.english
		refresh()
		return
	if id in ["rules","scarce","charter"]:
		if id == "rules":
			page = "rules"
		elif id == "scarce":
			editor.scarce = not editor.scarce
		else:
			editor.charter = not editor.charter
		refresh()
		return
	if id == "menu" or Panels.PAGES.has(id):
		page = "" if page == id else id
		action.emit("inspect")
		return
	if id.begins_with("layer_"):
		active_layer = id.trim_prefix("layer_")
		action.emit(id)
		return
	if id == "dismiss":
		page = ""
		action.emit("inspect")
		return
	if id == "sound":
		action.emit(id)
		return
	if id in ["speed","toggle","day","home","plus","minus","save"] or id.begins_with("meet_") or id.begins_with("vote_") or id.begins_with("watch_") or id.begins_with("choice_"):
		action.emit(id)
		return
	page = ""
	action.emit(id)

func refresh() -> void:
	if not ready_for_drawing:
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
	W.label(top," 泰晤士河北岸 ",16,W.GOLD)
	W.divider(top)
	W.icon(top,"economy")
	treasury_label = W.label(top,"",18)
	W.icon(top,"people")
	population_label = W.label(top,"",18)
	status_label = W.label(top,"",16)
	_update_totals()
	W.dock(top,Control.PRESET_TOP_LEFT,Vector2(18,16))
	var time := W.panel(content)
	time_label = W.label(time,"",17)
	time_label.custom_minimum_size.x = 138
	update_time()
	W.button(time,"toggle","",_press,false,"play" if editor.game.clock.speed == 0 else "pause")
	W.button(time,"speed","%d×" % editor.game.rate,_press)
	W.button(time,"day","次日",_press)
	W.dock(time,Control.PRESET_CENTER_TOP,Vector2(72,16))
	var file := W.panel(content)
	for id: String in ["undo","redo","save","load","menu"]:
		var caption: String = {"save":"保存","load":"读取"}.get(id,"")
		var btn := W.button(file,id,caption,_press,page == id,id)
		btn.tooltip_text = Language.text({"undo":"撤销  Z","redo":"重做  Y","menu":"地图菜单"}.get(id,""))
	W.dock(file,Control.PRESET_TOP_RIGHT,Vector2(-18,16))
	var zoom := W.panel(content,true)
	for id: String in ["plus","home","minus"]:
		W.button(zoom,id,"",_press,false,id)
	W.dock(zoom,Control.PRESET_CENTER_RIGHT,Vector2(-18,0))
	var pages := W.panel(content,true)
	for id: String in Panels.PAGES:
		W.button(pages,id,Panels.PAGES[id],_press,page == id,id,true)
	W.dock(pages,Control.PRESET_CENTER_LEFT,Vector2(18,0))
	var tools := W.panel(content)
	for id: String in Editor.TOOLS:
		if id in ["straight","split","build"]:
			W.divider(tools)
		var btn := W.button(tools,id,Editor.TOOLS[id],_press,id == editor.tool,id,true)
		btn.custom_minimum_size.x = 76
		btn.tooltip_text = Language.text(Editor.HELP[id])
	W.dock(tools,Control.PRESET_CENTER_BOTTOM,Vector2(0,-16))
	var caption := editor.message
	if caption.is_empty() and editor.tool != "inspect":
		caption = Editor.HELP[editor.tool]
		if editor.tool == "build":
			caption += "   ·   %s  %d" % [map.catalogue[editor.kind].name,map.catalogue[editor.kind].cost]
	if not caption.is_empty():
		var toast := W.panel(content,false,10)
		var line := W.label(toast,"  " + caption + "  ",17,W.TEXT)
		if Panels.PAGES.has(page) or editor.selected >= 0:
			line.custom_minimum_size.x = 350
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			W.dock(toast,Control.PRESET_BOTTOM_RIGHT,Vector2(-18,-114))
		else:
			W.dock(toast,Control.PRESET_CENTER_BOTTOM,Vector2(0,-98))
	if page == "menu":
		var menu := W.panel(content,true,10)
		W.button(menu,"empty","空白地图",_press)
		W.button(menu,"sample","重建河岸样例",_press)
		W.button(menu,"rules","自定义沙盒",_press)
		W.button(menu,"campaign","1381 · 六月风潮",_press)
		W.label(menu,"可使用撤销恢复",15,W.PALE)
		W.button(menu,"sound","音乐与音效    " + ("开" if audio_enabled else "关"),_press,audio_enabled)
		W.button(menu,"language","简体中文" if Language.english else "English",_press)
		W.dock(menu,Control.PRESET_TOP_RIGHT,Vector2(-18,84))
	if page == "rules":
		var rules := W.panel(content,true,12)
		Panels.title(rules,"河岸沙盒",_press)
		W.button(rules,"scarce","紧缺开局" if editor.scarce else "常规开局",_press,editor.scarce)
		W.label(rules,"市库 180    进口 52%" if editor.scarce else "市库 600    进口 100%",16,W.PALE)
		W.button(rules,"charter","设佃户议席" if editor.charter else "原议席制度",_press,editor.charter)
		W.button(rules,"sandbox","开始沙盒",_press,true)
		W.dock(rules,Control.PRESET_TOP_RIGHT,Vector2(-18,84))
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
	var current := page
	if editor.tool == "inspect" and editor.selected != -1:
		current = "inspect"
	if current == "inspect" or Panels.PAGES.has(current):
		var panel := W.panel(content,true,14)
		panel.custom_minimum_size.x = 260
		Panels.populate(panel,current,editor,_press,active_layer)
		var left := W.shell(pages).get_combined_minimum_size().x + 27
		W.dock(panel,Control.PRESET_CENTER_LEFT,Vector2(left,0))

func refresh_day() -> void:
	if Panels.PAGES.has(page) or editor.selected != -1:
		refresh()
		return
	_update_totals()
	update_time()

func _update_totals() -> void:
	var state := editor.game.state
	treasury_label.text = "%.1f  " % state.treasury
	population_label.text = "%d   " % state.population
	var status := "缺粮" if state.unmet > 0.1 else ("负债" if state.debt > 0 else "平稳")
	if state.council.protest:
		status = "集会"
	if not state.council.office:
		status = "在野"
	status_label.text = Language.text(status+"  ")
	status_label.add_theme_color_override("font_color",W.GOLD if status != "平稳" else Color("a3d6bb"))

func update_time() -> void:
	var state := editor.game.state
	var date := "第 %d 日" % (state.day + 1)
	if state.history.campaign and state.day < 12:
		date = "6 月 %d 日" % (11 + state.day)
	time_label.text = Language.text("  %s   %02d:00  " % [date,editor.game.clock.hour])
