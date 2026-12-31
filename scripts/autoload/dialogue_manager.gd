extends Node
## Evaluates JSON-based dialogue graphs with deterministic condition priority
## and applies state effects (trust, romance_stage, clues, Vance flags, thoughts).

signal dialogue_started(dialogue_id: String, node_id: String)
signal dialogue_ended(dialogue_id: String)

# Deterministic priority when selecting a character's variant node:
# Higher-priority states win over lower-priority ones so lines never collide.
const VARIANT_PRIORITY := [
	"consent_broken",
	"crisis",
	"strained",
	"ended",
	"committed",
	"dating",
	"interest",
	"friendship_route",
	"default",
]

var _current_dialogue: Dictionary = {}
var _current_dialogue_id: String = ""
var _current_node_id: String = ""


func start_dialogue(res_path: String, entry_node_id: String = "start") -> Dictionary:
	_current_dialogue = DataRegistry.load_dialogue_file(res_path)
	if _current_dialogue.is_empty():
		return {}

	_current_dialogue_id = str(_current_dialogue.get("id", res_path))
	_current_node_id = entry_node_id
	dialogue_started.emit(_current_dialogue_id, _current_node_id)
	return get_current_node()


func get_current_node() -> Dictionary:
	var nodes: Dictionary = _current_dialogue.get("nodes", {})
	if not nodes.has(_current_node_id):
		return {}
	return nodes[_current_node_id]


func pick_variant_key(character_id: String, available_keys: Array) -> String:
	var st: Dictionary = RelationshipSystem.get_state(character_id)
	var stage: String = str(st.get("romance_stage", "NONE")).to_lower()

	var matched: Dictionary = {"default": true}
	if bool(st.get("consent_broken", false)) and not bool(st.get("boundary_repaired", false)):
		matched["consent_broken"] = true
	if stage == "crisis":
		matched["crisis"] = true
	if bool(st.get("strained", false)):
		matched["strained"] = true
	if stage == "ended":
		matched["ended"] = true
	if stage == "committed":
		matched["committed"] = true
	if stage == "dating":
		matched["dating"] = true
	if stage == "interest":
		matched["interest"] = true
	if bool(st.get("friendship_route", false)):
		matched["friendship_route"] = true

	for key in VARIANT_PRIORITY:
		if matched.get(key, false) and available_keys.has(key):
			return key
	return "default"


func get_available_choices(node: Dictionary) -> Array:
	var result: Array = []
	for choice in node.get("choices", []):
		if choice is Dictionary and conditions_met(choice.get("conditions", {})):
			result.append(choice)
	return result


func conditions_met(conditions: Dictionary) -> bool:
	if conditions.is_empty():
		return true

	for flag_key in conditions.get("flags", {}).keys():
		if GameState.get_flag(flag_key) != conditions["flags"][flag_key]:
			return false

	for vkey in conditions.get("vance_flags", {}).keys():
		if GameState.get_vance_flag(vkey) != conditions["vance_flags"][vkey]:
			return false

	for evidence_id in conditions.get("requires_evidence", []):
		if not InvestigationSystem.has_evidence(str(evidence_id)):
			return false

	for pillar_id in conditions.get("requires_pillar", []):
		if not InvestigationSystem.has_clue_pillar(str(pillar_id)):
			return false

	for thought_id in conditions.get("requires_active_thought", []):
		if not ThoughtSystem.is_thought_active(str(thought_id)):
			return false

	for thought_id in conditions.get("requires_integrated_thought", []):
		if not ThoughtSystem.is_integrated(str(thought_id)):
			return false

	var min_trust: Dictionary = conditions.get("min_trust", {})
	for cid in min_trust.keys():
		if int(RelationshipSystem.get_state(str(cid)).get("trust", 0)) < int(min_trust[cid]):
			return false

	return true


func apply_effects(effects: Dictionary) -> void:
	if effects.is_empty():
		return

	for flag_key in effects.get("set_flags", {}).keys():
		GameState.set_flag(str(flag_key), effects["set_flags"][flag_key])

	for vkey in effects.get("set_vance_flags", {}).keys():
		GameState.set_vance_flag(str(vkey), effects["set_vance_flags"][vkey])

	for cid in effects.get("trust_delta", {}).keys():
		RelationshipSystem.adjust_trust(str(cid), int(effects["trust_delta"][cid]))

	for cid in effects.get("set_romance_stage", {}).keys():
		RelationshipSystem.set_romance_stage(str(cid), str(effects["set_romance_stage"][cid]))

	for pillar_id in effects.get("unlock_pillars", []):
		InvestigationSystem.unlock_clue_pillar(str(pillar_id))


func end_dialogue() -> void:
	if _current_dialogue_id != "":
		dialogue_ended.emit(_current_dialogue_id)
	_current_dialogue = {}
	_current_dialogue_id = ""
	_current_node_id = ""
