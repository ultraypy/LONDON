extends RefCounted

const Glyph := preload("res://scripts/ui/glyph.gd")
const Language := preload("res://scripts/ui/language.gd")
const INK := Color("182e30")
const TEXT := Color("f6f2e4")
const GOLD := Color("e7c382")
const PALE := Color("bacdc7")

static func style(color: Color, radius: int = 9, shadow := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	if shadow:
		box.shadow_color = Color("0a171844")
		box.shadow_size = 7
		box.shadow_offset = Vector2(0,3)
		box.border_color = Color("faf1dc38")
		box.set_border_width_all(1)
	return box

static func panel(parent: Node, vertical := false, padding := 6) -> BoxContainer:
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel",style(Color("162b2dee"),13,true))
	parent.add_child(shell)
	var margin := MarginContainer.new()
	for side: String in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + side, padding)
	shell.add_child(margin)
	var row: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	margin.add_child(row)
	row.add_theme_constant_override("separation",4)
	return row

static func shell(row: BoxContainer) -> PanelContainer:
	return row.get_parent().get_parent()

static func label(parent: Node, content: String, size := 18, color := TEXT) -> Label:
	var result := Label.new()
	result.text = Language.text(content)
	result.add_theme_color_override("font_color",color)
	result.add_theme_font_size_override("font_size",size)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(result)
	return result

static func icon(parent: Node, action: String, color := GOLD) -> Control:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	var glyph := Glyph.new(action)
	glyph.modulate = color
	holder.add_child(glyph)
	return glyph

static func button(parent: Node, action: String, title: String, callback: Callable, active := false, symbol := "", vertical := false) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.name = "Action_" + action
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var color := INK if active else TEXT
	var fill := Color("ffffff11") if symbol.is_empty() and not title.is_empty() else Color.TRANSPARENT
	button.add_theme_stylebox_override("normal",style(GOLD if active else fill))
	button.add_theme_stylebox_override("hover",style(Color("f4cf8a") if active else Color("3d5657")))
	button.add_theme_stylebox_override("pressed",style(Color("c1a46f") if active else Color("4e706b")))
	var row: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",2 if vertical else 7)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not symbol.is_empty():
		icon(row,symbol,color)
	var caption_width := 0
	if not title.is_empty():
		var text := label(row,title,16 if vertical else 17,color)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption_width = ceili(text.get_combined_minimum_size().x)
	var icon_width := 31 if not symbol.is_empty() and not title.is_empty() and not vertical else 0
	button.custom_minimum_size = Vector2(maxi(46, caption_width + 22 + icon_width),60 if vertical else 46)
	button.pressed.connect(callback.bind(action))
	return button

static func divider(parent: Node) -> void:
	var separator := ColorRect.new()
	separator.custom_minimum_size = Vector2(1,25)
	separator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	separator.color = Color("e1e8d634")
	parent.add_child(separator)

static func dock(row: BoxContainer, preset: Control.LayoutPreset, offset: Vector2) -> void:
	var container := shell(row)
	container.set_anchors_and_offsets_preset(preset,Control.PRESET_MODE_MINSIZE)
	if preset in [Control.PRESET_CENTER_LEFT,Control.PRESET_CENTER_RIGHT]:
		container.grow_vertical = Control.GROW_DIRECTION_BOTH
	if preset in [Control.PRESET_BOTTOM_RIGHT,Control.PRESET_CENTER_BOTTOM,Control.PRESET_BOTTOM_LEFT]:
		container.grow_vertical = Control.GROW_DIRECTION_BEGIN
	container.position += offset
