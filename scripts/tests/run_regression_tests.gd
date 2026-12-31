extends SceneTree
## Beginner-friendly regression test suite for Love-Gotchi: Apt. 8 mechanics.
## Run in Godot CLI: godot --headless --script res://scripts/tests/run_regression_tests.gd

func _init() -> void:
	var passed: int = 0
	var failed: int = 0

	# Load scripts directly so headless --script runs without needing scene tree autoloads.
	var dr_script: GDScript = load("res://scripts/autoload/data_registry.gd")
	var gs_script: GDScript = load("res://scripts/autoload/game_state.gd")
	var rs_script: GDScript = load("res://scripts/autoload/relationship_system.gd")
	var is_script: GDScript = load("res://scripts/autoload/investigation_system.gd")
	var dm_script: GDScript = load("res://scripts/autoload/dialogue_manager.gd")

	var dr: Node = dr_script.new()
	var gs: Node = gs_script.new()
	var rs: Node = rs_script.new()
	var inv: Node = is_script.new()
	var dm: Node = dm_script.new()

	dr.load_all()
	get_root().add_child(dr)
	get_root().add_child(gs)
	get_root().add_child(rs)
	get_root().add_child(inv)
	get_root().add_child(dm)

	# Test 1: Fixed murder canon
	if gs.CENTRAL_MYSTERY == "caretaker_murder" and gs.KILLER_ROLE == "low_ranking_newcomer":
		passed += 1
	else:
		failed += 1
		push_error("FAIL: Fixed murder canon constants mismatch")

	# Test 2: Trust clamping (-3..5)
	rs.adjust_trust("miku", 99)
	var miku_high: int = int(rs.get_state("miku")["trust"])
	rs.adjust_trust("miku", -99)
	var miku_low: int = int(rs.get_state("miku")["trust"])
	if miku_high == 5 and miku_low == -3:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: Trust clamping expected 5/-3, got %d/%d" % [miku_high, miku_low])

	# Test 3: Secret vs Consensual multi-dating
	rs.reset_from_registry()
	rs.set_romance_stage("miku", "DATING")
	rs.set_romance_stage("clara", "DATING")
	var secret_mode: String = rs.get_relationship_mode()
	rs.grant_multidate_consent("miku")
	var partial_mode: String = rs.get_relationship_mode()
	rs.grant_multidate_consent("clara")
	var consensual_mode: String = rs.get_relationship_mode()
	if secret_mode == "secret_multidating" and partial_mode == "secret_multidating" and consensual_mode == "consensual_multidating":
		passed += 1
	else:
		failed += 1
		push_error("FAIL: Multi-dating modes mismatch: %s / %s / %s" % [secret_mode, partial_mode, consensual_mode])

	# Test 4: Miku -> Nova rebound check & repair preserves consent_broken
	rs.reset_from_registry()
	rs.set_romance_stage("miku", "DATING")
	rs.record_consent_violation("miku")
	rs.breakup_with("miku", false)
	var nova_rebound: bool = bool(rs.get_state("nova")["rebound_cleared"])
	rs.repair_boundary("miku")
	var miku_st: Dictionary = rs.get_state("miku")
	if not nova_rebound and bool(miku_st["consent_broken"]) and bool(miku_st["boundary_repaired"]) and str(miku_st["romance_stage"]) == "ENDED":
		passed += 1
	else:
		failed += 1
		push_error("FAIL: Breakup/repair invariant failed")

	# Test 5: Mystery solvable with 0 romance and negative trust
	rs.reset_from_registry()
	inv.reset_investigation()
	for cid in ["miku", "nova", "dr_elena", "clara", "lilith", "vivienne", "maya"]:
		rs.adjust_trust(cid, -3)
	for pillar in inv.CORE_CLUE_PILLARS:
		inv.unlock_clue_pillar(pillar)
	if inv.can_solve_mystery() and inv.can_access_companion_assistance("miku") == "factual_only":
		passed += 1
	else:
		failed += 1
		push_error("FAIL: Mystery must remain solvable even with low trust and 0 romance")

	# Test 6: Platonic detective ending eligibility
	rs.reset_from_registry()
	for cid in ["miku", "nova", "dr_elena", "clara", "lilith", "vivienne", "maya"]:
		rs.choose_platonic_bond(cid)
		rs.adjust_trust(cid, 4)
	var endings: Dictionary = rs.evaluate_ending_eligibility(true)
	if bool(endings["platonic_detective_ending"]) and not bool(endings["romantic_ending"]):
		passed += 1
	else:
		failed += 1
		push_error("FAIL: Platonic detective ending eligibility failed")

	# Test 7: Deterministic dialogue variant priority
	rs.reset_from_registry()
	rs.set_romance_stage("clara", "COMMITTED")
	rs.record_consent_violation("clara")
	var picked: String = dm.pick_variant_key("clara", ["default", "committed", "strained", "consent_broken"])
	if picked == "consent_broken":
		passed += 1
	else:
		failed += 1
		push_error("FAIL: Expected consent_broken priority, got %s" % picked)

	print("Love-Gotchi Regression Tests: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
