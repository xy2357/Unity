extends SceneTree

const State = preload("res://scripts/farm_state.gd")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	_test_start_and_farming()
	_test_blessing_shapes()
	_test_morning_and_memory()
	_test_stage_and_seasons()
	_test_save_roundtrip()
	_test_side_activities()
	_test_phase_guards()
	if failures.is_empty():
		print("FARM_STATE_TESTS_PASSED: %d checks" % checks)
		quit(0)
	else:
		for failure in failures:
			printerr("FAIL: " + failure)
		printerr("FARM_STATE_TESTS_FAILED: %d / %d" % [failures.size(), checks])
		quit(1)

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func blank(blessing_id := "") -> State:
	var s := State.new()
	for c in s.cells:
		c.tilled = false
		c.watered = false
		c.crop = -1
	s.phase = "playing"
	s.active = blessing_id
	s.weather = "晴朗"
	return s

func count_water(s: State) -> int:
	var count := 0
	for c in s.cells:
		if c.watered:
			count += 1
	return count

func _test_start_and_farming() -> void:
	var start := State.new()
	check(start.phase == "blessing" and start.choices.size() == 3, "new farm offers three blessings before timer starts")
	check(start.cells.size() == 84, "farm contains 12 by 7 cells")
	check(not start.act(Vector2i.ZERO, Vector2i.DOWN, 0).ok, "farming is blocked before choosing a blessing")
	start.choose("harvest")
	check(start.phase == "playing" and start.active == "harvest", "choosing an offered blessing starts play")
	var s := blank()
	var p := Vector2i(2, 2)
	check(s.act(p, Vector2i.DOWN, 0).ok, "hoe opens a plot")
	check(not s.act(p, Vector2i.DOWN, 0).ok, "repeated hoe has no effect")
	check(s.stamina == 106.0, "only successful hoe consumes four stamina")
	check(s.act(p, Vector2i.DOWN, 1).ok and s.seeds == 23, "plant consumes exactly one seed")
	s.finish_day()
	check(s.cells[s.index(p)].crop == 0, "dry crops do not grow overnight")
	for growth in 3:
		s.begin_morning()
		s.phase = "playing"
		s.cells[s.index(p)].watered = true
		s.finish_day()
	check(s.cells[s.index(p)].crop == 3, "three watered nights mature a new crop")
	s.begin_morning()
	s.phase = "playing"
	var before_coins: int = s.coins
	check(s.act(p, Vector2i.DOWN, 3).ok, "mature crop can be harvested")
	check(s.coins == before_coins + 24 and s.cells[s.index(p)].crop == -1, "harvest sells exactly once and leaves empty tilled ground")
	check(not s.act(p, Vector2i.DOWN, 3).ok, "empty plot cannot be harvested twice")
	s.coins = 24
	s.seeds = 0
	check(s.buy_seeds().ok and s.seeds == 6 and s.coins == 0, "seed bundle exchanges 24 coins for six seeds")
	check(not s.buy_seeds().ok, "insufficient money cannot buy seeds")

func _test_blessing_shapes() -> void:
	var s := blank("furrow")
	var r: Dictionary = s.act(Vector2i(0, 0), Vector2i.DOWN, 0)
	check(r.ok and r.affected.size() == 2 and s.stamina == 104.0, "wide hoe clips at farm boundary and charges only valid plots")
	s = blank("canal")
	for x in 3:
		s.cells[s.index(Vector2i(x, 0))].tilled = true
	r = s.act(Vector2i.ZERO, Vector2i.RIGHT, 2)
	check(r.affected.size() == 3 and count_water(s) == 3 and s.stamina == 105.0, "canal waters the forward line with five total stamina")
	s = blank("seedline")
	for x in 2:
		s.cells[x].tilled = true
	s.seeds = 1
	r = s.act(Vector2i.ZERO, Vector2i.RIGHT, 1)
	check(r.affected.size() == 1 and s.seeds == 0 and s.stamina == 108.0, "double sow degrades to one plot when only one seed remains")
	s = blank("harvest")
	var center := Vector2i(5, 3)
	for step in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var c: Dictionary = s.cells[s.index(center + step)]
		c.tilled = true
		c.crop = 3
	r = s.act(center, Vector2i.DOWN, 3)
	check(r.affected.size() == 5 and s.coins == 180 and s.stamina == 105.0, "harvest ripple takes five mature plants with unchanged sale value")
	s = blank("rhythm")
	s.act(Vector2i.ZERO, Vector2i.DOWN, 0)
	s.act(Vector2i.ZERO, Vector2i.DOWN, 1)
	s.act(Vector2i.ZERO, Vector2i.DOWN, 2)
	check(s.stamina == 106.0 and s.rhythm.is_empty(), "three distinct tools refund five stamina without producing an energy loop")
	s = blank("furrow")
	s.stamina = 3
	r = s.act(Vector2i(2, 2), Vector2i.DOWN, 0)
	check(not r.ok and not s.cells[s.index(Vector2i(2, 2))].tilled and s.stamina == 3, "insufficient stamina leaves area action atomic")

func _test_morning_and_memory() -> void:
	var s := blank("memory")
	for x in 7:
		s.cells[x].tilled = true
		s.cells[x].crop = 0
		s.act(Vector2i(x, 0), Vector2i.DOWN, 2)
	check(s.moisture.size() == 5 and s.moisture[0] == 2, "moisture records exactly the last five manually watered plots")
	s.finish_day()
	check(count_water(s) == 5 and not s.cells[0].watered and s.cells[6].watered, "only recorded plots retain moisture into tomorrow")
	s = blank()
	for i in 10:
		s.cells[i].tilled = true
		s.cells[i].crop = 1
	s.phase = "blessing"
	s.choices = ["dew", "canal", "furrow"]
	s.choose("dew")
	check(count_water(s) == 6, "morning dew waters at most six distinct growing crops")
	s.weather = "小雨"
	s.day = 2
	for i in 20:
		s.roll_choices()
		check(not s.choices.has("dew") and s.choices.size() == 3 and s.choices[0] != s.choices[1] and s.choices[1] != s.choices[2] and s.choices[0] != s.choices[2], "rainy blessing rolls avoid useless dew and duplicates")

