extends Node2D

const StateScript = preload("res://scripts/farm_state.gd")
const WorldScript = preload("res://scripts/farm_world.gd")
const UIScript = preload("res://scripts/farm_ui.gd")
const SAVE_PATH = "user://morningdew_save.json"

var state: FarmState
var world: FarmWorld
var ui: FarmUI
var selected_tool = 0
var paused = false
var action_cooldown = 0.0
var fishing = false
var fish_wait = 0.0
var fish_time = 0.0
var fish_progress = 0.0
var fish_zone_start = 0.46
var fish_zone_width = 0.20
var test_mode = false
var audio: AudioStreamPlayer
var tones: Array = []
var autosave_time = 0.0
var saved_world: Dictionary = {}

func _ready() -> void:
	get_tree().auto_accept_quit = false
	test_mode = OS.get_cmdline_user_args().has("--test") or OS.get_cmdline_user_args().has("--preview")
	_setup_inputs()
	state = StateScript.new()
	if not test_mode:
		_load_game()
	world = get_node_or_null("FarmWorld")
	if world == null:
		world = WorldScript.new()
		world.name = "FarmWorld"
		world.scale = Vector2(2, 2)
		world.model = state
		add_child(world)
	world.model = state
	if saved_world.has("position") and saved_world.position is Array and saved_world.position.size() == 2:
		world.player.position = Vector2(float(saved_world.position[0]), float(saved_world.position[1])).clamp(Vector2(56, 66), Vector2(603, 302))
		selected_tool = clampi(int(saved_world.get("tool", 0)), 0, 3)
		world.selected_tool = selected_tool
		var facing_data = saved_world.get("direction", [0, 1])
		if facing_data is Array and facing_data.size() == 2:
			world.direction = Vector2i(int(facing_data[0]), int(facing_data[1]))
		if state.phase == "playing":
			paused = true
			fishing = bool(saved_world.get("fishing", false))
			fish_wait = float(saved_world.get("fish_wait", 0))
			fish_time = float(saved_world.get("fish_time", 0))
			fish_progress = float(saved_world.get("fish_progress", 0))
			fish_zone_start = float(saved_world.get("fish_zone_start", 0.46))
			fish_zone_width = float(saved_world.get("fish_zone_width", 0.2))
	ui = UIScript.new()
	ui.name = "FarmUI"
	add_child(ui)
	world.action_requested.connect(_use_tool)
	world.interact_requested.connect(_interact)
	ui.tool_selected.connect(_select_tool)
	ui.blessing_selected.connect(_choose)
	ui.rest_requested.connect(_end_day)
	ui.continue_requested.connect(_next_day)
	ui.supplies_requested.connect(_buy_seeds)
	ui.pause_requested.connect(_toggle_pause)
	ui.restart_requested.connect(_restart)
	ui.reel_requested.connect(_reel)
	audio = AudioStreamPlayer.new()
	audio.volume_db = -18
	add_child(audio)
	for frequency in [130.0, 340.0, 520.0, 760.0, 880.0]:
		tones.append(_tone(frequency))
	_sync_phase()
	ui.refresh(state, selected_tool, world.context_text())
	if OS.get_cmdline_user_args().has("--preview"):
		_preview.call_deferred()

func _setup_inputs() -> void:
	var actions = {"move_left":[KEY_A, KEY_LEFT], "move_right":[KEY_D, KEY_RIGHT], "move_up":[KEY_W, KEY_UP], "move_down":[KEY_S, KEY_DOWN], "act":[KEY_SPACE, KEY_E], "pause":[KEY_ESCAPE]}
	for action in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for key in actions[action]:
				var event = InputEventKey.new()
				event.physical_keycode = key
				InputMap.action_add_event(action, event)
				var logical_event = InputEventKey.new()
				logical_event.keycode = key
				InputMap.action_add_event(action, logical_event)

