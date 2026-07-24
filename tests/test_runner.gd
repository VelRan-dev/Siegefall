extends SceneTree

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		push_error("Main scene could not be loaded")
		quit(1)
		return
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	if game.get_unit_cost(&"militia") <= 0.0:
		push_error("Invalid militia cost")
		quit(1)
		return
	if game.estimate_dps() <= 0.0:
		push_error("Starter army has no DPS")
		quit(1)
		return
	var old_level: int = game.fortress_level
	game._apply_damage(game.fortress_hp + 1.0, Color.WHITE)
	if game.fortress_level != old_level + 1:
		push_error("Fortress progression failed")
		quit(1)
		return
	print("SIEGEFALL TESTS PASSED")
	quit(0)
