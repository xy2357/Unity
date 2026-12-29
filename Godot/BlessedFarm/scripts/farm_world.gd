@tool
class_name FarmWorld
extends Node2D

signal action_requested(cell: Vector2i)
signal interact_requested(zone: String, which: int)

const FIELD = Vector2(224, 140)
const TILE = 16
const GRASS = preload("res://assets/sprout_lands/Tilesets/Grass.png")
const DIRT = preload("res://assets/sprout_lands/Tilesets/Tilled Dirt.png")
const WATER = preload("res://assets/sprout_lands/Tilesets/Water.png")
const HOUSE = preload("res://assets/sprout_lands/Tilesets/Wooden House.png")
const TREES = preload("res://assets/sprout_lands/Objects/Basic Grass Biom things 1.png")
const PLANTS = preload("res://assets/sprout_lands/Objects/Basic Plants.png")
const COOP = preload("res://assets/sprout_lands/Objects/Free_Chicken_House.png")
const FARMER = preload("res://assets/sprout_lands/Characters/Farmer.png")
const ACTIONS = preload("res://assets/sprout_lands/Characters/Basic Charakter Actions.png")
const CHICKEN = preload("res://assets/sprout_lands/Characters/Free Chicken Sprites.png")
const FENCES = preload("res://assets/sprout_lands/Tilesets/Fences.png")

var model: FarmState
var player: CharacterBody2D
var visual: Sprite2D
var direction = Vector2i.DOWN
var selected_tool = 0
var enabled = false
var walk_time = 0.0
var anim_time = 0.0
var tool_anim = 0.0
var cursor = Vector2i(-1, -1)
var target_zone = ""
var target_which = 0
var particles: Array = []
var blockers: Array = []
var decorations: Array = []
var mouse_target = false
var tap_direction = Vector2.ZERO
var tap_time = 0.0

func _ready() -> void:
	if model == null:
		model = FarmState.new()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_ground()
	_build_decorations()
	player = CharacterBody2D.new()
	player.name = "CatFarmer"
	player.position = Vector2(304, 266)
	player.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_child(player)
	var shape = CollisionShape2D.new()
	var circle = CircleShape2D.new()
	circle.radius = 4.5
	shape.shape = circle
	player.add_child(shape)
	visual = Sprite2D.new()
	visual.name = "AnimatedVisual"
	visual.texture = FARMER
	visual.region_enabled = true
	visual.region_rect = Rect2(0, 0, 48, 48)
	visual.position.y = -9
	player.add_child(visual)
	player.z_index = 8
	_make_blocker(Rect2(114, 81, 62, 50))
	_make_blocker(Rect2(108, 222, 38, 25))
	_make_blocker(Rect2(511, 146, 117, 132))
	_make_blocker(Rect2(491, 158, 21, 48))
	_make_blocker(Rect2(491, 236, 21, 25))
	for p in [Vector2(451, 101), Vector2(475, 104), Vector2(499, 100)]:
		_make_blocker(Rect2(p - Vector2(6, 5), Vector2(12, 10)))

func _build_ground() -> void:
	var tiles = TileSet.new()
	tiles.tile_size = Vector2i(16, 16)
	var atlas = TileSetAtlasSource.new()
	atlas.texture = GRASS
	atlas.texture_region_size = Vector2i(16, 16)
	atlas.create_tile(Vector2i(2, 4))
	for x in 3:
		atlas.create_tile(Vector2i(x, 0))
	tiles.add_source(atlas, 0)
	var ground = TileMapLayer.new()
	ground.name = "GrassTileMap"
	ground.tile_set = tiles
	for y in 23:
		for x in 40:
			var seed_value = (x * 71 + y * 29) % 11
			var tile = Vector2i(seed_value, 0) if seed_value < 3 else Vector2i(2, 4)
			ground.set_cell(Vector2i(x, y), 0, tile)
	ground.z_index = -10
	add_child(ground)

