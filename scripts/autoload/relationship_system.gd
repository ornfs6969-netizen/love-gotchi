extends Node
## Manages per-companion relationship state, multi-dating consent rules,
## route switching (Maya->Clara, Miku->Nova, Lilith->Vivienne), and repair.
## No passive decay. All 7 companions are innocent and never become suspects.

signal relationship_changed(character_id: String, state: Dictionary)

const TRUST_MIN: int = -3
const TRUST_MAX: int = 5
const VALID_STAGES := ["NONE", "INTEREST", "DATING", "COMMITTED", "CRISIS", "ENDED"]

# Proposed default ending threshold (tunable).
@export var platonic_min_trust: int = 3
@export var platonic_min_cohesion: int = 21

var _states: Dictionary = {}


func _ready() -> void:
	reset_from_registry()


func reset_from_registry() -> void:
	_states.clear()
	var entries: Dictionary = DataRegistry.relationships_seed.get("relationships", {})
	for character_id in entries.keys():
		_states[character_id] = entries[character_id].duplicate(true)


func get_state(character_id: String) -> Dictionary:
	if not _states.has(character_id):
		_states[character_id] = {
			"trust": 0,
			"romance_stage": "NONE",
			"strained": false,
			"consent_broken": false,
			"boundary_repaired": false,
			"friendship_route": false,
			"multidate_consented": false,
			"rebound_cleared": true,
			"apartment_invite_unlocked": false,
			"specialty": "",
			"milestones": [],
		}
	return _states[character_id]


func adjust_trust(character_id: String, delta: int) -> void:
	var state := get_state(character_id)
	state["trust"] = clampi(int(state.get("trust", 0)) + delta, TRUST_MIN, TRUST_MAX)
	relationship_changed.emit(character_id, state)


# Kept as a thin wrapper so existing prototype calls keep working cleanly.
func adjust_friendship(character_id: String, delta: int) -> void:
	var state := get_state(character_id)
	if delta > 0 and str(state.get("romance_stage", "NONE")) == "NONE":
		state["friendship_route"] = true
	adjust_trust(character_id, delta)


func set_romance_stage(character_id: String, new_stage: String) -> bool:
	if not VALID_STAGES.has(new_stage):
		return false
	var state := get_state(character_id)
	if new_stage in ["DATING", "COMMITTED"]:
		GameState.global_flags["platonic_route_chosen"] = false
	state["romance_stage"] = new_stage
	if new_stage == "CRISIS":
		state["strained"] = true
	relationship_changed.emit(character_id, state)
	return true


func choose_platonic_bond(character_id: String) -> void:
	var state := get_state(character_id)
	state["friendship_route"] = true
	if str(state.get("romance_stage", "NONE")) in ["NONE", "INTEREST"]:
		state["romance_stage"] = "NONE"
	relationship_changed.emit(character_id, state)


func record_consent_violation(character_id: String) -> void:
	var state := get_state(character_id)
	state["consent_broken"] = true
	state["boundary_repaired"] = false
	state["strained"] = true
	if is_romantically_active(character_id):
		state["romance_stage"] = "CRISIS"
	adjust_trust(character_id, -2)


func repair_boundary(character_id: String) -> void:
	# Repair preserves historical consent_broken and NEVER auto-restores ENDED romance.
	var state := get_state(character_id)
	state["boundary_repaired"] = true
	state["strained"] = false
	if str(state.get("romance_stage", "NONE")) == "CRISIS":
		state["romance_stage"] = "DATING"
	adjust_trust(character_id, 1)


func breakup_with(character_id: String, honest: bool = true) -> void:
	var state := get_state(character_id)
	state["romance_stage"] = "ENDED"
	state["multidate_consented"] = false
	if not honest:
		state["strained"] = true
		adjust_trust(character_id, -1)

	# Route-switch specific rules:
	if character_id == "miku":
		# Miku -> Nova: Nova refuses to be a rebound unless honesty is established.
		var nova := get_state("nova")
		nova["rebound_cleared"] = honest
		if not honest:
			nova["strained"] = true
	elif character_id == "lilith":
		# Lilith -> Vivienne: Vivienne is cautious about being a rebound.
		var viv := get_state("vivienne")
		viv["rebound_cleared"] = honest

	relationship_changed.emit(character_id, state)


func grant_multidate_consent(character_id: String) -> void:
	var state := get_state(character_id)
	state["multidate_consented"] = true
	relationship_changed.emit(character_id, state)


func is_romantically_active(character_id: String) -> bool:
	var stage: String = str(get_state(character_id).get("romance_stage", "NONE"))
	return stage in ["DATING", "COMMITTED", "CRISIS"]


func get_active_romantic_partners() -> Array[String]:
	var active: Array[String] = []
	for cid in _states.keys():
		if is_romantically_active(str(cid)):
			active.append(str(cid))
	return active


func any_romance_started() -> bool:
	for cid in _states.keys():
		var stage: String = str(_states[cid].get("romance_stage", "NONE"))
		if stage != "NONE":
			return true
	return false


func any_romance_active() -> bool:
	return not get_active_romantic_partners().is_empty()


func is_consensual_multidating() -> bool:
	var active := get_active_romantic_partners()
	if active.size() <= 1:
		return false
	for cid in active:
		if not bool(get_state(cid).get("multidate_consented", false)):
			return false
	return true


func get_relationship_mode() -> String:
	var active := get_active_romantic_partners()
	if active.is_empty():
		if bool(GameState.global_flags.get("platonic_route_chosen", false)) or not any_romance_started():
			return "platonic"
		return "single_or_ended"
	if active.size() == 1:
		var stage: String = str(get_state(active[0]).get("romance_stage", "DATING"))
		return "single_committed" if stage == "COMMITTED" else "single_dating"
	return "consensual_multidating" if is_consensual_multidating() else "secret_multidating"


func get_group_cohesion() -> int:
	var total: int = 0
	for cid in _states.keys():
		var st: Dictionary = _states[cid]
		total += int(st.get("trust", 0))
		if bool(st.get("strained", false)):
			total -= 1
	if get_relationship_mode() == "secret_multidating":
		total -= 3
	return total


func get_vance_relationship_profile() -> String:
	var mode := get_relationship_mode()
	var cohesion := get_group_cohesion()
	if mode == "secret_multidating":
		return "secret_multidating_tension"
	if mode == "consensual_multidating":
		return "consensual_multidating"
	if mode == "single_committed":
		return "single_committed"
	if cohesion <= -4:
		return "isolated"
	if not any_romance_active() and cohesion >= platonic_min_cohesion:
		return "trusted_platonic_group"
	return "neutral"


func evaluate_ending_eligibility(case_solved: bool) -> Dictionary:
	var active := get_active_romantic_partners()
	var mode := get_relationship_mode()
	var all_high_trust: bool = true
	for cid in _states.keys():
		if int(_states[cid].get("trust", 0)) < platonic_min_trust:
			all_high_trust = false
			break

	var platonic_ready: bool = (
		case_solved
		and not any_romance_active()
		and all_high_trust
		and get_group_cohesion() >= platonic_min_cohesion
	)

	return {
		"case_solved": case_solved,
		"romantic_ending": case_solved and active.size() == 1,
		"consensual_multidating_ending": case_solved and mode == "consensual_multidating",
		"platonic_detective_ending": platonic_ready,
		"alienated_detective_ending": case_solved and get_group_cohesion() <= -4,
	}
