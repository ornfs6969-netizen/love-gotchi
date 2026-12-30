extends Node
## Holds runtime state separated into permanent history, active murder config,
## player location/flags, and Partial Legacy records.

var current_location_id: String = "apt_8_exterior"
var active_flags: Dictionary = {}

# Permanent world history is kept separate from the current playthrough's murder config.
var permanent_world_state: Dictionary = {
	"building_deterioration_stage": 0,
	"basement_accessible": false,
	"boiler_room_cleaned": false,
}

# Active playthrough murder state (killer identity & details come from murder config).
var active_murder_state: Dictionary = {}

# Completed event IDs (no rigid day calendar required).
var triggered_events: Dictionary = {}

# Partial Legacy snapshots preserved if a character dies.
var legacy_records: Dictionary = {}


func _ready() -> void:
	active_murder_state = DataRegistry.murder_config.duplicate(true)


func set_flag(flag_name: String, value: Variant = true) -> void:
	active_flags[flag_name] = value


func get_flag(flag_name: String, default_value: Variant = false) -> Variant:
	return active_flags.get(flag_name, default_value)


func mark_event_triggered(event_id: String) -> void:
	triggered_events[event_id] = true


func has_event_triggered(event_id: String) -> bool:
	return bool(triggered_events.get(event_id, false))