func _build_decorations() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 9071
	for x in range(16, 640, 25):
		decorations.append({"p":Vector2(x, 43 + rng.randi_range(-8, 8)), "rect":Rect2(16 if x % 3 else 48, 0, 32, 32)})
		decorations.append({"p":Vector2(x, 333 + rng.randi_range(-6, 9)), "rect":Rect2(16 if x % 2 else 48, 0, 32, 32)})
	for y in range(72, 326, 26):
		decorations.append({"p":Vector2(27 + rng.randi_range(-9, 9), y), "rect":Rect2(16, 0, 32, 32)})
		decorations.append({"p":Vector2(625 + rng.randi_range(-6, 6), y), "rect":Rect2(48, 0, 32, 32)})
	for p in [Vector2(81, 158), Vector2(188, 86), Vector2(183, 240), Vector2(436, 273), Vector2(459, 67), Vector2(548, 89), Vector2(93, 286)]:
		decorations.append({"p":p, "rect":Rect2(16, 0, 32, 32)})

func _make_blocker(rect: Rect2) -> void:
	var body = StaticBody2D.new()
	body.position = rect.get_center()
	var collider = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = rect.size
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	blockers.append(rect)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_instance_valid(player):
		return
	var movement = Vector2.ZERO
	if enabled:
		movement = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if movement == Vector2.ZERO and tap_time > 0:
			movement = tap_direction
		if movement.length_squared() > 0.01:
			if absf(movement.x) > absf(movement.y):
				direction = Vector2i(signi(int(movement.x * 10)), 0)
			else:
				direction = Vector2i(0, signi(int(movement.y * 10)))
			mouse_target = false
			walk_time += delta
		else:
			walk_time = 0.0
	tap_time = maxf(0, tap_time - delta)
	player.velocity = movement * 82.0 * global_scale
	player.move_and_slide()
	player.position = player.position.clamp(Vector2(56, 66), Vector2(603, 302))
	_update_target()
	_update_animation(movement.length_squared() > 0.01)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not enabled or not event is InputEventKey or not event.pressed or event.echo:
		return
	# Preserve a very quick tap until the physics loop has had time to see it.
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		if event.is_action_pressed(action):
			tap_direction = {"move_left":Vector2.LEFT,"move_right":Vector2.RIGHT,"move_up":Vector2.UP,"move_down":Vector2.DOWN}[action]
			tap_time = 0.045
			break

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	anim_time += delta
	tool_anim = maxf(0.0, tool_anim - delta)
	for p in particles:
		p.life -= delta
		p.pos += p.velocity * delta
	particles = particles.filter(func(p): return p.life > 0)
	queue_redraw()

func _update_animation(moving: bool) -> void:
	var row = 0
	if direction == Vector2i.UP: row = 1
	elif direction == Vector2i.LEFT: row = 2
	elif direction == Vector2i.RIGHT: row = 3
	visual.texture = ACTIONS if tool_anim > 0 and selected_tool in [0, 2] else FARMER
	if visual.texture == ACTIONS:
		var action_row = row + (8 if selected_tool == 2 else 0)
		visual.region_rect = Rect2((1 if tool_anim < 0.15 else 0) * 48, action_row * 48, 48, 48)
	else:
		var frame = 1 + int(walk_time * 9) % 3 if moving else 0
		visual.region_rect = Rect2(frame * 48, row * 48, 48, 48)

func _update_target() -> void:
	target_zone = ""
	if player.position.distance_to(Vector2(140, 139)) < 23:
		target_zone = "home"
	elif player.position.distance_to(Vector2(162, 168)) < 22:
		target_zone = "shop"
	elif player.position.distance_to(Vector2(131, 261)) < 25:
		target_zone = "coop"
	elif player.position.distance_to(Vector2(487, 220)) < 23:
		target_zone = "fish"
	else:
		for i in 3:
			if player.position.distance_to(Vector2(451 + i * 24, 104)) < 24:
				target_zone = "mine"
				target_which = i
				break
	if not mouse_target:
		cursor = cell_at(player.position + Vector2(direction) * 13)

func cell_at(pos: Vector2) -> Vector2i:
	var local = (pos - FIELD) / TILE
	return Vector2i(floori(local.x), floori(local.y))

func cell_center(cell: Vector2i) -> Vector2:
	return FIELD + Vector2(cell) * TILE + Vector2(8, 8)

