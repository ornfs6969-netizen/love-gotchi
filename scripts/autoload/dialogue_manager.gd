extends Node
## Loads and evaluates JSON-based dialogue graphs with optional condition checks
## (flags, evidence, relationship thresholds, active/integrated thoughts).

signal dialogue_started(dialogue_id: String, node_id: String)
signal dialogue_ended(dialogue_id: String)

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

	for evidence_id in conditions.get("requires_evidence", []):
		if not InvestigationSystem.has_evidence(str(evidence_id)):
			return false

	for thought_id in conditions.get("requires_active_thought", []):
		if not ThoughtSystem.is_thought_active(str(thought_id)):
			return false

	for thought_id in conditions.get("requires_integrated_thought", []):
		if not ThoughtSystem.is_integrated(str(thought_id)):
			return false

	return true


func end_dialogue() -> void:
	if _current_dialogue_id != "":
		dialogue_ended.emit(_current_dialogue_id)
	_current_dialogue = {}
	_current_dialogue_id = ""
	_current_node_id = ""
