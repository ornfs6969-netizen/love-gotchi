extends Node2D
## Coordinates the playable Apt. 8 prototype between Stage, HUD, and autoloads.
## All dialogue and door assignments here are provisional placeholders marked
## [PROTOTYPE] so established canon remains untouched.

@onready var stage: Node2D = $Stage
@onready var hud: CanvasLayer = $HUD

var _pending_knock_id: String = ""


func _ready() -> void:
	stage.interact_requested.connect(_on_interact_requested)
	stage.room_changed.connect(_on_room_changed)
	hud.dialogue_closed.connect(_sync_input_lock)
	hud.notebook_toggled.connect(_on_notebook_toggled)
	hud.choice_selected.connect(_on_choice_selected)

	_on_room_changed(stage.current_room_id, str(PrototypeWorldData.ROOMS[stage.current_room_id]["title"]))
	hud.show_toast("PROTOTYPE: Explore Apt. 8 — press E to interact, Tab for Notebook.", 4.5)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_notebook"):
		hud.toggle_notebook()
	elif event.is_action_pressed("cancel") and hud.is_notebook_open():
		hud.close_notebook()


func _on_room_changed(room_id: String, room_title: String) -> void:
	hud.set_location_title(room_title)
	if room_id == "hallway_2f":
		hud.encounter_proto_thought("proto_neighbours_not_family", ThoughtSystem.Stage.ENCOUNTERED)
	elif room_id == "rooftop":
		hud.encounter_proto_thought("proto_pinehollow_below", ThoughtSystem.Stage.DISCOVERED)


func _on_notebook_toggled(_is_open: bool) -> void:
	_sync_input_lock()


func _sync_input_lock() -> void:
	stage.input_locked = hud.is_blocking_input()


func _on_interact_requested(item: Dictionary) -> void:
	var item_type: String = str(item.get("type", "inspect"))

	if item_type == "door" or item_type == "stairs":
		var action_name: String = str(item.get("action", ""))
		if action_name != "":
			_run_action(action_name)
			return
		var target_room: String = str(item.get("target_room", ""))
		if target_room != "":
			var target_pos: Vector2 = item.get("target_pos", Vector2(-1.0, -1.0))
			stage.enter_room(target_room, target_pos)
		return

	if item_type == "resident_door":
		var cid: String = str(item.get("character_id", ""))
		_handle_resident_knock(cid)
		return

	var action: String = str(item.get("action", ""))
	_run_action(action)


func _run_action(action: String) -> void:
	match action:
		"inspect_bins":
			hud.encounter_proto_thought("proto_absent_landlord", ThoughtSystem.Stage.ENCOUNTERED)
			hud.show_dialogue("Environment", [
				"A row of communal bins sits directly outside Apt. 8.",
				"[PROTOTYPE] With no caretaker replacing him, nobody is scheduled to tidy shared spaces.",
			])

		"inspect_parking_spot":
			hud.record_proto_evidence("proto_car_towed")
			hud.show_dialogue("Environment", [
				"An empty parking space beside the sidewalk. Police towed the caretaker's car away as evidence.",
				"His tools, cleaning supplies, and personal belongings were all kept inside it.",
			])
			hud.show_toast("Evidence added: Caretaker's Car Towed")

		"talk_vance":
			var basement_open: bool = bool(GameState.permanent_world_state.get("basement_accessible", false))
			var choices: Array = [
				{"id": "ask_scene", "text": "Ask about the basement"},
				{"id": "ask_car", "text": "Ask about the caretaker's car"},
			]
			if not basement_open:
				choices.append({"id": "proto_reopen_bsmt", "text": "[PROTOTYPE] Skip ahead: reopen cleaned basement"})
			choices.append({"id": "bye", "text": "Step back"})
			hud.show_dialogue("Detective Vance", [
				"[PROTOTYPE] \"We're treating everyone in the building as witnesses right now. Details of the death stay private while we work.\"",
			], choices)

		"try_basement":
			if bool(GameState.permanent_world_state.get("basement_accessible", false)):
				stage.enter_room("basement_boiler", Vector2(1.4, 2.8))
			else:
				hud.show_dialogue("Basement Stairs", [
					"The basement door is locked and restricted by police tape.",
					"Talk to Detective Vance outside to test reopening it in this prototype.",
				])

		"inspect_stove":
			hud.record_proto_evidence("proto_sprinkler_timing")
			hud.show_dialogue("Kitchen Stove", [
				"A faint char mark lingers above the burner from your first-night cooking accident.",
				"That alarm pulled every resident outside onto the sidewalk—right before the caretaker was found.",
			])
			hud.show_toast("Evidence added: First-Night Fire Alarm")

		"open_notebook":
			hud.toggle_notebook()

		"inspect_rooftop":
			hud.encounter_proto_thought("proto_pinehollow_below", ThoughtSystem.Stage.DISCOVERED)
			hud.show_dialogue("Rooftop", [
				"The rooftop is accessible, a little neglected, and quiet above the street.",
				"Pinehollow looks completely ordinary from up here.",
			])

		"inspect_boiler":
			hud.show_dialogue("Boiler Unit", [
				"The iron boiler hums softly in the cool basement air.",
				"[PROTOTYPE] The locked boiler room is where a couple of residents discovered the caretaker on move-in night.",
			])

		"inspect_clean_floor":
			hud.record_proto_evidence("proto_boiler_cleaned")
			hud.show_dialogue("Cleaned Floor", [
				"The concrete has been completely scrubbed clean since the police left.",
				"No obvious crime-scene evidence remains here.",
			])
			hud.show_toast("Evidence added: Cleaned Boiler Room")

	_sync_input_lock()