func click_world(pos: Vector2) -> void:
	cursor = cell_at(pos)
	mouse_target = true
	if model.index(cursor) >= 0:
		if player.position.distance_to(cell_center(cursor)) <= 29:
			action_requested.emit(cursor)
		else:
			action_requested.emit(Vector2i(-1, -1))

func interact() -> void:
	if not target_zone.is_empty():
		interact_requested.emit(target_zone, target_which)
	else:
		action_requested.emit(cursor)

func emit_particles(indices: Array, color: Color) -> void:
	tool_anim = 0.3
	for i in indices:
		var center = cell_center(Vector2i(int(i) % FarmState.COLS, int(i) / FarmState.COLS))
		for n in 6:
			particles.append({"pos":center, "velocity":Vector2(randf_range(-18, 18), randf_range(-30, -10)), "life":randf_range(0.25, 0.55), "color":color})

func context_text() -> String:
	match target_zone:
		"home": return "E  回屋歇息 · 结束今天"
		"shop": return "E  补给箱 · 24 G / 6 颗种子"
		"coop": return "E  收取鸡蛋" if model.eggs > 0 else ("小鸡已经吃饱了" if model.fed else "E  喂鸡 · 1 颗种子")
		"fish": return "E  抛竿 · 6 精力"
		"mine": return "E  采矿 · 5 精力"
	return "空格 / E 使用农具 · 也可点击身边田格"

func _draw() -> void:
	if model == null:
		return
	# A single pixel scale is shared by terrain, props and the character.
	var season = model.season_index()
	var tint = [Color.WHITE, Color(0.96, 1.0, 0.80), Color(1.0, 0.80, 0.60), Color(0.85, 0.95, 1.0)][season]
	if season > 0:
		draw_rect(Rect2(0, 0, 640, 360), [Color.TRANSPARENT, Color(0.72, 0.80, 0.20, 0.15), Color(0.86, 0.49, 0.20, 0.3), Color(0.89, 0.96, 1, 0.7)][season])
	_draw_path(Rect2(137, 128, 16, 157))
	_draw_path(Rect2(145, 260, 341, 18))
	_draw_path(Rect2(188, 108, 257, 16))
	_draw_path(Rect2(429, 112, 14, 159))
	_draw_pond()
	_draw_house()
	draw_texture(COOP, Vector2(104, 207))
	_draw_shop()
	_draw_fence(Vector2(99, 249), 5)
	_draw_fence(Vector2(220, 132), 13)
	_draw_fence(Vector2(220, 256), 5)
	_draw_fence(Vector2(347, 256), 5)
	# One connected field: uncultivated cells blend into the grass.
	for y in FarmState.ROWS:
		for x in FarmState.COLS:
			var i = y * FarmState.COLS + x
			var cell: Dictionary = model.cells[i]
			var pos = FIELD + Vector2(x, y) * TILE
			if cell.tilled:
				var soil_tint = Color(0.62, 0.70, 0.82) if cell.watered else Color.WHITE
				var left = _tilled_at(Vector2i(x - 1, y))
				var right = _tilled_at(Vector2i(x + 1, y))
				var up = _tilled_at(Vector2i(x, y - 1))
				var down = _tilled_at(Vector2i(x, y + 1))
				var sx = 0 if not left else (32 if not right else 16)
				var sy = 0 if not up else (32 if not down else 16)
				draw_texture_rect_region(DIRT, Rect2(pos, Vector2(16, 16)), Rect2(sx, sy, 16, 16), soil_tint)
			else:
				draw_rect(Rect2(pos + Vector2(2, 2), Vector2(12, 12)), Color(0.3, 0.47, 0.21, 0.07))
			if cell.crop >= 0:
				var stage = mini(int(cell.crop), 3)
				var plant_row = int(cell.kind) % 2
				draw_texture_rect_region(PLANTS, Rect2(pos - Vector2(0, 2), Vector2(16, 16)), Rect2((stage + 1) * 16, plant_row * 16, 16, 16))
				if stage == 3 and sin(anim_time * 3 + i) > 0.85:
					draw_circle(pos + Vector2(12, 1), 1, Color("fff6ac"))
			if model.active == "memory" and model.moisture.has(i):
				draw_rect(Rect2(pos + Vector2(5, 13), Vector2(6, 1)), Color("91e3f3"))
	for d in decorations:
		draw_texture_rect_region(TREES, Rect2(d.p - Vector2(16, 27), Vector2(32, 32)), d.rect, tint)
	_draw_chickens()
	_draw_mines()
	# Ground shadows sit under sprites, without moving the character root.
	if is_instance_valid(player):
		draw_ellipse_shadow(player.position, Vector2(7, 3))
	if enabled and model.index(cursor) >= 0 and is_instance_valid(player):
		var close = player.position.distance_to(cell_center(cursor)) <= 29
		var footprint: Array = [cursor]
		if selected_tool == 0 and model.active == "furrow":
			var side = Vector2i(-direction.y, direction.x)
			footprint.append(cursor + side)
			footprint.append(cursor - side)
		elif selected_tool == 2 and model.active == "canal":
			footprint.append(cursor + direction)
			footprint.append(cursor + direction * 2)
		elif selected_tool == 1 and model.active == "seedline":
			footprint.append(cursor + direction)
		elif selected_tool == 3 and model.active == "harvest":
			for step in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				footprint.append(cursor + step)
		for cell in footprint:
			if model.index(cell) < 0: continue
			var rect = Rect2(FIELD + Vector2(cell) * TILE, Vector2(16, 16))
			draw_rect(rect, Color(1, 1, 0.75, 0.16) if close else Color(1, 0.5, 0.4, 0.12))
			draw_rect(rect, Color("fff5bd") if close else Color("cc8a78"), false, 1)
	for p in particles:
		draw_rect(Rect2(p.pos, Vector2(2, 2)), Color(p.color, minf(p.life * 3, 1)))
	if model.weather == "小雨":
		for n in 70:
			var pos = Vector2(fmod(n * 97.0 - anim_time * 35, 640), fmod(n * 61.0 + anim_time * 160, 360))
			draw_line(pos, pos + Vector2(-2, 5), Color(0.7, 0.86, 1, 0.48), 1)
	if season == 3:
		for n in 40:
			draw_circle(Vector2(fposmod(n * 87.0 + sin(anim_time + n) * 8, 640), fposmod(n * 39 + anim_time * 12, 360)), 1, Color(1, 1, 1, 0.7))