func _test_stage_and_seasons() -> void:
	var s := blank()
	s.day = 5
	s.stage_value = s.goal()
	var seeds_before: int = s.seeds
	var coins_before: int = s.coins
	var report: Dictionary = s.finish_day()
	check(report.won and s.day == 6 and s.stage_value == 0 and s.stage_wins == 1, "successful fifth day advances and resets stage progress")
	check(s.coins == coins_before + 45 and s.seeds == seeds_before + 9, "stage reward and daily seed grant are issued exactly once")
	s = blank()
	s.day = 5
	s.stage_value = 0
	s.finish_day()
	s.begin_morning()
	check(s.adversity and s.max_stamina == 100 and s.day == 6, "failed milestone reduces next-stage stamina without ending the run")
	for entry in [[1, 0, 1], [20, 0, 20], [21, 1, 1], [41, 2, 1], [61, 3, 1], [81, 0, 1], [1000001, 0, 1]]:
		s.day = entry[0]
		check(s.season_index() == entry[1] and s.season_day() == entry[2], "season calendar wraps for day %d" % entry[0])
	check(s.goal() == 552, "milestone target is capped for endless play")

func _test_save_roundtrip() -> void:
	var s := blank("memory")
	s.day = 22
	s.coins = 172
	s.seeds = 17
	s.time_left = 47.25
	s.cells[0].tilled = true
	s.cells[0].crop = 2
	s.act(Vector2i.ZERO, Vector2i.DOWN, 2)
	s.fed = true
	s.eggs = 2
	s.mine_hits = [3, 2, 0]
	var serialized := JSON.stringify(s.to_save())
	var decoded: Dictionary = JSON.parse_string(serialized)
	var loaded := State.new()
	check(loaded.load_save(decoded), "JSON save can load into a fresh state")
	check(loaded.day == 22 and loaded.coins == 172 and loaded.seeds == 17 and loaded.time_left == 47.25, "save restores time and economy")
	check(loaded.active == "memory" and loaded.phase == "playing" and loaded.cells[0].crop == 2 and loaded.cells[0].watered, "save restores current blessing and crop hydration")
	check(loaded.moisture.has(0) and loaded.fed and loaded.eggs == 2 and loaded.mine_hits == [3, 2, 0], "save restores pending overnight and side-activity state")
	loaded.finish_day()
	check(loaded.cells[0].watered, "moisture blessing still preserves water overnight after JSON roundtrip")
	decoded.version = 999
	check(not loaded.load_save(decoded), "unsupported save version is rejected")
	decoded.version = 1
	decoded.cells = []
	check(not loaded.load_save(decoded), "malformed farm size is rejected")
	s.finish_day()
	decoded = JSON.parse_string(JSON.stringify(s.to_save()))
	check(loaded.load_save(decoded) and loaded.phase == "summary" and loaded.summary.day == 22, "save in nightly summary restores the summary phase without replaying growth")
	var rhythm_state := blank("rhythm")
	rhythm_state.act(Vector2i.ZERO, Vector2i.DOWN, 0)
	rhythm_state.act(Vector2i.ZERO, Vector2i.DOWN, 1)
	rhythm_state.cells[1].tilled = true
	loaded.load_save(JSON.parse_string(JSON.stringify(rhythm_state.to_save())))
	var stamina_before: float = loaded.stamina
	loaded.act(Vector2i(1, 0), Vector2i.DOWN, 1)
	check(loaded.rhythm.size() == 1 and loaded.stamina == stamina_before - 2, "repeating a tool after reload resets rhythm instead of falsely granting a combo")

func _test_side_activities() -> void:
	var s := blank()
	check(s.tend_chickens().ok and s.fed and s.seeds == 23, "feeding consumes one seed for the whole flock")
	check(not s.tend_chickens().ok and s.seeds == 23, "flock cannot be fed twice in the same day")
	s.finish_day()
	s.begin_morning()
	s.phase = "playing"
	check(s.eggs == 2, "fed flock produces two eggs overnight")
	var coins_before: int = s.coins
	check(s.tend_chickens().ok and s.eggs == 0 and s.coins == coins_before + 36, "eggs are collected and sold once")
	s = blank("echo")
	for i in 3:
		s.mine(0)
	check(s.coins == 86 and s.mine_hits == [3, 1, 0] and s.stamina == 95, "mining sells one ore and cracks the adjacent vein")
	check(not s.mine(0).ok and s.coins == 86, "depleted vein cannot pay out twice")
	s.finish_day()
	s.begin_morning()
	check(s.mine_hits == [0, 0, 0], "ore veins refresh next morning")

func _test_phase_guards() -> void:
	var s := blank()
	s.phase = "blessing"
	check(not s.tend_chickens().ok and not s.fed, "animal interaction is blocked outside active play")
	check(not s.mine(0).ok and s.mine_hits[0] == 0, "mining is blocked outside active play")
	s.phase = "playing"
	s.finish_day()
	var saved_day: int = s.day
	var saved_seeds: int = s.seeds
	s.finish_day()
	check(s.day == saved_day and s.seeds == saved_seeds, "duplicate end-day calls do not advance or reward twice")
