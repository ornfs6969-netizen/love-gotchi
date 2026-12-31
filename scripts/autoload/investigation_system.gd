extends Node
## Tracks the central caretaker murder investigation with 5 epistemic stages
## (Observation -> Recollection -> Interpretation -> Hypothesis -> Corroborated),
## preserves the 3 separate visitor accounts, and guarantees the mystery is always
## solvable regardless of romance or low trust.

signal evidence_discovered(evidence_id: String, epistemic_stage: String)
signal mystery_solved(mystery_id: String)

const REASONING_CATEGORIES := [
	"opportunity",
	"motive_or_intent",
	"pattern",
	"responsibility",
]

const EPISTEMIC_STAGES := [
	"observation",
	"recollection",
	"interpretation",
	"hypothesis",
	"corroborated",
]

const CORE_CLUE_PILLARS := [
	"physical_evidence",
	"access_discrepancy",
	"historical_ghost_context",
	"observer_project_reconstruction",
	"newcomer_connection",
	"murder_link",
	"initiation_sacrifice_theory",
]

# The 3 visitor red-herring accounts must stay separate (never auto-merged).
const VISITOR_ACCOUNTS := [
	"visitor_case_near_entrance",
	"visitor_asked_caretaker",
	"visitor_indistinct_stairs",
]

var discovered_evidence: Dictionary = {}
var clue_pillars: Dictionary = {}
var visitor_accounts_recorded: Dictionary = {}
var testimony_notes: Dictionary = {}


func reset_investigation() -> void:
	discovered_evidence.clear()
	clue_pillars.clear()
	visitor_accounts_recorded.clear()
	testimony_notes.clear()


func discover_evidence(evidence_id: String, source_id: String = "", stage: String = "observation") -> void:
	if not EPISTEMIC_STAGES.has(stage):
		stage = "observation"
	if not discovered_evidence.has(evidence_id):
		discovered_evidence[evidence_id] = {
			"evidence_id": evidence_id,
			"source_id": source_id,
			"stage": stage,
		}
		evidence_discovered.emit(evidence_id, stage)
	else:
		promote_evidence_stage(evidence_id, stage)


func promote_evidence_stage(evidence_id: String, new_stage: String) -> void:
	if not discovered_evidence.has(evidence_id):
		return
	var current_idx: int = EPISTEMIC_STAGES.find(str(discovered_evidence[evidence_id].get("stage", "observation")))
	var next_idx: int = EPISTEMIC_STAGES.find(new_stage)
	if next_idx > current_idx:
		discovered_evidence[evidence_id]["stage"] = new_stage
		evidence_discovered.emit(evidence_id, new_stage)


func has_evidence(evidence_id: String) -> bool:
	return discovered_evidence.has(evidence_id)


func unlock_clue_pillar(pillar_id: String) -> void:
	if CORE_CLUE_PILLARS.has(pillar_id):
		clue_pillars[pillar_id] = true


func has_clue_pillar(pillar_id: String) -> bool:
	return bool(clue_pillars.get(pillar_id, false))


func record_visitor_account(account_id: String, witness_id: String) -> void:
	if VISITOR_ACCOUNTS.has(account_id):
		visitor_accounts_recorded[account_id] = {
			"account_id": account_id,
			"witness_id": witness_id,
		}


func are_visitor_accounts_separated() -> bool:
	return visitor_accounts_recorded.size() == VISITOR_ACCOUNTS.size()


func record_testimony(character_id: String, topic_id: String, note: String) -> void:
	if not testimony_notes.has(character_id):
		testimony_notes[character_id] = {}
	testimony_notes[character_id][topic_id] = note


func can_solve_mystery() -> bool:
	# Mystery solvability depends ONLY on core corroborated evidence,
	# never on romance_stage or high companion trust.
	for pillar in CORE_CLUE_PILLARS:
		if not has_clue_pillar(pillar):
			return false
	return true


func present_case_to_vance() -> bool:
	if not can_solve_mystery():
		return false
	GameState.set_vance_flag("evidence_presented", true)
	GameState.set_vance_flag("killer_exposed", true)
	GameState.set_vance_flag("case_closed", true)
	mystery_solved.emit(GameState.CENTRAL_MYSTERY)
	return true


func can_access_companion_assistance(character_id: String) -> String:
	# Companions remain professionally cooperative for factual evidence even if strained,
	# while private interpretations/emotional support require non-strained trust.
	var st: Dictionary = RelationshipSystem.get_state(character_id)
	if bool(st.get("strained", false)) or int(st.get("trust", 0)) < 0:
		return "factual_only"
	if RelationshipSystem.is_romantically_active(character_id) or int(st.get("trust", 0)) >= 3:
		return "deep_cooperation"
	return "standard_cooperation"