func draw_ellipse_shadow(pos: Vector2, size: Vector2) -> void:
	draw_set_transform(pos, 0, size)
	draw_circle(Vector2.ZERO, 1, Color(0.2, 0.34, 0.24, 0.23))
	draw_set_transform(Vector2.ZERO)

func _tilled_at(cell: Vector2i) -> bool:
	var i = model.index(cell)
	return i >= 0 and model.cells[i].tilled

func _draw_path(rect: Rect2) -> void:
	draw_rect(rect, Color("cfbb83"))
	draw_line(rect.position, rect.position + Vector2(rect.size.x, 0), Color("e7d498"))
	for x in range(int(rect.position.x) + 3, int(rect.end.x), 9):
		for y in range(int(rect.position.y) + 3, int(rect.end.y), 11):
			draw_rect(Rect2(x, y, 2, 1), Color("bca575"))

func _draw_pond() -> void:
	draw_rect(Rect2(489, 145, 131, 130), Color("a5c07b"))
	draw_rect(Rect2(493, 149, 123, 122), Color("f4dfac"))
	var frame = int(anim_time * 3) % 4
	for y in range(153, 266, 16):
		for x in range(497, 610, 16):
			draw_texture_rect_region(WATER, Rect2(x, y, 16, 16), Rect2(frame * 16, 0, 16, 16))
	for y in range(207, 235, 5):
		draw_rect(Rect2(473, y, 55, 4), Color("b58663"))
		draw_line(Vector2(475, y), Vector2(526, y), Color("e3c69b"))
	for pos in [Vector2(480, 207), Vector2(523, 207), Vector2(480, 230), Vector2(523, 230)]:
		draw_rect(Rect2(pos, Vector2(3, 7)), Color("845f4d"))
	for p in [Vector2(549, 169), Vector2(589, 234), Vector2(570, 253)]:
		draw_circle(p, 4, Color("9bcb87"))
		draw_line(p, p + Vector2(4, -1), Color("6c9a6c"))

