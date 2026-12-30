extends Node2D
## 2.5D Isometric Diorama Cutaway Renderer & Player Controller.
## Uses a 2:1 isometric projection on a dark void with cutaway back walls,
## low front borders, thick floor slabs, warm-vs-noir lighting, and depth sorting.

signal interact_requested(item: Dictionary)
signal room_changed(room_id: String, room_title: String)

const ISO_HALF_W: float = 28.0
const ISO_HALF_H: float = 14.0
const MOVE_SPEED: float = 3.2
const INTERACT_RANGE: float = 1.45
const WALL_HEIGHT: float = 78.0
const SLAB_HEIGHT: float = 14.0

var current_room_id: String = "apt_8_exterior"
var player_pos: Vector2 = Vector2(4.2, 4.4)
var facing: Vector2 = Vector2(0.0, 1.0)
var walk_phase: float = 0.0
var is_moving: bool = false
var input_locked: bool = false
var active_interactable: Dictionary = {}

var _origin: Vector2 = Vector2(320.0, 128.0)
var _time: float = 0.0
var _rain_drops: Array[Vector2] = []
var _fade_alpha: float = 0.0
var _fade_target: float = 0.0
var _pending_room: String = ""
var _pending_pos: Vector2 = Vector2(-1.0, -1.0)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in range(44):
		_rain_drops.append(Vector2(float((i * 73) % 640), float((i * 41) % 360)))
	enter_room("apt_8_exterior", Vector2(4.2, 4.4), true)


func enter_room(room_id: String, spawn_pos: Vector2 = Vector2(-1.0, -1.0), instant: bool = false) -> void:
	if not PrototypeWorldData.ROOMS.has(room_id):
		return
	if instant:
		_apply_room(room_id, spawn_pos)
		_fade_alpha = 0.0
		_fade_target = 0.0
		return
	_pending_room = room_id
	_pending_pos = spawn_pos
	_fade_target = 1.0


func _apply_room(room_id: String, spawn_pos: Vector2) -> void:
	current_room_id = room_id
	GameState.current_location_id = room_id
	var room: Dictionary = PrototypeWorldData.ROOMS[room_id]
	var size_u: float = float(room.get("size_u", 7.0))
	var size_v: float = float(room.get("size_v", 5.0))

	# Center the isometric diamond nicely inside the 640x360 viewport
	var center_offset_x: float = (size_u - size_v) * ISO_HALF_W * 0.5
	var total_h: float = (size_u + size_v) * ISO_HALF_H
	_origin = Vector2(
		320.0 - center_offset_x,
		198.0 - total_h * 0.5 + 16.0
	)

	var target: Vector2 = spawn_pos
	if target.x < 0.0 or target.y < 0.0:
		target = room.get("spawn", Vector2(1.5, 2.0))
	player_pos = Vector2(
		clampf(target.x, 0.55, size_u - 0.55),
		clampf(target.y, 0.55, size_v - 0.55)
	)

	_refresh_active_interactable()
	room_changed.emit(current_room_id, str(room.get("title", room_id)))
	queue_redraw()


func iso_to_screen(u: float, v: float, z: float = 0.0) -> Vector2:
	return Vector2(
		_origin.x + (u - v) * ISO_HALF_W,
		_origin.y + (u + v) * ISO_HALF_H - z
	)


