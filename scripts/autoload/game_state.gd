extends Node
## Central runtime state for Love-Gotchi: Apt. 8.
## Keeps fixed mystery canon, global relationship flags, Detective Vance flags,
## and world exploration state cleanly separated.

const CENTRAL_MYSTERY: String = "caretaker_murder"
const KILLER_ROLE: String = "low_ranking_newcomer"

var current_location_id: String = "apt_8_exterior"
var active_flags: Dictionary = {}

# Permanent world & Apt. 8 state (no rigid day calendar, no random deaths).
var permanent_world_state: Dictionary = {
	"building_deterioration_stage": 0,
	"basement_accessible": false,
	"boiler_room_cleaned": false,
}

# Global relationship tracking (derived helpers live in RelationshipSystem).
var global_flags: Dictionary = {
	"platonic_route_chosen": false,
	"platonic_celebration_unlocked": false,
	"investigation_group_formed": false,
	"secret_multidating_exposed": false,
}

# Detective Vance's independent investigation milestones.
var vance_flags: Dictionary = {
	"meetings_count": 0,
	"equipment_reviewed": false,
	"access_reviewed": false,
	"witness_accounts_separated": false,
	"observer_project_reviewed": false,
	"evidence_presented": false,
	"killer_exposed": false,
	"case_closed": false,
}

# Completed milestone event IDs.
var triggered_events: Dictionary = {}


func reset_state() -> void:
	current_location_id = "apt_8_exterior"
	active_flags.clear()
	triggered_events.clear()
	permanent_world_state = {
		"building_deterioration_stage": 0,
		"basement_accessible": false,
		"boiler_room_cleaned": false,
	}
	global_flags = {
		"platonic_route_chosen": false,
		"platonic_celebration_unlocked": false,
		"investigation_group_formed": false,
		"secret_multidating_exposed": false,
	}
	vance_flags = {
		"meetings_count": 0,
		"equipment_reviewed": false,
		"access_reviewed": false,
		"witness_accounts_separated": false,
		"observer_project_reviewed": false,
		"evidence_presented": false,
		"killer_exposed": false,
		"case_closed": false,
	}


func set_flag(flag_name: String, value: Variant = true) -> void:
	active_flags[flag_name] = value


func get_flag(flag_name: String, default_value: Variant = false) -> Variant:
	return active_flags.get(flag_name, default_value)


func set_vance_flag(flag_name: String, value: Variant = true) -> void:
	if vance_flags.has(flag_name):
		vance_flags[flag_name] = value


func get_vance_flag(flag_name: String, default_value: Variant = false) -> Variant:
	return vance_flags.get(flag_name, default_value)


func mark_event_triggered(event_id: String) -> void:
	triggered_events[event_id] = true


func has_event_triggered(event_id: String) -> bool:
	return bool(triggered_events.get(event_id, false))