func _handle_resident_knock(character_id: String) -> void:
	var char_data: Dictionary = DataRegistry.get_character(character_id)
	var char_name: String = str(char_data.get("name", character_id))
	var state: Dictionary = RelationshipSystem.get_state(character_id)
	var trust: int = int(state.get("trust", 0))
	_pending_knock_id = character_id

	var intro: String = "[PROTOTYPE] You knock on %s's door (temp layout slot). No canon dialogue or apartment assignment has been added yet." % char_name
	var second: String = "Current Trust: %d. Newcomers are not automatically invited inside." % trust
	if trust >= 3:
		second = "Current Trust: %d. Enough rapport built in this test to unlock an invitation." % trust

	hud.show_dialogue(char_name + " — Door", [intro, second], [
		{"id": "knock_chat", "text": "Say hello (+1 Trust, +1 Friendship)"},
		{"id": "knock_leave", "text": "Leave quietly"},
	])
	_sync_input_lock()


func _on_choice_selected(choice_id: String) -> void:
	match choice_id:
		"ask_scene":
			hud.show_dialogue("Detective Vance", [
				"[PROTOTYPE] \"Basement stays closed until we finish clearing it. Nobody goes downstairs before then.\"",
			])
		"ask_car":
			hud.record_proto_evidence("proto_car_towed")
			hud.show_dialogue("Detective Vance", [
				"[PROTOTYPE] \"We towed his car for evidence. That's where he kept his tools and belongings.\"",
			])
			hud.show_toast("Evidence added: Caretaker's Car Towed")
		"proto_reopen_bsmt":
			GameState.permanent_world_state["basement_accessible"] = true
			GameState.permanent_world_state["boiler_room_cleaned"] = true
			hud.show_dialogue("Detective Vance [PROTOTYPE]", [
				"Initial investigation complete. The police have left and the basement is open again—completely cleaned.",
			])
			hud.show_toast("Basement reopened! Head down the 1F stairs to inspect it.")
		"knock_chat":
			if _pending_knock_id != "":
				RelationshipSystem.adjust_trust(_pending_knock_id, 1)
				RelationshipSystem.adjust_friendship(_pending_knock_id, 1)
				var st: Dictionary = RelationshipSystem.get_state(_pending_knock_id)
				if int(st.get("trust", 0)) >= 3:
					st["apartment_invite_unlocked"] = true
				var cname: String = str(DataRegistry.get_character(_pending_knock_id).get("name", _pending_knock_id))
				hud.show_toast("%s: +1 Trust, +1 Friendship (persists with no decay)." % cname)
				_pending_knock_id = ""
		"knock_leave":
			_pending_knock_id = ""
		"bye":
			pass
	_sync_input_lock()
