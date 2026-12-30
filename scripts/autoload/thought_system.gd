extends Node
## Implements Hybrid Internalization (4-stage thoughts with limited active slots
## and passive integrated perspectives). Thoughts never gate essential clues.

signal thought_stage_changed(thought_id: String, stage: int)
signal active_slots_changed(active_thought_ids: Array)

enum Stage {
	ENCOUNTERED = 0,
	DISCOVERED = 1,
	INTERNALIZING = 2,
	INTEGRATED = 3,
}

# Provisional default; tune during gameplay balancing.
@export var max_active_slots: int = 3

var _progress: Dictionary = {}
var _active_slots: Array[String] = []


func set_stage(thought_id: String, stage: int) -> void:
	var clamped: int = clampi(stage, Stage.ENCOUNTERED, Stage.INTEGRATED)
	var previous: int = int(_progress.get(thought_id, -1))
	if clamped <= previous:
		return
	_progress[thought_id] = clamped
	thought_stage_changed.emit(thought_id, clamped)


func get_stage(thought_id: String) -> int:
	return int(_progress.get(thought_id, -1))


func is_integrated(thought_id: String) -> bool:
	return get_stage(thought_id) == Stage.INTEGRATED


func activate_thought(thought_id: String) -> bool:
	if get_stage(thought_id) < Stage.DISCOVERED:
		return false
	if _active_slots.has(thought_id):
		return true
	if _active_slots.size() >= max_active_slots:
		return false
	_active_slots.append(thought_id)
	active_slots_changed.emit(_active_slots.duplicate())
	return true


func deactivate_thought(thought_id: String) -> void:
	if _active_slots.has(thought_id):
		_active_slots.erase(thought_id)
		active_slots_changed.emit(_active_slots.duplicate())


func is_thought_active(thought_id: String) -> bool:
	return _active_slots.has(thought_id)


func get_active_thoughts() -> Array[String]:
	return _active_slots.duplicate()