func _process(delta: float) -> void:
	_time += delta

	if _fade_target > _fade_alpha:
		_fade_alpha = minf(_fade_alpha + delta * 5.0, 1.0)
		if _fade_alpha >= 1.0 and _pending_room != "":
			_apply_room(_pending_room, _pending_pos)
			_pending_room = ""
			_fade_target = 0.0
	elif _fade_alpha > _fade_target:
		_fade_alpha = maxf(_fade_alpha - delta * 4.5, 0.0)

	var room: Dictionary = PrototypeWorldData.ROOMS[current_room_id]
	var theme: String = str(room.get("theme", "hallway"))
	if theme == "exterior" or theme == "rooftop":
		for i in range(_rain_drops.size()):
			var drop: Vector2 = _rain_drops[i]
			drop.x -= delta * 36.0
			drop.y += delta * 220.0
			if drop.y > 370.0 or drop.x < -10.0:
				drop.x = float((int(drop.x) + 650 + i * 19) % 660)
				drop.y = -float((i * 13) % 32)
			_rain_drops[i] = drop

	is_moving = false
	if not input_locked and _fade_alpha < 0.4:
		var sx: float = Input.get_axis("move_left", "move_right")
		var sy: float = Input.get_axis("move_up", "move_down")
		if absf(sx) > 0.05 or absf(sy) > 0.05:
			is_moving = true
			# Map screen axes (sx, sy) into isometric floor (du, dv)
			var move_iso := Vector2(sx * 0.5 + sy, -sx * 0.5 + sy).normalized()
			facing = move_iso
			var step: Vector2 = move_iso * MOVE_SPEED * delta
			_try_move(step, room)
			walk_phase += delta * 11.0
		else:
			walk_phase = 0.0

		_refresh_active_interactable()

		if Input.is_action_just_pressed("interact") and not active_interactable.is_empty():
			interact_requested.emit(active_interactable)

	queue_redraw()


func _try_move(step: Vector2, room: Dictionary) -> void:
	var size_u: float = float(room.get("size_u", 7.0))
	var size_v: float = float(room.get("size_v", 5.0))

	var cand_u := Vector2(clampf(player_pos.x + step.x, 0.5, size_u - 0.5), player_pos.y)
	if not _collides_with_props(cand_u, room):
		player_pos.x = cand_u.x

	var cand_v := Vector2(player_pos.x, clampf(player_pos.y + step.y, 0.5, size_v - 0.5))
	if not _collides_with_props(cand_v, room):
		player_pos.y = cand_v.y


func _collides_with_props(pos: Vector2, room: Dictionary) -> bool:
	for entry in room.get("interactables", []):
		if not (entry is Dictionary):
			continue
		var id_str: String = str(entry.get("id", ""))
		if id_str == "empty_parking_spot" or id_str == "boiler_floor" or id_str == "roof_ledge":
			continue
		var t: String = str(entry.get("type", ""))
		if t == "door" or t == "resident_door" or t == "stairs":
			continue
		var p: Vector2 = entry.get("pos", Vector2.ZERO)
		var fp: Vector2 = entry.get("footprint", Vector2(0.55, 0.55))
		if absf(pos.x - p.x) < fp.x * 0.45 + 0.24 and absf(pos.y - p.y) < fp.y * 0.45 + 0.24:
			return true
	return false


func _refresh_active_interactable() -> void:
	var room: Dictionary = PrototypeWorldData.ROOMS[current_room_id]
	var best: Dictionary = {}
	var best_dist: float = INTERACT_RANGE
	for entry in room.get("interactables", []):
		if not (entry is Dictionary):
			continue
		if str(entry.get("type", "")) == "prop":
			continue
		var p: Vector2 = entry.get("pos", Vector2.ZERO)
		var dist: float = player_pos.distance_to(p)
		if dist < best_dist:
			best_dist = dist
			best = entry
	active_interactable = best


func _draw() -> void:
	var room: Dictionary = PrototypeWorldData.ROOMS[current_room_id]
	var theme: String = str(room.get("theme", "hallway"))
	var su: float = float(room.get("size_u", 7.0))
	var sv: float = float(room.get("size_v", 5.0))

	# Clean dark diorama backdrop (like reference image)
	draw_rect(Rect2(0, 0, 640, 360), Color("#191c22"))
	# Subtle radial vignette glow behind diorama
	var center_pt := iso_to_screen(su * 0.5, sv * 0.5, 16.0)
	draw_circle(center_pt, 190.0, Color("#212631", 0.45))

	# Drop shadow under the floating 2.5D diorama slab
	var shadow_poly := PackedVector2Array([
		iso_to_screen(0.0, 0.0, -SLAB_HEIGHT - 8.0),
		iso_to_screen(su, 0.0, -SLAB_HEIGHT - 8.0),
		iso_to_screen(su, sv, -SLAB_HEIGHT - 8.0),
		iso_to_screen(0.0, sv, -SLAB_HEIGHT - 8.0),
	])
	draw_colored_polygon(shadow_poly, Color(0.03, 0.04, 0.06, 0.65))

	_draw_floor_and_slab(su, sv, theme)
	_draw_back_walls(su, sv, theme, room)
	_draw_depth_sorted_entities(room, theme)
	_draw_front_cutaway_borders(su, sv, theme, room)
	_draw_lighting_and_weather(su, sv, theme)
	_draw_prompt()

	if _fade_alpha > 0.01:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.04, 0.04, 0.06, _fade_alpha))


