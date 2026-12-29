extends SceneTree

var game: Node2D
var failures: Array[String] = []
var checks := 0
var save_before := ""
var save_existed := false
const SAVE_PATH := "user://morningdew_save.json"

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--test"):
		printerr("Integration tests require -- --test to isolate player saves.")
		quit(2)
		return
	save_existed = FileAccess.file_exists(SAVE_PATH)
	if save_existed:
		save_before = FileAccess.get_file_as_string(SAVE_PATH)
	root.size = Vector2i(1280, 720)
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func frames(count: int = 2) -> void:
	for i in count:
		await physics_frame
	await process_frame

func action(name: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(event)

func key(code: Key, pressed: bool, physical: bool) -> void:
	var event := InputEventKey.new()
	event.pressed = pressed
	if physical:
		event.physical_keycode = code
	else:
		event.keycode = code
	Input.parse_input_event(event)

func mixed_key(code: Key, pressed: bool) -> void:
	# Regression for the exact desktop event: valid logical key, wrong physical code.
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = 4194313
	event.unicode = code + 32 if code >= KEY_A and code <= KEY_Z else code
	event.pressed = pressed
	Input.parse_input_event(event)

func tap(code: Key, physical: bool = true) -> void:
	key(code, true, physical)
	await frames()
	key(code, false, physical)
	await frames()

func mouse_click(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	var click := InputEventMouseButton.new()
	click.position = pos
	click.global_position = pos
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	await frames()
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)
	await frames()

func go_to(pos: Vector2) -> void:
	game.world.player.position = pos
	game.world.player.velocity = Vector2.ZERO
	game.world.mouse_target = false
	game.action_cooldown = 0.0
	await frames()

func _run() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	await frames(4)
	check(game.test_mode, "main scene recognizes isolated test mode")
	check(game.state.phase == "blessing" and game.ui.overlay.visible, "main scene starts at blessing selection")
	game._choose("canal")
	await frames()
	check(game.state.phase == "playing" and not game.ui.overlay.visible and game.world.enabled, "blessing selection activates world and hides modal")
	await _test_movement()
	await _test_tools_and_mouse()
	await _test_pause()
	await _test_side_interactions()
	await _test_fishing()
	await _test_day_flow()
	game._save_game()
	check(FileAccess.file_exists(SAVE_PATH) == save_existed, "integration test does not create or remove the real save")
	if save_existed:
		check(FileAccess.get_file_as_string(SAVE_PATH) == save_before, "integration test leaves real save bytes unchanged")
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("FARM_INTEGRATION_TESTS_PASSED: %d checks" % checks)
		quit(0)
	else:
		for failure in failures:
			printerr("FAIL: " + failure)
		printerr("FARM_INTEGRATION_TESTS_FAILED: %d / %d" % [failures.size(), checks])
		quit(1)

func _test_movement() -> void:
	await go_to(Vector2(304, 266))
	var start: Vector2 = game.world.player.position
	action("move_right", true)
	await frames(24)
	action("move_right", false)
	await frames()
	check(game.world.player.position.x > start.x + 10, "InputEventAction produces real CharacterBody2D motion over physics frames")
	var stopped: Vector2 = game.world.player.position
	await frames(8)
	check(game.world.player.position.distance_to(stopped) < 0.1, "released movement does not drift or reset root position")
	await go_to(Vector2(304, 266))
	start = game.world.player.position
	key(KEY_W, true, true)
	await frames(20)
	key(KEY_W, false, true)
	await frames()
	check(game.world.player.position.y < start.y - 8, "physical W key events move the farmer upward")
	await go_to(Vector2(304, 266))
	start = game.world.player.position
	key(KEY_W, true, false)
	await frames(20)
	key(KEY_W, false, false)
	await frames()
	check(game.world.player.position.y < start.y - 8, "logical W key events move the farmer upward")
	print("MOVE_UP_INPUT_MAP: " + str(InputMap.action_get_events("move_up")))
	await go_to(Vector2(304, 266))
	start = game.world.player.position
	mixed_key(KEY_W, true)
	await frames(20)
	mixed_key(KEY_W, false)
	await frames()
	check(game.world.player.position.y < start.y - 8, "logical W with mismatched physical code 4194313 still moves the farmer")
	await go_to(Vector2(502, 220))
	action("move_right", true)
	await frames(45)
	action("move_right", false)
	await frames()
	check(game.world.player.position.x < 512, "pond collision prevents walking through water")

func _test_tools_and_mouse() -> void:
	await tap(KEY_4, true)
	check(game.selected_tool == 3 and game.world.selected_tool == 3, "physical number key selects harvest in controller and world")
	mixed_key(KEY_2, true)
	await frames()
	mixed_key(KEY_2, false)
	await frames()
	check(game.selected_tool == 1, "logical number key takes priority over an incorrect physical scancode")
	await tap(KEY_3, false)
	check(game.selected_tool == 2 and game.world.selected_tool == 2, "logical number key selects watering in controller and world")
	await mouse_click(game.ui.tools[0].get_global_rect().get_center())
	check(game.selected_tool == 0 and game.world.selected_tool == 0, "real mouse button events select the hoe from the HUD")
	var target := Vector2i(1, 5)
	var center: Vector2 = game.world.cell_center(target)
	await go_to(center + Vector2(0, 13))
	game.world.direction = Vector2i.UP
	game.world.mouse_target = false
	await frames()
	var stamina_before: float = game.state.stamina
	action("act", true)
	action("act", false)
	await frames()
	check(game.state.cells[game.state.index(target)].tilled and game.state.stamina == stamina_before - 4, "input action traverses world target signal and tills the facing plot")
	await mouse_click(game.ui.tools[1].get_global_rect().get_center())
	check(game.selected_tool == 1, "mouse can switch from hoe to seed tool")
	game.action_cooldown = 0
	var seeds_before: int = game.state.seeds
	await mouse_click(center * 2.0)
	check(game.state.cells[game.state.index(target)].crop == 0 and game.state.seeds == seeds_before - 1, "clicking a nearby plot plants through the actual viewport input path")
	game.action_cooldown = 0
	await mouse_click(game.ui.tools[2].get_global_rect().get_center())
	game.action_cooldown = 0
	await mouse_click(center * 2.0)
	check(game.state.cells[game.state.index(target)].watered, "water tool click updates the planted plot")
	var far := Vector2i(11, 0)
	game.action_cooldown = 0
	var far_watered: bool = game.state.cells[game.state.index(far)].watered
	await mouse_click(game.world.cell_center(far) * 2.0)
	check(game.state.cells[game.state.index(far)].watered == far_watered, "distant farm click cannot water a remote plot")

func _test_pause() -> void:
	await go_to(Vector2(304, 266))
	await tap(KEY_ESCAPE)
	check(game.paused and game.ui.overlay.visible, "Escape opens pause UI")
	var time_before: float = game.state.time_left
	var pos_before: Vector2 = game.world.player.position
	var seeds_before: int = game.state.seeds
	action("move_right", true)
	action("act", true)
	action("act", false)
	await frames(16)
	action("move_right", false)
	check(game.state.time_left == time_before and game.world.player.position.distance_to(pos_before) < 0.1 and game.state.seeds == seeds_before, "pause freezes time, movement, and actions")
	await tap(KEY_ESCAPE)
	check(not game.paused and not game.ui.overlay.visible, "second Escape resumes play")
	await frames(8)
	check(game.state.time_left < time_before, "timer resumes after leaving pause")

func _test_side_interactions() -> void:
	await go_to(Vector2(131, 267))
	check(game.world.target_zone == "coop", "walking to chicken yard selects coop interaction")
	var seeds_before: int = game.state.seeds
	await tap(KEY_E)
	check(game.state.fed and game.state.seeds == seeds_before - 1, "physical E feeds chickens through world interaction signal")
	await go_to(Vector2(451, 121))
	check(game.world.target_zone == "mine" and game.world.target_which == 0, "approaching first vein selects correct mining target")
	var coins_before: int = game.state.coins
	for i in 3:
		game.action_cooldown = 0
		action("act", true)
		action("act", false)
		await frames()
	check(game.state.mine_hits[0] == 3 and game.state.coins == coins_before + 26, "three world mining interactions finish and sell one vein")

func _test_fishing() -> void:
	await go_to(Vector2(487, 220))
	check(game.world.target_zone == "fish", "walking onto dock enables fishing interaction")
	var stamina_before: float = game.state.stamina
	action("act", true)
	action("act", false)
	await frames()
	check(game.fishing and not game.world.enabled and game.state.stamina == stamina_before - 6, "dock interaction starts minigame and locks movement for six stamina")
	var coins_before: int = game.state.coins
	game._reel()
	check(game.fishing and game.state.coins == coins_before, "reeling before bite neither pays out nor completes fishing")
	check(game.fish_zone_start >= 0 and game.fish_zone_start + game.fish_zone_width <= 1, "normal fishing target stays inside the track")
	game.fish_wait = 0
	game.fish_progress = game.fish_zone_start + game.fish_zone_width * 0.5
	game._reel()
	check(not game.fishing and game.state.coins == coins_before + 22, "reeling inside target pays once and closes minigame")
	game._reel()
	check(game.state.coins == coins_before + 22, "extra reel cannot duplicate fish income")
	game._start_fishing()
	game.fish_wait = 0
	game.fish_progress = 0
	game._reel()
	check(not game.fishing and game.state.coins == coins_before + 22, "reeling outside target fails without income")
	game.state.active = "fishing"
	game._start_fishing()
	check(game.fish_zone_width == 0.30 and game.fish_zone_start + game.fish_zone_width <= 1, "fishing blessing expands target without exceeding track")
	game.fish_wait = 0
	for i in 45:
		game._tick_fishing(0.1)
		check(game.fish_progress >= 0 and game.fish_progress <= 1, "oscillating fish marker remains within track")
	game._tick_fishing(1.0)
	check(not game.fishing and not game.ui.fish_layer.visible, "missed bite times out and hides fishing UI")

func _test_day_flow() -> void:
	var day_before: int = game.state.day
	game._end_day()
	await frames()
	check(game.state.day == day_before + 1 and game.state.phase == "summary" and not game.world.enabled and game.ui.overlay.visible, "ending day advances once and opens summary")
	game._end_day()
	check(game.state.day == day_before + 1, "controller rejects repeated end-day input")
	game._next_day()
	await frames()
	check(game.state.phase == "blessing" and game.state.time_left == 90.0 and game.ui.overlay.visible, "continue opens next morning without running timer")
	game._choose(game.state.choices[0])
	await frames()
	check(game.state.phase == "playing" and game.world.enabled, "next blessing resumes playable day")
	await go_to(Vector2(131, 267))
	var coins_before: int = game.state.coins
	game.action_cooldown = 0
	action("act", true)
	action("act", false)
	await frames()
	check(game.state.eggs == 0 and game.state.coins == coins_before + 36, "next day coop interaction collects yesterday's two eggs")
