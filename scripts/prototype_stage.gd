extends Node2D
## 16-bit cozy-noir procedural pixel-art stage renderer & player controller.
## Uses integer-aligned rectangles and warm-vs-indigo lighting for Apt. 8.

signal interact_requested(item: Dictionary)
signal room_changed(room_id: String, room_title: String)

const MOVE_SPEED: float = 112.0
const INTERACT_RANGE: float = 42.0
const MIN_X: float = 34.0
const MAX_X: float = 606.0

var current_room_id: String = "apt_8_exterior"
var player_x: float = 180.0
var floor_y: float = 286.0
var facing: int = 1
var walk_phase: float = 0.0
var is_moving: bool = false
var input_locked: bool = false
var active_interactable: Dictionary = {}

var _time: float = 0.0
var _rain_drops: Array[Vector2] = []
var _fade_alpha: float = 0.0
var _fade_target: float = 0.0
var _pending_room: String = ""
var _pending_x: float = 110.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in range(56):
		_rain_drops.append(Vector2(float((i * 73) % 640), float((i * 41) % 300)))
	enter_room("apt_8_exterior", 180.0, true)


func enter_room(room_id: String, spawn_x: float = -1.0, instant: bool = false) -> void:
	if not PrototypeWorldData.ROOMS.has(room_id):
		return
	if instant:
		_apply_room(room_id, spawn_x)
		_fade_alpha = 0.0
		_fade_target = 0.0
		return
	_pending_room = room_id
	_pending_x = spawn_x
	_fade_target = 1.0


func _apply_room(room_id: String, spawn_x: float) -> void:
	current_room_id = room_id
	GameState.current_location_id = room_id
	var room: Dictionary = PrototypeWorldData.ROOMS[room_id]
	floor_y = float(room.get("floor_y", 286))
	if spawn_x >= 0.0:
		player_x = clampf(spawn_x, MIN_X, MAX_X)
	else:
		var sp: Vector2 = room.get("spawn", Vector2(120, floor_y))
		player_x = clampf(sp.x, MIN_X, MAX_X)
	_refresh_active_interactable()
	room_changed.emit(current_room_id, str(room.get("title", room_id)))
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta

	# Smooth fade transition between rooms
	if _fade_target > _fade_alpha:
		_fade_alpha = minf(_fade_alpha + delta * 5.0, 1.0)
		if _fade_alpha >= 1.0 and _pending_room != "":
			_apply_room(_pending_room, _pending_x)
			_pending_room = ""
			_fade_target = 0.0
	elif _fade_alpha > _fade_target:
		_fade_alpha = maxf(_fade_alpha - delta * 4.5, 0.0)

	# Rain animation for outdoor themes
	var room: Dictionary = PrototypeWorldData.ROOMS[current_room_id]
	var theme: String = str(room.get("theme", "hallway"))
	if theme == "exterior" or theme == "rooftop":
		for i in range(_rain_drops.size()):
			var drop: Vector2 = _rain_drops[i]
			drop.x -= delta * 28.0
			drop.y += delta * 210.0
			if drop.y > floor_y + 20.0 or drop.x < -10.0:
				drop.x = float((int(drop.x) + 650 + i * 17) % 660)
				drop.y = -float((i * 11) % 30)
			_rain_drops[i] = drop

	# Movement & interaction
	is_moving = false
	if not input_locked and _fade_alpha < 0.4:
		var dir: float = Input.get_axis("move_left", "move_right")
		if absf(dir) > 0.05:
			is_moving = true
			facing = 1 if dir > 0.0 else -1
			player_x = clampf(player_x + dir * MOVE_SPEED * delta, MIN_X, MAX_X)
			walk_phase += delta * 10.0
		else:
			walk_phase = 0.0

		_refresh_active_interactable()

		if Input.is_action_just_pressed("interact") and not active_interactable.is_empty():
			interact_requested.emit(active_interactable)

	queue_redraw()