func _draw_floor_and_slab(su: float, sv: float, theme: String) -> void:
	var floor_col := Color("#543d2d")
	var line_col := Color("#3d2b1f")
	var slab_left := Color("#3a3742")
	var slab_right := Color("#2a2730")

	match theme:
		"exterior":
			floor_col = Color("#363544")
			line_col = Color("#282734")
			slab_left = Color("#2d2c38")
			slab_right = Color("#201f29")
		"hallway":
			floor_col = Color("#4a3329")
			line_col = Color("#36241d")
		"apartment":
			floor_col = Color("#5c4230")
			line_col = Color("#453022")
		"rooftop":
			floor_col = Color("#323240")
			line_col = Color("#262632")
		"basement":
			floor_col = Color("#353c45")
			line_col = Color("#282e36")
			slab_left = Color("#2d333b")
			slab_right = Color("#22262d")

	# Thick diorama base slab (front-left & front-right faces)
	var p_bl := iso_to_screen(0.0, sv, 0.0)
	var p_br := iso_to_screen(su, sv, 0.0)
	var p_tr := iso_to_screen(su, 0.0, 0.0)
	var p_tl := iso_to_screen(0.0, 0.0, 0.0)

	draw_colored_polygon(PackedVector2Array([
		p_bl, p_br,
		p_br + Vector2(0, SLAB_HEIGHT),
		p_bl + Vector2(0, SLAB_HEIGHT),
	]), slab_left)
	draw_colored_polygon(PackedVector2Array([
		p_br, p_tr,
		p_tr + Vector2(0, SLAB_HEIGHT),
		p_br + Vector2(0, SLAB_HEIGHT),
	]), slab_right)

	# Stone/brick joints on base slab
	for i in range(1, int(su)):
		var a := iso_to_screen(float(i), sv, 0.0)
		draw_line(a, a + Vector2(0, SLAB_HEIGHT), Color(0.08, 0.08, 0.11, 0.45), 1.0)
	for j in range(1, int(sv)):
		var b := iso_to_screen(su, float(j), 0.0)
		draw_line(b, b + Vector2(0, SLAB_HEIGHT), Color(0.08, 0.08, 0.11, 0.45), 1.0)

	# Main isometric floor diamond
	draw_colored_polygon(PackedVector2Array([p_tl, p_tr, p_br, p_bl]), floor_col)

	# Floor planks / tile grid
	for u_idx in range(1, int(su) + 1):
		var u := float(u_idx)
		if u < su:
			draw_line(iso_to_screen(u, 0.0), iso_to_screen(u, sv), line_col, 1.0)
	for v_idx in range(1, int(sv) + 1):
		var v := float(v_idx)
		if v < sv:
			draw_line(iso_to_screen(0.0, v), iso_to_screen(su, v), line_col, 1.0)

	# Special floor details per theme
	if theme == "hallway":
		# Cozy hallway runner rug
		draw_colored_polygon(PackedVector2Array([
			iso_to_screen(0.8, sv * 0.34, 0.5),
			iso_to_screen(su - 0.8, sv * 0.34, 0.5),
			iso_to_screen(su - 0.8, sv * 0.66, 0.5),
			iso_to_screen(0.8, sv * 0.66, 0.5),
		]), Color("#632f37", 0.8))
	elif theme == "exterior":
		# Wet street strip along front-right edge
		draw_colored_polygon(PackedVector2Array([
			iso_to_screen(0.0, sv - 1.6, 0.3),
			iso_to_screen(su, sv - 1.6, 0.3),
			iso_to_screen(su, sv, 0.3),
			iso_to_screen(0.0, sv, 0.3),
		]), Color("#232533"))
		# Painted parking spot lines
		draw_polyline(PackedVector2Array([
			iso_to_screen(5.9, 5.4, 0.6),
			iso_to_screen(5.9, 3.8, 0.6),
			iso_to_screen(7.8, 3.8, 0.6),
			iso_to_screen(7.8, 5.4, 0.6),
		]), Color("#8a8499", 0.55), 1.5)
	elif theme == "basement":
		# Scrubbed clean highlight near boiler floor
		draw_colored_polygon(PackedVector2Array([
			iso_to_screen(2.8, 3.1, 0.4),
			iso_to_screen(4.9, 3.1, 0.4),
			iso_to_screen(4.9, 4.7, 0.4),
			iso_to_screen(2.8, 4.7, 0.4),
		]), Color("#7f99a6", 0.14))