func _process(delta: float) -> void:
	action_cooldown = maxf(0, action_cooldown - delta)
	if not paused and state.phase == "playing":
		state.time_left = maxf(0, state.time_left - delta)
		if state.time_left <= 0:
			_end_day()
		elif fishing:
			_tick_fishing(delta)
		else:
			autosave_time += delta
			if autosave_time >= 20:
				autosave_time = 0
				_save_game()
	world.enabled = state.phase == "playing" and not paused and not fishing
	ui.refresh(state, selected_tool, "河塘垂钓 · Esc 暂停" if fishing else world.context_text())
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if paused or state.phase != "playing":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code = event.keycode if event.keycode >= KEY_1 and event.keycode <= KEY_4 else event.physical_keycode
		if code >= KEY_1 and code <= KEY_4:
			_select_tool(code - KEY_1)
	if event.is_action_pressed("act"):
		if fishing:
			_reel()
		elif action_cooldown <= 0:
			world.interact()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not fishing and action_cooldown <= 0:
		world.click_world(event.position / 2.0)

func _select_tool(tool: int) -> void:
	selected_tool = tool
	world.selected_tool = tool

func _choose(id: String) -> void:
	state.choose(id)
	if state.phase != "playing":
		return
	ui.hide_modal()
	action_cooldown = 0.2
	world.enabled = true
	ui.toast("今天的祝福 · " + state.blessing(id).name)
	_save_game()

func _use_tool(cell: Vector2i) -> void:
	if action_cooldown > 0 or state.phase != "playing" or paused or fishing:
		return
	action_cooldown = 0.18
	if state.index(cell) >= 0 and world.player.position.distance_to(world.cell_center(cell)) > 29:
		ui.toast("再靠近一点 · 只能照料身边的田格")
		return
	var outcome = state.act(cell, world.direction, selected_tool)
	ui.toast(outcome.message)
	if outcome.ok:
		world.emit_particles(outcome.affected, [Color("d9ba89"), Color("a8cf7a"), Color("93cfed"), Color("fff0a7")][selected_tool])
		_play_tone(selected_tool)

func _interact(zone: String, which: int) -> void:
	if action_cooldown > 0 or paused or state.phase != "playing" or fishing:
		return
	action_cooldown = 0.28
	match zone:
		"home": _end_day()
		"shop": _buy_seeds()
		"coop":
			var outcome = state.tend_chickens()
			ui.toast(outcome.message)
			if outcome.ok: _play_tone(1)
		"mine":
			var outcome = state.mine(which)
			ui.toast(outcome.message)
			if outcome.ok: _play_tone(0)
		"fish": _start_fishing()

func _buy_seeds() -> void:
	if paused or fishing:
		return
	var outcome = state.buy_seeds()
	ui.toast(outcome.message)
	if outcome.ok: _play_tone(1)

func _end_day() -> void:
	if state.phase != "playing" or paused:
		return
	fishing = false
	ui.fish_layer.hide()
	state.finish_day()
	world.enabled = false
	ui.show_summary(state)
	_save_game()

func _next_day() -> void:
	if state.phase != "summary":
		return
	state.begin_morning()
	ui.show_blessings(state)
	_save_game()

func _sync_phase() -> void:
	if paused:
		ui.show_pause()
	elif state.phase == "blessing":
		ui.show_blessings(state)
	elif state.phase == "summary":
		ui.show_summary(state)
	else:
		ui.hide_modal()

func _toggle_pause() -> void:
	if state.phase != "playing":
		return
	paused = not paused
	if paused:
		ui.fish_layer.hide()
		ui.show_pause()
		_save_game()
	else:
		ui.hide_modal()

func _restart() -> void:
	# Keep a recoverable copy before replacing the local prototype save.
	if not test_mode and FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(SAVE_PATH, SAVE_PATH + ".before_reset")
	paused = false
	fishing = false
	ui.fish_layer.hide()
	state.new_game()
	world.player.position = Vector2(304, 266)
	world.direction = Vector2i.UP
	_select_tool(0)
	_sync_phase()
	_save_game()