func _refresh_active_interactable() -> void:
	var room: Dictionary = PrototypeWorldData.ROOMS[current_room_id]
	var items: Array = room.get("interactables", [])
	var best: Dictionary = {}
	var best_dist: float = INTERACT_RANGE
	for entry in items:
		if not (entry is Dictionary):
			continue
		var ix: float = float(entry.get("x", 0.0))
		var half_w: float = float(entry.get("w", 32.0)) * 0.5
		var dist: float = maxf(0.0, absf(player_x - ix) - half_w * 0.45)
		if dist < best_dist:
			best_dist = dist
			best = entry
	active_interactable = best


func _draw() -> void:
	var room: Dictionary = PrototypeWorldData.ROOMS[current_room_id]
	var theme: String = str(room.get("theme", "hallway"))

	match theme:
		"exterior":
			_draw_exterior()
		"hallway":
			_draw_hallway(room)
		"apartment":
			_draw_mc_apartment()
		"rooftop":
			_draw_rooftop()
		"basement":
			_draw_basement()

	_draw_interactables(room)
	_draw_player()
	_draw_prompt()

	if _fade_alpha > 0.01:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.04, 0.04, 0.06, _fade_alpha))


func _draw_exterior() -> void:
	# Night indigo sky
	draw_rect(Rect2(0, 0, 640, 290), Color("#131426"))
	draw_rect(Rect2(0, 0, 640, 96), Color("#0f1020"))
	# Distant Pinehollow buildings
	draw_rect(Rect2(0, 128, 120, 160), Color("#1a1c30"))
	draw_rect(Rect2(470, 112, 170, 176), Color("#181a2c"))
	# Distant pine silhouettes
	for px in [18, 42, 66, 515, 552, 588, 616]:
		draw_rect(Rect2(px, 162, 14, 124), Color("#141928"))
	# Faint town windows in distance
	for wx in [24, 58, 502, 536, 574, 604]:
		draw_rect(Rect2(wx, 146, 6, 8), Color("#6b593c", 0.55))

	# Apt. 8 facade — directly meets the sidewalk (no garden/courtyard)
	draw_rect(Rect2(132, 34, 326, 252), Color("#2c2531"))
	draw_rect(Rect2(126, 28, 338, 10), Color("#3f3542"))
	# Subtle brick horizontal bands
	for by in range(44, 284, 12):
		draw_line(Vector2(132, by), Vector2(458, by), Color("#231d27", 0.65), 1.0)

	# Upper resident windows (warm amber glow vs quiet unlit rooms)
	var win_cols: Array[int] = [174, 260, 348]
	var win_rows: Array[int] = [66, 124, 182]
	var lit_mask: Array[bool] = [true, false, true, false, true, true, true, false, false]
	var idx: int = 0
	for wy in win_rows:
		for wx in win_cols:
			draw_rect(Rect2(wx - 2, wy - 2, 36, 36), Color("#1e1822"))
			if lit_mask[idx]:
				draw_rect(Rect2(wx, wy, 32, 32), Color("#b98448", 0.85))
				draw_rect(Rect2(wx + 2, wy + 2, 28, 28), Color("#d9a962", 0.72))
			else:
				draw_rect(Rect2(wx, wy, 32, 32), Color("#191d30"))
			draw_rect(Rect2(wx + 15, wy, 2, 32), Color("#2c2531"))
			draw_rect(Rect2(wx, wy + 15, 32, 2), Color("#2c2531"))
			idx += 1

	# Simple street-level entrance directly onto sidewalk
	draw_rect(Rect2(246, 224, 48, 62), Color("#1a151d"))
	draw_rect(Rect2(252, 230, 36, 56), Color("#594034"))
	draw_rect(Rect2(258, 238, 24, 18), Color("#d8a45c", 0.72))
	draw_rect(Rect2(280, 260, 4, 4), Color("#c9b078"))
	# Small awning & sign "APT. 8"
	draw_rect(Rect2(236, 212, 68, 8), Color("#463846"))
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(252, 206), "APT. 8", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e8c88a"))

	# Entry lamp warm light pool
	draw_rect(Rect2(264, 219, 12, 4), Color("#ffd685"))
	draw_rect(Rect2(218, 224, 104, 62), Color("#f2ba66", 0.08))

	# Sidewalk & wet street
	draw_rect(Rect2(0, 286, 640, 26), Color("#302f3d"))
	draw_line(Vector2(0, 286), Vector2(640, 286), Color("#4f4c60"), 2.0)
	for sx in range(0, 640, 48):
		draw_line(Vector2(sx, 286), Vector2(sx - 10, 312), Color("#22212e"), 1.0)
	draw_rect(Rect2(0, 312, 640, 48), Color("#1d1e2b"))
	# Wet sprinkler sheen reflecting amber entrance
	draw_rect(Rect2(228, 290, 84, 18), Color("#d9a962", 0.14))
	draw_rect(Rect2(246, 318, 52, 10), Color("#d9a962", 0.09))

	# Communal garbage bins row
	for bx in [62, 82, 102]:
		draw_rect(Rect2(bx, 256, 16, 30), Color("#2b3634"))
		draw_rect(Rect2(bx - 1, 252, 18, 5), Color("#3f4f4b"))
		draw_rect(Rect2(bx + 2, 262, 12, 2), Color("#1e2624"))

	# Empty parking spot (caretaker's car was towed)
	draw_line(Vector2(476, 308), Vector2(568, 308), Color("#7d788c", 0.55), 2.0)
	draw_rect(Rect2(490, 316, 60, 14), Color("#151621", 0.7))
	draw_line(Vector2(486, 322), Vector2(552, 322), Color("#636073", 0.45), 1.0)

	# Rain streaks
	for drop in _rain_drops:
		draw_line(drop, drop + Vector2(-3, 12), Color("#8ea6c9", 0.28), 1.0)


