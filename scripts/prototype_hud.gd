extends CanvasLayer
## Cozy-noir HUD: location strip, toast notice, bottom dialogue box with choices,
## and Tab/J Notebook (Residents, Evidence, Hybrid Internalization Thoughts).

signal dialogue_closed()
signal choice_selected(choice_id: String)
signal notebook_toggled(is_open: bool)

var _location_label: Label
var _hint_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0

var _dialogue_panel: PanelContainer
var _speaker_label: Label
var _body_label: Label
var _choices_box: VBoxContainer
var _dialogue_active: bool = false
var _dialogue_input_cooldown: float = 0.0
var _choice_ids: Array[String] = []
var _dialogue_pages: Array = []
var _page_index: int = 0
var _pending_choices: Array = []

var _notebook_panel: PanelContainer
var _notebook_title: Label
var _notebook_content: VBoxContainer
var _notebook_open: bool = false
var _notebook_tab: String = "residents"

var _proto_evidence_state: Dictionary = {}
var _proto_thought_notes: Dictionary = {}


func _ready() -> void:
	_build_top_bar()
	_build_toast()
	_build_dialogue_box()
	_build_notebook()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false

	if _dialogue_input_cooldown > 0.0:
		_dialogue_input_cooldown -= delta
		return

	if _dialogue_active and _choices_box.get_child_count() == 0:
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("cancel"):
			_advance_dialogue()


func is_blocking_input() -> bool:
	return _dialogue_active or _notebook_open


func is_notebook_open() -> bool:
	return _notebook_open


func set_location_title(title: String) -> void:
	_location_label.text = title


func show_toast(message: String, duration: float = 3.0) -> void:
	_toast_label.text = message
	_toast_label.visible = true
	_toast_timer = duration


func record_proto_evidence(evidence_id: String) -> void:
	if PrototypeWorldData.PROTOTYPE_EVIDENCE.has(evidence_id):
		_proto_evidence_state[evidence_id] = PrototypeWorldData.PROTOTYPE_EVIDENCE[evidence_id]
		InvestigationSystem.discover_evidence(evidence_id, "prototype_stage")


func encounter_proto_thought(thought_id: String, stage: int = ThoughtSystem.Stage.DISCOVERED) -> void:
	if PrototypeWorldData.PROTOTYPE_THOUGHTS.has(thought_id):
		_proto_thought_notes[thought_id] = PrototypeWorldData.PROTOTYPE_THOUGHTS[thought_id]
		ThoughtSystem.set_stage(thought_id, stage)


func show_dialogue(speaker: String, lines: Array, choices: Array = []) -> void:
	_speaker_label.text = speaker
	_dialogue_pages = lines.duplicate()
	_pending_choices = choices.duplicate()
	_page_index = 0
	_dialogue_active = true
	_dialogue_input_cooldown = 0.14
	_dialogue_panel.visible = true
	_render_current_page()


func _render_current_page() -> void:
	for child in _choices_box.get_children():
		child.queue_free()
	_choice_ids.clear()

	if _page_index < _dialogue_pages.size():
		_body_label.text = str(_dialogue_pages[_page_index])
	else:
		_body_label.text = ""

	var is_last_page: bool = _page_index >= _dialogue_pages.size() - 1
	if is_last_page and not _pending_choices.is_empty():
		for entry in _pending_choices:
			if not (entry is Dictionary):
				continue
			var cid: String = str(entry.get("id", ""))
			var btn := Button.new()
			btn.text = "> " + str(entry.get("text", "Continue"))
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.add_theme_font_size_override("font_size", 10)
			btn.pressed.connect(_on_choice_pressed.bind(cid))
			_choices_box.add_child(btn)
			_choice_ids.append(cid)
		if _choices_box.get_child_count() > 0:
			var first_btn: Button = _choices_box.get_child(0) as Button
			if first_btn != null:
				first_btn.grab_focus()


func _advance_dialogue() -> void:
	if _page_index < _dialogue_pages.size() - 1:
		_page_index += 1
		_dialogue_input_cooldown = 0.14
		_render_current_page()
		return
	close_dialogue()


