extends SceneTree

const Language := preload("res://scripts/ui/language.gd")
const Editor := preload("res://scripts/ui/editor.gd")
const Panels := preload("res://scripts/ui/city_panels.gd")
const Layers := preload("res://scripts/presentation/land_layers.gd")
const Council := preload("res://scripts/simulation/council.gd")
const History := preload("res://scripts/simulation/history.gd")
const Session := preload("res://scripts/core/session.gd")
const HUD := preload("res://scripts/ui/hud.gd")

var han := RegEx.create_from_string("[一-龥]")
var checks := 0
var failures := 0


func _check(result: bool, label: String) -> void:
	checks += 1
	if not result:
		failures += 1
		push_error(label)


func _translated(message: String) -> void:
	var result := Language.text(message)
	_check(han.search(result) == null and not result.is_empty(), message + " -> " + result)


func _initialize() -> void:
	_run.call_deferred()


func _check_page(hud: HUD, page: String) -> void:
	hud.page = page
	hud.refresh()
	var missed := []
	for item: Control in hud.content.find_children("*", "Control", true, false):
		if item is Label and item.text != "简体中文" and han.search(item.text) != null:
			missed.append(item.text)
		if han.search(item.tooltip_text) != null:
			missed.append(item.tooltip_text)
	_check(missed.is_empty(), "HUD %s missed %s" % [page, missed])


func _run() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://localization/en.json"))
	_check(not Language.english and Language.text("  查看  ") == "  查看  ", "default language")
	Language.english = true
	for source: String in catalog.messages:
		_check(Language.text(source) == catalog.messages[source] and han.search(catalog.messages[source]) == null, source)
	for template: String in catalog.templates:
		_translated(template.replace("{s}", "商户").replace("{n}", "27.25"))
	for labels: Dictionary in [Editor.TOOLS, Editor.HELP, Panels.PAGES, Layers.LABELS, Layers.OWNERS, Council.MOTIONS]:
		for label: String in labels.values():
			_translated(label)
	for event: Dictionary in History.events:
		for field: String in ["title", "record", "choice", "date", "left", "right"]:
			_translated(event[field])
		_translated(event.date + "    " + event.title)
		_translated("第 12 日  " + event.title + " · " + event.left)
		_translated("第 12 日  " + event.title + " · " + event.right)
	for person: Dictionary in Council.leaders.values():
		_translated("%s   %s    78%%    同盟" % [person.office, person.given])
		_translated("%s · %s · %s" % [person.family, person.temper, person.goal])
		_translated("第 4 日  与%s达成三日协议，拨付 12.1。" % person.office)
	for example: String in [
		"    民居  ·  宅地 235", "已缺粮 0 日   ", "已缺粮 8 日   赈济目标未达成",
		"点选空地放置建筑   ·   磨坊  33", "第 4 日  赈济法获 51% 支持，通过。",
		"第 12 日  市民安度危机。保留本局地契、议席与欠款，继续治理。",
		"第 4 日  集会沿商路传播，街坊代表要求重议税粮。",
		"  税收 +0.12    维护 −3.50  ", "面积 10245    临街 11.6", "土地  教会    使用  居民",
		"居民      280       4156.4      90%", "谷物         6         8       0.225",
		"通商协约剩余 1 日", "商户代表   爱丽丝    47%    洽谈",
		"1381 年 6 月 15 日    史密斯菲尔德", "第 112 日  值役改派至第 11 街区。"
	]:
		_translated(example)
	_check(Language.text("  6 月 11 日   08:00  ") == "  Jun 11   08:00  ", "campaign clock")
	_check(Language.text("  第 555 日   19:00  ") == "  Day 555   19:00  ", "normal clock")
	_check(Language.text("增税获 15% 支持，未通过。") == "Raise taxes defeated with 15% support.", "motion")
	_check(Language.text("14.00") == "14.00" and Language.text("LONDON") == "LONDON", "language neutral")
	_check(Language.text("未来内容") == "未来内容", "source fallback")
	var session := Session.new()
	for item: Dictionary in session.map.catalogue.values():
		_translated(item.name)
	session.edit("negotiate", {"key":"traders"})
	session.edit("raise_tax", {})
	session.edit("watch", {"key":"levy"})
	session.next_day()
	var saved := session.snapshot()
	for entry: Dictionary in session.state.council.events:
		_translated("第 %d 日  %s" % [entry.day + 1, entry.text])
	Language.english = false
	_check(Language.text("保存") == "保存" and saved == session.snapshot(), "switch preserves history")
	var hud := HUD.new()
	hud.editor = Editor.new(session)
	root.add_child(hud)
	hud._press("language")
	_check(Language.english, "HUD language action")
	for page: String in Panels.PAGES:
		_check_page(hud, page)
	_check_page(hud, "menu")
	_check_page(hud, "rules")
	hud.editor.scarce = true
	hud.editor.charter = true
	_check_page(hud, "rules")
	hud.editor.selected = session.map.buildings[0].lot
	_check_page(hud, "inspect")
	hud.editor.reset("build")
	_check_page(hud, "")
	hud.editor.reset("straight")
	_check_page(hud, "")
	hud.editor.reset()
	session.edit("campaign", {})
	_check_page(hud, "history")
	hud._press("language")
	_check(not Language.english and "月" in hud.time_label.text, "restore Chinese HUD")
	hud.queue_free()
	await process_frame
	print("Language: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
