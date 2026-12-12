extends RefCounted

const Session := preload("res://scripts/core/session.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Save := preload("res://scripts/core/save_manager.gd")
const TOOLS := {"inspect":"查看", "straight":"道路", "curve":"弯道", "move":"改道",
	"split":"分割", "join":"合并", "build":"建造", "erase":"拆除"}
const HELP := {
	"inspect":"点选建筑或宅地查看详情",
	"straight":"依次点选道路端点，闭合后自动划地",
	"curve":"依次点选起点、控制点和终点",
	"move":"选择道路端点，再点选新位置",
	"split":"先点宅地内部，再点一下确定分割方向",
	"join":"点选两块共边宅地",
	"build":"点选空地放置建筑",
	"erase":"点选路段或建筑拆除，可撤销"
}

var game: Session
var tool := "inspect"
var selected := -1
var kind := "house"
var width := 20.0
var snap_grid := false
var constrain := false
var anchor := Vector2.INF
var bend := Vector2.INF
var cursor := Vector2.INF
var message := ""
var save_path := Save.DEFAULT_PATH
var scarce := false
var charter := false

func _init(session: Session) -> void:
	game = session

func reset(mode: String = "inspect") -> void:
	tool = mode
	anchor = Vector2.INF
	bend = Vector2.INF
	cursor = Vector2.INF
	selected = -1
	message = ""

func snap(point: Vector2, zoom: float) -> Vector2:
	if tool not in ["straight","curve","move"]:
		return point
	if constrain and anchor.is_finite():
		var vector := point - anchor
		point = anchor + Vector2.from_angle(snappedf(vector.angle(), PI / 4)) * vector.length()
	return Streets.snap(point,game.map.roads,17.0 / zoom,snap_grid)

func act(action: String) -> void:
	if TOOLS.has(action):
		reset(action)
	elif action.begins_with("kind_"):
		reset("build")
		kind = action.trim_prefix("kind_")
	elif action == "grid":
		snap_grid = not snap_grid
	elif action == "angle":
		constrain = not constrain
	elif action.begins_with("watch_") or action.begins_with("choice_"):
		game.clock.speed = 0
		if action.begins_with("choice_"):
			message = game.edit("choice",{"public":action=="choice_left"})
		else:
			message = game.edit("watch",{"key":action.trim_prefix("watch_")})
	elif action.begins_with("vote_") or action.begins_with("meet_"):
		game.clock.speed = 0
		if action.begins_with("meet_"):
			message = game.edit("negotiate",{"key":action.trim_prefix("meet_")})
		else:
			message = game.edit(action.trim_prefix("vote_"),{})
		if message.is_empty():
			message = game.state.council.events.back().text
	elif action == "transfer":
		game.clock.speed = 0
		message = game.edit("transfer",{"id":selected})
		if message.is_empty():
			message = "产权交易已登记"
	elif action == "width":
		width = 30.0 if width == 20 else (14.0 if width == 30 else 20.0)
	elif action == "save":
		message = Save.save(game.snapshot(),save_path)
		if message.is_empty():
			message = "地图已保存"
	else:
		reset()
		match action:
			"load":
				message = game.load_game(save_path)
				if message.is_empty():
					message = "已读取存档"
			"undo","redo":
				message = game.travel(action == "redo")
			"empty","sample","campaign":
				message = game.edit(action,{})
			"sandbox":
				message = game.edit(action,{"scarce":scarce,"charter":charter})

func pick(point: Vector2, inspect: bool, hit: int, zoom: float) -> void:
	message = ""
	if inspect:
		reset()
	var lot := game.map.lot_at(point)
	if hit != -1 and tool in ["inspect","erase"]:
		lot = game.map.find_lot(hit)
	var id: int = lot.get("id",-1)
	var p := snap(point,zoom)
	cursor = p
	match tool:
		"inspect":
			selected = id
		"straight","curve","move":
			if not anchor.is_finite():
				if tool == "move" and not game.map.roads.any(func(r: Dictionary) -> bool: return p == r.a or p == r.b):
					message = "请选择已有道路端点"
					return
				anchor = p
				message = "点选控制点" if tool == "curve" else "点选终点"
				return
			if tool == "curve" and not bend.is_finite():
				bend = p
				message = "点选终点"
				return
			message = game.edit(tool,{"a":anchor,"b":p,"width":width,"bend":bend})
			if message.is_empty():
				anchor = p if tool == "straight" else Vector2.INF
				bend = Vector2.INF
		"split","join":
			if selected == -1:
				if id == -1:
					message = "请先点选一块宅地"
					return
				anchor = p
				selected = id
				message = "点选分割方向" if tool == "split" else "点选相邻宅地"
				return
			message = game.edit(tool,{"id":selected,"a":anchor,"b":p,"second":id})
			if message.is_empty():
				reset(tool)
		"build":
			message = game.edit("build",{"id":id,"kind":kind,"point":point})
			selected = id
		"erase":
			if hit != -1:
				message = game.edit("demolish", {"id":hit})
			else:
				message = game.edit("erase", {"point":point})