func _on_choice_pressed(choice_id: String) -> void:
	close_dialogue()
	choice_selected.emit(choice_id)


func close_dialogue() -> void:
	_dialogue_active = false
	_dialogue_panel.visible = false
	for child in _choices_box.get_children():
		child.queue_free()
	_choice_ids.clear()
	dialogue_closed.emit()


func toggle_notebook() -> void:
	if _dialogue_active:
		return
	_notebook_open = not _notebook_open
	_notebook_panel.visible = _notebook_open
	if _notebook_open:
		_refresh_notebook()
	notebook_toggled.emit(_notebook_open)


func close_notebook() -> void:
	if not _notebook_open:
		return
	_notebook_open = false
	_notebook_panel.visible = false
	notebook_toggled.emit(false)


func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.position = Vector2(0, 0)
	bar.size = Vector2(640, 26)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.10, 0.88)
	style.border_width_bottom = 1
	style.border_color = Color("#5d4b3c")
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	bar.add_theme_stylebox_override("panel", style)
	add_child(bar)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(row)

	_location_label = Label.new()
	_location_label.text = "Apt. 8"
	_location_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_location_label.add_theme_font_size_override("font_size", 11)
	_location_label.add_theme_color_override("font_color", Color("#f0dec4"))
	row.add_child(_location_label)

	_hint_label = Label.new()
	_hint_label.text = "WASD Move  ·  E Interact  ·  Tab Notebook"
	_hint_label.add_theme_font_size_override("font_size", 10)
	_hint_label.add_theme_color_override("font_color", Color("#b8ab9e"))
	row.add_child(_hint_label)


func _build_toast() -> void:
	_toast_label = Label.new()
	_toast_label.position = Vector2(16, 34)
	_toast_label.size = Vector2(608, 22)
	_toast_label.visible = false
	_toast_label.add_theme_font_size_override("font_size", 11)
	_toast_label.add_theme_color_override("font_color", Color("#ffd685"))
	add_child(_toast_label)


func _build_dialogue_box() -> void:
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.position = Vector2(24, 206)
	_dialogue_panel.size = Vector2(592, 144)
	_dialogue_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.11, 0.95)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color("#d9a962")
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_dialogue_panel.add_theme_stylebox_override("panel", style)
	add_child(_dialogue_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_dialogue_panel.add_child(col)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 11)
	_speaker_label.add_theme_color_override("font_color", Color("#ffd685"))
	col.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 11)
	_body_label.add_theme_color_override("font_color", Color("#f2e8da"))
	col.add_child(_body_label)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 2)
	col.add_child(_choices_box)