func _start_fishing() -> void:
	if state.stamina < 6:
		ui.toast("钓鱼需要 6 精力")
		return
	state.stamina -= 6
	fishing = true
	fish_wait = randf_range(1.0, 2.4)
	fish_time = 0
	fish_progress = 0
	fish_zone_start = randf_range(0.35, 0.6)
	fish_zone_width = 0.30 if state.active == "fishing" else 0.20
	world.direction = Vector2i.RIGHT
	ui.update_fish(true, 0, fish_zone_start, fish_zone_width)
	_play_tone(2)

func _tick_fishing(delta: float) -> void:
	if fish_wait > 0:
		fish_wait -= delta
		if fish_wait <= 0: _play_tone(4)
	else:
		fish_time += delta
		var speed = 0.95 if state.active == "fishing" else 1.3
		fish_progress = (sin(fish_time * speed * PI - PI / 2) + 1) * 0.5
		if fish_time > 5:
			fishing = false
			ui.fish_layer.hide()
			ui.toast("鱼游走了，下次再试试")
			return
	ui.update_fish(fish_wait > 0, fish_progress, fish_zone_start, fish_zone_width)

func _reel() -> void:
	if not fishing or paused:
		return
	if fish_wait > 0:
		ui.toast("水面还很安静，等鱼儿咬钩")
		return
	var caught = fish_progress >= fish_zone_start and fish_progress <= fish_zone_start + fish_zone_width
	fishing = false
	ui.fish_layer.hide()
	if caught:
		state.add_income(22)
		ui.toast("钓到一条银鳞鱼  +22 G")
		_play_tone(3)
	else:
		ui.toast("收线时机不对 · 看准绿色区域")
	action_cooldown = 0.3

func _draw() -> void:
	if fishing:
		var origin = world.player.position * 2 + Vector2(10, -18)
		var bobber = Vector2(1080, 440 + sin(Time.get_ticks_msec() * 0.005) * 2)
		draw_line(origin, origin + Vector2(16, -24), Color("9d7755"), 3)
		draw_line(origin + Vector2(16, -24), bobber, Color("f4ebcf"), 1)
		draw_circle(bobber, 3, Color("ed997d"))

func _save_game() -> void:
	if test_mode:
		return
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(SAVE_PATH, SAVE_PATH + ".bak")
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		var data = state.to_save()
		data.world = {"position":[world.player.position.x, world.player.position.y], "direction":[world.direction.x, world.direction.y], "tool":selected_tool, "fishing":fishing, "fish_wait":fish_wait, "fish_time":fish_time, "fish_progress":fish_progress, "fish_zone_start":fish_zone_start, "fish_zone_width":fish_zone_width}
		file.store_string(JSON.stringify(data))
	else:
		ui.toast("存档写入失败，请检查本地存储空间")

func _load_game() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and state.load_save(parsed):
			saved_world = parsed.get("world", {})
			return

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_game()
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(ui) and state.phase == "playing" and not paused:
		_toggle_pause()

func _tone(frequency: float) -> AudioStreamWAV:
	var sound = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var bytes = PackedByteArray()
	var samples = 2205
	bytes.resize(samples * 2)
	for i in samples:
		var t = i / 22050.0
		var envelope = pow(1.0 - i / float(samples), 2)
		var value = sin(t * frequency * TAU) * envelope * 7000
		bytes.encode_s16(i * 2, int(value))
	sound.data = bytes
	return sound

func _play_tone(which: int) -> void:
	audio.stream = tones[which]
	audio.play()

func _preview() -> void:
	await get_tree().process_frame
	_choose("canal")
	world.player.position = Vector2(302, 222)
	_select_tool(2)
	ui.toast("")
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://artifacts/farm_preview.png")
	print("PREVIEW_SAVED")
	get_tree().quit()
