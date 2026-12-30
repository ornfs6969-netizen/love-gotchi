extends Node
## Tracks discovered evidence, clue categories, and reasoning readiness
## (opportunity, motive/intent, pattern, responsibility) without requiring thoughts.

signal evidence_discovered(evidence_id: String)

const REASONING_CATEGORIES := [
	"opportunity",
	"motive_or_intent",
	"pattern",
	"responsibility",
]

var discovered_evidence: Dictionary = {}
var testimony_notes: Dictionary = {}


func discover_evidence(evidence_id: String, source_id: String = "") -> void:
	if discovered_evidence.has(evidence_id):
		return
	discovered_evidence[evidence_id] = {
		"evidence_id": evidence_id,
		"source_id": source_id,
	}
	evidence_discovered.emit(evidence_id)


func has_evidence(evidence_id: String) -> bool:
	return discovered_evidence.has(evidence_id)


func record_testimony(character_id: String, topic_id: String, note: String) -> void:
	if not testimony_notes.has(character_id):
		testimony_notes[character_id] = {}
	testimony_notes[character_id][topic_id] = note


func get_discovered_by_category(category: String) -> Array:
	var result: Array = []
	for item in DataRegistry.evidence:
		if not (item is Dictionary):
			continue
		var item_id: String = str(item.get("id", ""))
		if has_evidence(item_id) and str(item.get("category", "")) == category:
			result.append(item)
	return result


func evaluate_case_completeness(suspect_id: String) -> Dictionary:
	var coverage := {}
	for category in REASONING_CATEGORIES:
		var matches: Array = []
		for item in get_discovered_by_category(category):
			var implicated: Array = item.get("implicates", [])
			if implicated.has(suspect_id):
				matches.append(item.get("id", ""))
		coverage[category] = matches
	return coverage