func _draw_back_walls(su: float, sv: float, theme: String, room: Dictionary) -> void:
	if theme == "rooftop":
		# Rooftop has a low concrete parapet instead of tall walls
		_draw_wall_segment(Vector2(0, 0), Vector2(su, 0), 22.0, Color("#3a394a"), Color("#515066"))
		_draw_wall_segment(Vector2(0, 0), Vector2(0, sv), 22.0, Color("#2f2e3d"), Color("#48475c"))
		_draw_wall_items_on_back_walls(room, theme)
		return

	var wall_l := Color("#45353c")
	var wall_r := Color("#382b32")
	var trim := Color("#61494a")

	match theme:
		"exterior":
			wall_l = Color("#3b2f3b") # Brick Apt. 8 front facade
			wall_r = Color("#2c242e")
			trim = Color("#54434c")
		"apartment":
			wall_l = Color("#4d3b38")
			wall_r = Color("#3d2f2e")
			trim = Color("#6b5145")
		"basement":
			wall_l = Color("#2b323b")
			wall_r = Color("#222830")
			trim = Color("#48525e")

	# Back-right wall (u = 0, v: 0..sv) & Back-left wall (v = 0, u: 0..su)
	_draw_wall_segment(Vector2(0, 0), Vector2(0, sv), WALL_HEIGHT, wall_r, trim)
	_draw_wall_segment(Vector2(0, 0), Vector2(su, 0), WALL_HEIGHT, wall_l, trim)

	# Brick / wood horizontal courses
	for h in range(14, int(WALL_HEIGHT), 14):
		draw_line(iso_to_screen(0.0, 0.0, float(h)), iso_to_screen(su, 0.0, float(h)), Color(0, 0, 0, 0.16), 1.0)
		draw_line(iso_to_screen(0.0, 0.0, float(h)), iso_to_screen(0.0, sv, float(h)), Color(0, 0, 0, 0.16), 1.0)

	# Windows on back walls (cozy rain outside!)
	if theme == "apartment":
		_draw_wall_window_u(3.8, 28.0, 44.0)
	elif theme == "exterior":
		_draw_wall_window_u(2.1, 26.0, 44.0)
		_draw_wall_window_u(6.0, 26.0, 44.0)

	_draw_wall_items_on_back_walls(room, theme)


func _draw_wall_segment(a: Vector2, b: Vector2, h: float, col: Color, top_col: Color) -> void:
	var p0 := iso_to_screen(a.x, a.y, 0.0)
	var p1 := iso_to_screen(b.x, b.y, 0.0)
	var p2 := iso_to_screen(b.x, b.y, h)
	var p3 := iso_to_screen(a.x, a.y, h)
	draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), col)
	draw_line(p3, p2, top_col, 3.0)


func _draw_wall_window_u(u_center: float, z_bot: float, z_top: float) -> void:
	var w := 0.55
	var pts := PackedVector2Array([
		iso_to_screen(u_center - w, 0.0, z_bot),
		iso_to_screen(u_center + w, 0.0, z_bot),
		iso_to_screen(u_center + w, 0.0, z_top),
		iso_to_screen(u_center - w, 0.0, z_top),
	])
	draw_colored_polygon(pts, Color("#172038"))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#7a5c49"), 2.0)
	draw_line(iso_to_screen(u_center, 0.0, z_bot), iso_to_screen(u_center, 0.0, z_top), Color("#7a5c49"), 1.5)


