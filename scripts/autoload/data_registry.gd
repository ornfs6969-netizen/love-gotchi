extends Node
## Loads separate JSON data domains from res://data/ at startup.

const DATA_PATHS := {
	"game_info": "res://data/core/game_info.json",
	"characters": "res://data/characters/characters.json",
	"relationships": "res://data/relationships/relationships.json",
	"murders": "res://data/murders/murder_config.json",
	"evidence": "res://data/evidence/evidence.json",
	"thoughts": "res://data/thoughts/thoughts.json",
	"events": "res://data/events/events.json",
	"locations": "res://data/locations/locations.json",
	"endings": "res://data/endings/endings.json",
}

var game_info: Dictionary = {}
var characters: Array = []
var relationships_seed: Dictionary = {}
var murder_config: Dictionary = {}
var evidence: Array = []
var thoughts: Array = []
var events: Array = []
var locations: Array = []
var endings: Array = []


func _ready() -> void:
	load_all()


func load_all() -> void:
	game_info = _load_dict(DATA_PATHS["game_info"])
	characters = _load_dict(DATA_PATHS["characters"]).get("characters", [])
	relationships_seed = _load_dict(DATA_PATHS["relationships"])
	murder_config = _load_dict(DATA_PATHS["murders"])
	evidence = _load_dict(DATA_PATHS["evidence"]).get("evidence", [])
	thoughts = _load_dict(DATA_PATHS["thoughts"]).get("thoughts", [])
	events = _load_dict(DATA_PATHS["events"]).get("events", [])
	locations = _load_dict(DATA_PATHS["locations"]).get("locations", [])
	endings = _load_dict(DATA_PATHS["endings"]).get("endings", [])


func load_dialogue_file(res_path: String) -> Dictionary:
	return _load_dict(res_path)


func get_character(character_id: String) -> Dictionary:
	for entry in characters:
		if entry is Dictionary and entry.get("id", "") == character_id:
			return entry
	return {}


func get_residents() -> Array:
	var result: Array = []
	for entry in characters:
		if entry is Dictionary and entry.get("role", "") == "resident":
			result.append(entry)
	return result


func get_location(location_id: String) -> Dictionary:
	for entry in locations:
		if entry is Dictionary and entry.get("id", "") == location_id:
			return entry
	return {}


func _load_dict(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		push_warning("DataRegistry: missing file %s" % res_path)
		return {}

	var file := FileAccess.open(res_path, FileAccess.READ)
	if file == null:
		push_warning("DataRegistry: failed to open %s" % res_path)
		return {}

	var text := file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed

	push_warning("DataRegistry: expected JSON object in %s" % res_path)
	return {}