func _draw_hallway(room: Dictionary) -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("#1e1923"))
	# Ceiling & warm plaster wall
	draw_rect(Rect2(0, 0, 640, 58), Color("#16121b"))
	draw_rect(Rect2(0, 58, 640, 178), Color("#3b2f35"))
	# Wainscoting lower wall
	draw_rect(Rect2(0, 236, 640, 50), Color("#2a2026"))
	draw_line(Vector2(0, 236), Vector2(640, 236), Color("#594443"), 2.0)
	# Floorboards / runner carpet
	draw_rect(Rect2(0, 286, 640, 74), Color("#241b20"))
	draw_rect(Rect2(0, 294, 640, 22), Color("#4a2d34", 0.65))
	draw_line(Vector2(0, 286), Vector2(640, 286), Color("#5c4445"), 2.0)

	# Flickering warm ceiling sconces
	var flicker: float = 0.92 + 0.08 * sin(_time * 7.5)
	for lx in [176, 320, 464]:
		draw_rect(Rect2(lx - 10, 58, 20, 6), Color("#ffd68c", flicker))
		draw_rect(Rect2(lx - 58, 64, 116, 222), Color("#f2bc6b", 0.075 * flicker))

	# Small floor title plaque
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(24, 42), str(room.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#cdbba8"))


func _draw_mc_apartment() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("#191520"))
	draw_rect(Rect2(0, 52, 640, 234), Color("#2e2630"))
	draw_rect(Rect2(0, 286, 640, 74), Color("#231c21"))
	draw_line(Vector2(0, 286), Vector2(640, 286), Color("#4f3e42"), 2.0)

	# Rainy window
	draw_rect(Rect2(346, 108, 72, 92), Color("#121526"))
	draw_rect(Rect2(342, 104, 80, 100), Color("#4a3a3d"), false, 3.0)
	draw_line(Vector2(382, 108), Vector2(382, 200), Color("#4a3a3d"), 2.0)
	draw_line(Vector2(346, 154), Vector2(418, 154), Color("#4a3a3d"), 2.0)

	# Kitchen counter & stove (site of the cooking accident)
	draw_rect(Rect2(218, 240, 96, 46), Color("#3c353d"))
	draw_rect(Rect2(216, 236, 100, 6), Color("#635963"))
	draw_rect(Rect2(244, 244, 42, 34), Color("#221e25"))
	# Faint char mark above stove
	draw_rect(Rect2(246, 204, 38, 22), Color("#141117", 0.45))

	# Desk & warm lamp
	draw_rect(Rect2(432, 244, 72, 42), Color("#4d352a"))
	draw_rect(Rect2(428, 240, 80, 6), Color("#704e3b"))
	draw_rect(Rect2(486, 220, 12, 20), Color("#c2a878"))
	draw_rect(Rect2(478, 214, 28, 8), Color("#ffd27f"))
	draw_rect(Rect2(442, 220, 88, 66), Color("#f2bc6b", 0.12))