func _draw_wall_items_on_back_walls(room: Dictionary, _theme: String) -> void:
	var font: Font = ThemeDB.fallback_font
	for entry in room.get("interactables", []):
		if not (entry is Dictionary):
			continue
		var t: String = str(entry.get("type", ""))
		if t != "door" and t != "resident_door" and t != "stairs":
			continue
		var wall: String = str(entry.get("wall", "back_left"))
		if wall == "front_right":
			continue
		var p: Vector2 = entry.get("pos", Vector2.ZERO)
		var is_active: bool = active_interactable.get("id", "") == entry.get("id", "")
		var accent := Color("#8a684e")
		if t == "resident_door":
			accent = PrototypeWorldData.RESIDENT_ACCENT.get(str(entry.get("character_id", "")), accent)

		if wall == "back_left":
			var pts := PackedVector2Array([
				iso_to_screen(p.x - 0.42, 0.0, 0.0),
				iso_to_screen(p.x + 0.42, 0.0, 0.0),
				iso_to_screen(p.x + 0.42, 0.0, 52.0),
				iso_to_screen(p.x - 0.42, 0.0, 52.0),
			])
			draw_colored_polygon(pts, Color("#241b1e") if t == "stairs" else Color("#573c32"))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), accent, 2.0)
			if is_active:
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#ffd685"), 2.5)
			var lbl: String = str(entry.get("label", "")).replace(" [temp slot]", "")
			var lp := iso_to_screen(p.x - 0.4, 0.0, 58.0)
			draw_string(font, lp, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#eddcc6"))
		elif wall == "back_right":
			var pts_r := PackedVector2Array([
				iso_to_screen(0.0, p.y - 0.42, 0.0),
				iso_to_screen(0.0, p.y + 0.42, 0.0),
				iso_to_screen(0.0, p.y + 0.42, 52.0),
				iso_to_screen(0.0, p.y - 0.42, 52.0),
			])
			draw_colored_polygon(pts_r, Color("#241b1e") if t == "stairs" else Color("#4a332b"))
			draw_polyline(PackedVector2Array([pts_r[0], pts_r[1], pts_r[2], pts_r[3], pts_r[0]]), accent, 2.0)
			if is_active:
				draw_polyline(PackedVector2Array([pts_r[0], pts_r[1], pts_r[2], pts_r[3], pts_r[0]]), Color("#ffd685"), 2.5)


func _draw_front_cutaway_borders(su: float, sv: float, theme: String, room: Dictionary) -> void:
	var ledge_h := 10.0 if theme != "exterior" else 4.0
	var col_l := Color("#4f3d3f") if theme != "basement" else Color("#343c47")
	var col_r := Color("#3d2f32") if theme != "basement" else Color("#2a313b")
	if theme == "exterior":
		col_l = Color("#464557")
		col_r = Color("#353445")
	_draw_wall_segment(Vector2(0.0, sv), Vector2(su, sv), ledge_h, col_l, col_l.lightened(0.2))
	_draw_wall_segment(Vector2(su, 0.0), Vector2(su, sv), ledge_h, col_r, col_r.lightened(0.2))

	# Front-right stairs marker (e.g. Stairs: 2F / 3F / 4F / Rooftop)
	var font: Font = ThemeDB.fallback_font
	for entry in room.get("interactables", []):
		if not (entry is Dictionary):
			continue
		if str(entry.get("wall", "")) == "front_right":
			var p: Vector2 = entry.get("pos", Vector2.ZERO)
			var is_active: bool = active_interactable.get("id", "") == entry.get("id", "")
			_draw_iso_box(p.x - 0.1, p.y, 0.55, 0.9, 14.0, Color("#5c4d4d"), Color("#473b3b"), Color("#786560"))
			var lp := iso_to_screen(p.x, p.y, 24.0)
			var col := Color("#ffd685") if is_active else Color("#eddcc6")
			draw_string(font, lp + Vector2(-24, 0), str(entry.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, col)


func _draw_depth_sorted_entities(room: Dictionary, _theme: String) -> void:
	var draw_list: Array = []

	for entry in room.get("interactables", []):
		if not (entry is Dictionary):
			continue
		var t: String = str(entry.get("type", ""))
		if t == "door" or t == "resident_door" or t == "stairs":
			continue
		var p: Vector2 = entry.get("pos", Vector2.ZERO)
		draw_list.append({
			"depth": p.x + p.y,
			"kind": "interactable",
			"data": entry,
		})

	draw_list.append({
		"depth": player_pos.x + player_pos.y,
		"kind": "player",
	})

	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["depth"]) < float(b["depth"])
	)

	for item in draw_list:
		if item["kind"] == "player":
			_draw_iso_character(player_pos, Color("#3d4f63"), Color("#c96b57"), true)
		else:
			_draw_iso_prop(item["data"])


