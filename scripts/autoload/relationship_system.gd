extends Node
## Manages persistent relationships (no passive decay), separate friendship/romance
## tracks, apartment access, activity preferences, and Partial Legacy freeze-on-death.

signal relationship_changed(character_id: String, state: Dictionary)
signal character_deceased(character_id: String, legacy_snapshot: Dictionary)

var _states: Dictionary = {}


func _ready() -> void:
	_init_from_registry()


func _init_from_registry() -> void:
	var entries: Dictionary = DataRegistry.relationships_seed.get("relationships", {})
	for character_id in entries.keys():
		_states[character_id] = entries[character_id].duplicate(true)


func get_state(character_id: String) -> Dictionary:
	if not _states.has(character_id):
		_states[character_id] = {
			"friendship": 0,
			"romance": 0,
			"trust": 0,
			"apartment_invite_unlocked": false,
			"mc_apartment_invite_unlocked": false,
			"activity_preferences": {},
			"milestones": [],
			"is_alive": true,
			"legacy_frozen": false,
		}
	return _states[character_id]


func adjust_friendship(character_id: String, delta: int) -> void:
	var state := get_state(character_id)
	if bool(state.get("legacy_frozen", false)):
		return
	state["friendship"] = max(0, int(state.get("friendship", 0)) + delta)
	relationship_changed.emit(character_id, state)


func adjust_romance(character_id: String, delta: int) -> void:
	var state := get_state(character_id)
	if bool(state.get("legacy_frozen", false)):
		return
	state["romance"] = max(0, int(state.get("romance", 0)) + delta)
	relationship_changed.emit(character_id, state)


func adjust_trust(character_id: String, delta: int) -> void:
	var state := get_state(character_id)
	if bool(state.get("legacy_frozen", false)):
		return
	state["trust"] = max(0, int(state.get("trust", 0)) + delta)
	relationship_changed.emit(character_id, state)


func record_milestone(character_id: String, milestone_id: String) -> void:
	var state := get_state(character_id)
	var milestones: Array = state.get("milestones", [])
	if not milestones.has(milestone_id):
		milestones.append(milestone_id)
		state["milestones"] = milestones
		relationship_changed.emit(character_id, state)


func get_activity_preference(character_id: String, activity_id: String) -> String:
	var state := get_state(character_id)
	var prefs: Dictionary = state.get("activity_preferences", {})
	return str(prefs.get(activity_id, "neutral"))


func mark_deceased(character_id: String, recoverable_items: Array = []) -> void:
	var state := get_state(character_id)
	if not bool(state.get("is_alive", true)):
		return

	state["is_alive"] = false
	state["legacy_frozen"] = true

	var snapshot := {
		"character_id": character_id,
		"frozen_friendship": state.get("friendship", 0),
		"frozen_romance": state.get("romance", 0),
		"frozen_trust": state.get("trust", 0),
		"milestones": state.get("milestones", []).duplicate(true),
		"recoverable_items": recoverable_items.duplicate(true),
	}
	GameState.legacy_records[character_id] = snapshot
	character_deceased.emit(character_id, snapshot)