func _draw_rooftop() -> void:
	draw_rect(Rect2(0, 0, 640, 290), Color("#0f1224"))
	# Distant Pinehollow glow along horizon
	for i in range(0, 640, 28):
		var bh: int = 34 + ((i * 19) % 52)
		draw_rect(Rect2(i, 232 - bh, 24, bh + 54), Color("#181c30"))
		if (i / 28) % 2 == 0:
			draw_rect(Rect2(i + 6, 242 - bh, 4, 4), Color("#c99d5d", 0.55))

	# Low concrete parapet wall
	draw_rect(Rect2(0, 238, 640, 48), Color("#2a2936"))
	draw_rect(Rect2(0, 234, 640, 6), Color("#454354"))
	draw_rect(Rect2(0, 286, 640, 74), Color("#1f1e29"))
	# Neglected vents & railing
	draw_rect(Rect2(236, 250, 38, 36), Color("#353445"))
	draw_rect(Rect2(242, 256, 26, 4), Color("#1a1924"))
	draw_rect(Rect2(242, 264, 26, 4), Color("#1a1924"))

	for drop in _rain_drops:
		draw_line(drop, drop + Vector2(-3, 12), Color("#8ea6c9", 0.22), 1.0)


func _draw_basement() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("#14171d"))
	draw_rect(Rect2(0, 56, 640, 230), Color("#252a33"))
	# Concrete slab lines
	for bx in range(0, 640, 80):
		draw_line(Vector2(bx, 56), Vector2(bx, 286), Color("#1d2129"), 1.0)
	# Overhead pipes
	draw_rect(Rect2(0, 92, 640, 8), Color("#3a414c"))
	draw_rect(Rect2(0, 112, 640, 6), Color("#2f3640"))
	# Cool fluorescent light pool
	draw_rect(Rect2(280, 56, 80, 6), Color("#b9d4d4", 0.85))
	draw_rect(Rect2(210, 62, 220, 224), Color("#98bebe", 0.06))
	# Boiler tank (big iron cylinder)
	draw_rect(Rect2(308, 124, 96, 162), Color("#373f47"))
	draw_rect(Rect2(316, 132, 80, 146), Color("#464f59"))
	draw_rect(Rect2(334, 168, 22, 22), Color("#1d2228"))
	draw_rect(Rect2(342, 174, 8, 8), Color("#a86448"))
	# Noticeably scrubbed clean floor
	draw_rect(Rect2(0, 286, 640, 74), Color("#2d333b"))
	draw_rect(Rect2(240, 288, 280, 32), Color("#80949e", 0.10))
	draw_line(Vector2(0, 286), Vector2(640, 286), Color("#56606b"), 2.0)