func _draw_iso_prop(entry: Dictionary) -> void:
	var id_str: String = str(entry.get("id", ""))
	var t: String = str(entry.get("type", "inspect"))
	var p: Vector2 = entry.get("pos", Vector2.ZERO)
	var fp: Vector2 = entry.get("footprint", Vector2(0.8, 0.8))
	var is_active: bool = active_interactable.get("id", "") == id_str

	if t == "npc":
		_draw_iso_character(p, entry.get("color", Color("#6a6d7d")), Color("#343645"), false)
		return

	if id_str == "bins":
		for offset in [-0.32, 0.0, 0.32]:
			_draw_iso_box(p.x + offset, p.y, 0.28, 0.34, 18.0, Color("#32423f"), Color("#263331"), Color("#485c58"))
	elif id_str == "stove":
		_draw_iso_box(p.x, p.y, fp.x, fp.y, 20.0, Color("#4e464f"), Color("#3b353d"), Color("#786d78"))
	elif id_str == "kitchen_table":
		_draw_iso_box(p.x, p.y, fp.x, fp.y, 16.0, Color("#78523a"), Color("#5c3d2b"), Color("#94694d"))
	elif id_str == "desk":
		_draw_iso_box(p.x, p.y, fp.x, fp.y, 17.0, Color("#664431"), Color("#4d3224"), Color("#855b42"))
		# Warm desk lamp glow
		var lamp_pt := iso_to_screen(p.x, p.y, 23.0)
		draw_circle(lamp_pt, 5.0, Color("#ffd685"))
	elif id_str == "boiler_unit":
		_draw_iso_box(p.x, p.y, fp.x, fp.y, 44.0, Color("#444d57"), Color("#323942"), Color("#5c6773"))
	elif id_str == "roof_vents":
		_draw_iso_box(p.x, p.y, fp.x, fp.y, 18.0, Color("#3e3e4f"), Color("#2f2f3d"), Color("#545469"))
	elif id_str == "empty_parking_spot" or id_str == "boiler_floor" or id_str == "roof_ledge":
		if is_active:
			draw_polyline(PackedVector2Array([
				iso_to_screen(p.x - fp.x * 0.5, p.y - fp.y * 0.5, 1.0),
				iso_to_screen(p.x + fp.x * 0.5, p.y - fp.y * 0.5, 1.0),
				iso_to_screen(p.x + fp.x * 0.5, p.y + fp.y * 0.5, 1.0),
				iso_to_screen(p.x - fp.x * 0.5, p.y + fp.y * 0.5, 1.0),
				iso_to_screen(p.x - fp.x * 0.5, p.y - fp.y * 0.5, 1.0),
			]), Color("#ffd685", 0.75), 1.5)
		return

	if is_active:
		var hi := iso_to_screen(p.x, p.y, 24.0)
		draw_circle(hi, 3.0, Color("#ffd685"))