func _draw_house() -> void:
	# Shingled roof from the atlas; a readable wooden facade beneath it.
	draw_rect(Rect2(111, 96, 66, 39), Color("836452"))
	draw_rect(Rect2(114, 97, 60, 35), Color("ddbe8c"))
	for y in range(101, 133, 6):
		draw_line(Vector2(115, y), Vector2(173, y), Color("c59c70"))
	for y in 3:
		for x in 5:
			var atlas_x = 64 if x == 0 else (96 if x == 4 else 80)
			var atlas_y = [0, 16, 64][y]
			draw_texture_rect_region(HOUSE, Rect2(103 + x * 16, 59 + y * 16, 16, 16), Rect2(atlas_x, atlas_y, 16, 16))
	draw_rect(Rect2(135, 108, 17, 27), Color("806250"))
	draw_rect(Rect2(137, 110, 13, 23), Color("ac805b"))
	draw_line(Vector2(142, 111), Vector2(142, 132), Color("926948"))
	draw_rect(Rect2(146, 121, 2, 2), Color("f2d898"))
	for x in [117, 157]:
		draw_rect(Rect2(x, 107, 13, 12), Color("8f7157"))
		draw_rect(Rect2(x + 2, 109, 9, 8), Color("a5d2ca"))
		draw_line(Vector2(x + 6, 109), Vector2(x + 6, 117), Color("eddbb1"))
	draw_texture_rect_region(HOUSE, Rect2(136, 130, 16, 16), Rect2(0, 64, 16, 16))
	for n in 3:
		var drift = fposmod(anim_time * 8 + n * 8, 28)
		draw_circle(Vector2(121 + sin(drift * 0.2) * 3, 60 - drift), 3 + drift * 0.05, Color(1, 0.98, 0.9, (1.0 - drift / 28.0) * 0.34))

func _draw_shop() -> void:
	draw_rect(Rect2(154, 151, 18, 19), Color("906448"))
	draw_rect(Rect2(152, 150, 22, 5), Color("bd9266"))
	draw_rect(Rect2(156, 156, 14, 10), Color("dfb778"))
	draw_texture_rect_region(PLANTS, Rect2(155, 150, 16, 16), Rect2(0, 0, 16, 16))

func _draw_fence(pos: Vector2, length: int) -> void:
	for i in length:
		var p = pos + Vector2(i * 16, 0)
		var sx = 16 if i == 0 else (48 if i == length - 1 else 32)
		draw_texture_rect_region(FENCES, Rect2(p, Vector2(16, 16)), Rect2(sx, 48, 16, 16))

func _draw_chickens() -> void:
	for i in 2:
		var p = Vector2(111 + i * 28, 270 + i * 10) + Vector2(sin(anim_time * 0.5 + i) * 8, cos(anim_time * 0.4 + i) * 3)
		draw_ellipse_shadow(p + Vector2(8, 13), Vector2(5, 2))
		draw_texture_rect_region(CHICKEN, Rect2(p, Vector2(16, 16)), Rect2((int(anim_time * 3) % 2) * 16, 0, 16, 16))
	if model.eggs > 0:
		draw_circle(Vector2(127, 239), 3, Color("fff6d9"))
		draw_circle(Vector2(134, 239), 3, Color("fff6d9"))
	if model.fed:
		for i in 7:
			draw_rect(Rect2(120 + i * 4, 278 + (i % 3) * 2, 1, 1), Color("e9be64"))

func _draw_mines() -> void:
	for i in 3:
		var p = Vector2(443 + i * 24, 92)
		if model.mine_hits[i] >= 3:
			draw_rect(Rect2(p + Vector2(3, 10), Vector2(9, 3)), Color("9a9e85"))
		else:
			draw_texture_rect_region(TREES, Rect2(p, Vector2(16, 16)), Rect2(128, 16, 16, 16))
			draw_rect(Rect2(p + Vector2(5, 4), Vector2(4, 3)), Color("99d1d7"))
			if model.mine_hits[i] > 0:
				draw_line(p + Vector2(8, 2), p + Vector2(6, 12), Color("5c6970"), 1)