func _draw_interactables(room: Dictionary) -> void:
	var font: Font = ThemeDB.fallback_font
	for entry in room.get("interactables", []):
		if not (entry is Dictionary):
			continue
		var ix: float = float(entry.get("x", 0.0))
		var t: String = str(entry.get("type", "inspect"))
		var is_active: bool = active_interactable.get("id", "") == entry.get("id", "")

		if t == "door" or t == "resident_door":
			var accent := Color("#7a5c4a")
			if t == "resident_door":
				var cid: String = str(entry.get("character_id", ""))
				accent = PrototypeWorldData.RESIDENT_ACCENT.get(cid, accent)
			draw_rect(Rect2(ix - 22, floor_y - 76, 44, 76), Color("#1c1518"))
			draw_rect(Rect2(ix - 18, floor_y - 72, 36, 72), Color("#45312c"))
			draw_rect(Rect2(ix - 18, floor_y - 72, 36, 6), accent)
			draw_rect(Rect2(ix + 10, floor_y - 38, 4, 4), Color("#d9be82"))
			if is_active:
				draw_rect(Rect2(ix - 22, floor_y - 76, 44, 76), Color("#ffd685", 0.45), false, 2.0)
			var short_lbl: String = str(entry.get("label", "")).replace(" [temp slot]", "")
			draw_string(font, Vector2(ix - 22, floor_y - 82), short_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#dfd2c0"))

		elif t == "stairs":
			draw_rect(Rect2(ix - 24, floor_y - 74, 48, 74), Color("#151117"))
			for step in range(5):
				draw_rect(Rect2(ix - 20 + step * 4, floor_y - 12 - step * 11, 24, 6), Color("#4d4349"))
			if is_active:
				draw_rect(Rect2(ix - 24, floor_y - 74, 48, 74), Color("#ffd685", 0.45), false, 2.0)

		elif t == "npc":
			_draw_npc(ix, floor_y, entry.get("color", Color("#6a6d7d")))

		elif t == "inspect" and is_active:
			draw_rect(Rect2(ix - 26, floor_y - 46, 52, 46), Color("#ffd685", 0.25), false, 1.0)


func _draw_npc(x: float, fy: float, coat_color: Color) -> void:
	draw_rect(Rect2(x - 8, fy - 4, 16, 5), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(x - 7, fy - 34, 14, 24), coat_color)
	draw_rect(Rect2(x - 5, fy - 46, 10, 12), Color("#e6c5a8"))
	draw_rect(Rect2(x - 7, fy - 50, 14, 5), Color("#2b2936"))
	draw_rect(Rect2(x - 5, fy - 10, 4, 10), Color("#262430"))
	draw_rect(Rect2(x + 1, fy - 10, 4, 10), Color("#262430"))


func _draw_player() -> void:
	var bob: float = -absf(sin(walk_phase)) * 2.0 if is_moving else 0.0
	var leg_shift: float = sin(walk_phase) * 3.0 if is_moving else 0.0
	var px: float = roundf(player_x)
	var py: float = roundf(floor_y + bob)

	# Ground shadow
	draw_rect(Rect2(px - 8, floor_y - 2, 16, 4), Color(0, 0, 0, 0.4))
	# Legs
	draw_rect(Rect2(px - 5 + leg_shift, py - 10, 4, 10), Color("#212433"))
	draw_rect(Rect2(px + 1 - leg_shift, py - 10, 4, 10), Color("#212433"))
	# Cozy jacket & scarf
	draw_rect(Rect2(px - 7, py - 32, 14, 22), Color("#3d4f63"))
	draw_rect(Rect2(px - 7, py - 34, 14, 5), Color("#c96b57"))
	# Head & hair
	draw_rect(Rect2(px - 5, py - 45, 10, 11), Color("#edd0b4"))
	draw_rect(Rect2(px - 6, py - 48, 12, 6), Color("#2a2229"))
	var eye_x: float = px + (2.0 if facing > 0 else -4.0)
	draw_rect(Rect2(eye_x, py - 40, 2, 2), Color("#1d1924"))


func _draw_prompt() -> void:
	if active_interactable.is_empty() or input_locked:
		return
	var font: Font = ThemeDB.fallback_font
	var ix: float = float(active_interactable.get("x", player_x))
	var label: String = "[E] " + str(active_interactable.get("label", "Interact"))
	var box_w: float = float(label.length()) * 6.0 + 16.0
	var bx: float = clampf(ix - box_w * 0.5, 8.0, 632.0 - box_w)
	var by: float = floor_y - 108.0 + sin(_time * 4.5) * 1.5
	draw_rect(Rect2(bx, by, box_w, 18), Color(0.08, 0.07, 0.12, 0.92))
	draw_rect(Rect2(bx, by, box_w, 18), Color("#d9a962", 0.8), false, 1.0)
	draw_string(font, Vector2(bx + 8, by + 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#f7ecd8"))