func _build_notebook() -> void:
	_notebook_panel = PanelContainer.new()
	_notebook_panel.position = Vector2(56, 40)
	_notebook_panel.size = Vector2(528, 286)
	_notebook_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.12, 0.96)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color("#b89564")
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	_notebook_panel.add_theme_stylebox_override("panel", style)
	add_child(_notebook_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_notebook_panel.add_child(col)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	col.add_child(header)

	_notebook_title = Label.new()
	_notebook_title.text = "MC's Notebook  [PROTOTYPE]"
	_notebook_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notebook_title.add_theme_font_size_override("font_size", 12)
	_notebook_title.add_theme_color_override("font_color", Color("#ffd685"))
	header.add_child(_notebook_title)

	for pair in [["residents", "Residents"], ["evidence", "Evidence"], ["thoughts", "Thoughts"]]:
		var btn := Button.new()
		btn.text = pair[1]
		btn.pressed.connect(_set_notebook_tab.bind(pair[0]))
		header.add_child(btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(close_notebook)
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)

	_notebook_content = VBoxContainer.new()
	_notebook_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notebook_content.add_theme_constant_override("separation", 5)
	scroll.add_child(_notebook_content)


func _set_notebook_tab(tab_name: String) -> void:
	_notebook_tab = tab_name
	_refresh_notebook()


func _refresh_notebook() -> void:
	for child in _notebook_content.get_children():
		child.queue_free()

	match _notebook_tab:
		"residents":
			_add_note("Mode: %s  |  Group Cohesion: %d  (No passive decay)" % [
				RelationshipSystem.get_relationship_mode(),
				RelationshipSystem.get_group_cohesion(),
			])
			for resident in DataRegistry.get_residents():
				var cid: String = str(resident.get("id", ""))
				var cname: String = str(resident.get("name", cid))
				var st: Dictionary = RelationshipSystem.get_state(cid)
				var door_txt: String = "Invited" if bool(st.get("apartment_invite_unlocked", false)) else "Closed"
				var stage_txt: String = str(st.get("romance_stage", "NONE"))
				var strained_txt: String = " [Strained]" if bool(st.get("strained", false)) else ""
				_add_note("%s — Trust: %d/5  |  Stage: %s%s  |  Door: %s" % [
					cname,
					int(st.get("trust", 0)),
					stage_txt,
					strained_txt,
					door_txt,
				])

		"evidence":
			_add_note("Prototype findings (separate from canon data/evidence/evidence.json):")
			if _proto_evidence_state.is_empty():
				_add_note("  (None yet — inspect the street, talk to Detective Vance, or check the basement.)")
			else:
				for eid in _proto_evidence_state.keys():
					var item: Dictionary = _proto_evidence_state[eid]
					_add_note("[%s] %s — %s" % [
						str(item.get("category", "")).to_upper(),
						str(item.get("title", eid)),
						str(item.get("description", "")),
					])

		"thoughts":
			var active_ids: Array[String] = ThoughtSystem.get_active_thoughts()
			_add_note("Active Thought Slots: %d / %d (never gate essential clues)" % [
				active_ids.size(),
				ThoughtSystem.max_active_slots,
			])
			if _proto_thought_notes.is_empty():
				_add_note("  (None encountered yet — explore hallways, rooftop, or exterior.)")
			else:
				var stage_names: Array[String] = ["Encountered", "Discovered", "Internalizing", "Integrated"]
				for tid in _proto_thought_notes.keys():
					var info: Dictionary = _proto_thought_notes[tid]
					var stage_idx: int = ThoughtSystem.get_stage(tid)
					var stage_label: String = stage_names[clampi(stage_idx, 0, 3)]
					var row := HBoxContainer.new()
					row.add_theme_constant_override("separation", 6)
					_notebook_content.add_child(row)

					var lbl := Label.new()
					lbl.text = "%s [%s]" % [str(info.get("title", tid)), stage_label]
					lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					lbl.add_theme_font_size_override("font_size", 11)
					lbl.add_theme_color_override("font_color", Color("#f2e8da"))
					row.add_child(lbl)

					var is_active: bool = ThoughtSystem.is_thought_active(tid)
					var slot_btn := Button.new()
					slot_btn.text = "Unequip" if is_active else "Equip"
					slot_btn.pressed.connect(_toggle_thought_slot.bind(tid))
					row.add_child(slot_btn)

					if stage_idx < ThoughtSystem.Stage.INTEGRATED:
						var adv_btn := Button.new()
						adv_btn.text = "Advance"
						adv_btn.pressed.connect(_advance_thought_stage.bind(tid))
						row.add_child(adv_btn)


func _toggle_thought_slot(thought_id: String) -> void:
	if ThoughtSystem.is_thought_active(thought_id):
		ThoughtSystem.deactivate_thought(thought_id)
	else:
		if not ThoughtSystem.activate_thought(thought_id):
			show_toast("All active thought slots are full.")
	_refresh_notebook()


func _advance_thought_stage(thought_id: String) -> void:
	var next_stage: int = mini(ThoughtSystem.get_stage(thought_id) + 1, ThoughtSystem.Stage.INTEGRATED)
	ThoughtSystem.set_stage(thought_id, next_stage)
	_refresh_notebook()


func _add_note(text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("#e5d7c5"))
	_notebook_content.add_child(lbl)