func _draw_iso_box(cu: float, cv: float, wu: float, wv: float, h: float, col_l: Color, col_r: Color, col_top: Color) -> void:
	var u0 := cu - wu * 0.5
	var u1 := cu + wu * 0.5
	var v0 := cv - wv * 0.5
	var v1 := cv + wv * 0.5

	var b_bl := iso_to_screen(u0, v1, 0.0)
	var b_br := iso_to_screen(u1, v1, 0.0)
	var b_tr := iso_to_screen(u1, v0, 0.0)

	var t_tl := iso_to_screen(u0, v0, h)
	var t_tr := iso_to_screen(u1, v0, h)
	var t_br := iso_to_screen(u1, v1, h)
	var t_bl := iso_to_screen(u0, v1, h)

	draw_colored_polygon(PackedVector2Array([b_bl, b_br, t_br, t_bl]), col_l)
	draw_colored_polygon(PackedVector2Array([b_br, b_tr, t_tr, t_br]), col_r)
	draw_colored_polygon(PackedVector2Array([t_tl, t_tr, t_br, t_bl]), col_top)


func _draw_iso_character(pos: Vector2, coat_col: Color, accent_col: Color, is_player: bool) -> void:
	var bob: float = absf(sin(walk_phase)) * 2.0 if (is_player and is_moving) else 0.0
	var base := iso_to_screen(pos.x, pos.y, 0.0)
	var body_y := base.y - bob

	# Ground oval shadow
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(-8, 0),
		base + Vector2(0, -4),
		base + Vector2(8, 0),
		base + Vector2(0, 4),
	]), Color(0, 0, 0, 0.42))

	# Legs
	var leg_l: float = sin(walk_phase) * 2.0 if (is_player and is_moving) else 0.0
	draw_rect(Rect2(base.x - 4, body_y - 9 + leg_l, 3, 9), Color("#212433"))
	draw_rect(Rect2(base.x + 1, body_y - 9 - leg_l, 3, 9), Color("#212433"))
	# Coat & scarf/collar
	draw_rect(Rect2(base.x - 6, body_y - 26, 12, 18), coat_col)
	draw_rect(Rect2(base.x - 6, body_y - 28, 12, 4), accent_col)
	# Head & hair
	draw_rect(Rect2(base.x - 4, body_y - 37, 8, 9), Color("#edd0b4"))
	draw_rect(Rect2(base.x - 5, body_y - 40, 10, 5), Color("#2a2229"))


func _draw_lighting_and_weather(su: float, sv: float, theme: String) -> void:
	# Warm pendant / wall lamp pools inside Apt. 8
	if theme == "hallway" or theme == "apartment":
		var flicker: float = 0.92 + 0.08 * sin(_time * 7.5)
		var lamp_a := iso_to_screen(su * 0.35, sv * 0.4, 10.0)
		var lamp_b := iso_to_screen(su * 0.72, sv * 0.45, 10.0)
		draw_circle(lamp_a, 54.0, Color("#f2bc6b", 0.07 * flicker))
		draw_circle(lamp_b, 54.0, Color("#f2bc6b", 0.07 * flicker))
	elif theme == "exterior" or theme == "rooftop":
		for drop in _rain_drops:
			draw_line(drop, drop + Vector2(-3, 12), Color("#8ea6c9", 0.24), 1.0)


func _draw_prompt() -> void:
	if active_interactable.is_empty() or input_locked:
		return
	var font: Font = ThemeDB.fallback_font
	var p: Vector2 = active_interactable.get("pos", player_pos)
	var screen_pt := iso_to_screen(p.x, p.y, 48.0)
	var label: String = "[E] " + str(active_interactable.get("label", "Interact"))
	var box_w: float = float(label.length()) * 6.0 + 16.0
	var bx: float = clampf(screen_pt.x - box_w * 0.5, 8.0, 632.0 - box_w)
	var by: float = clampf(screen_pt.y + sin(_time * 4.5) * 1.5, 30.0, 320.0)
	draw_rect(Rect2(bx, by, box_w, 18), Color(0.08, 0.07, 0.12, 0.92))
	draw_rect(Rect2(bx, by, box_w, 18), Color("#d9a962", 0.85), false, 1.0)
	draw_string(font, Vector2(bx + 8, by + 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#f7ecd8"))
