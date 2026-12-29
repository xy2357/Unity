@tool
class_name FarmState
extends RefCounted

const COLS = 12
const ROWS = 7
const DAY_SECONDS = 90.0
const SEASON_DAYS = 20
const SAVE_VERSION = 1
const BLESSINGS = [
	{"id":"canal", "name":"引水成渠", "tag":"水流 · 站位", "icon":"≈", "desc":"水流沿面朝方向穿过 3 格耕地。\n浇得越整齐，越节省精力。", "rule":"浇 1 / 2 / 3 格消耗 3 / 4 / 5 精力"},
	{"id":"furrow", "name":"宽刃开垦", "tag":"土地 · 布局", "icon":"≡", "desc":"锄头横向展开，同时开垦左右两格。\n把荒地变成一条完整的田垄。", "rule":"开垦 1 / 2 / 3 格消耗 4 / 6 / 8 精力"},
	{"id":"seedline", "name":"双行播种", "tag":"播种 · 路线", "icon":"✦", "desc":"沿面朝方向，顺手种下相邻的一格。\n准备好连续耕地，种子仍正常消耗。", "rule":"两格共消耗 3 精力、2 颗种子"},
	{"id":"harvest", "name":"丰收涟漪", "tag":"收成 · 时机", "icon":"✳", "desc":"采收时，连带收起十字范围内的成熟作物。\n让作物一起成熟，再收获整片喜悦。", "rule":"最多采收 5 株，售价不变"},
	{"id":"dew", "name":"晨露唤醒", "tag":"照料 · 准备", "icon":"◇", "desc":"晨露落在 6 株缺水幼苗上。\n今天可以把精力用在别的事情上。", "rule":"优先照料未成熟作物；雨天不出现"},
	{"id":"rhythm", "name":"农具节拍", "tag":"劳作 · 连招", "icon":"♫", "desc":"连续成功使用 3 种不同农具，恢复精力。\n重复农具会重新开始这一段节拍。", "rule":"每次完成恢复 5 精力"},
	{"id":"memory", "name":"湿土留痕", "tag":"水流 · 明日", "icon":"◈", "desc":"最后 5 格亲手浇过的田地，会把水分留到明天。\n在今天的路线里，提前安排明天。", "rule":"仅保留最后 5 格，田间会有蓝色标记"},
	{"id":"echo", "name":"矿脉共鸣", "tag":"采矿 · 顺序", "icon":"◆", "desc":"敲碎矿石时，让相邻矿点裂开一道缝。\n沿着裂缝采集，少挥一次镐。", "rule":"只影响尚未采完的邻近矿点"},
	{"id":"fishing", "name":"静水回声", "tag":"钓鱼 · 技巧", "icon":"〰", "desc":"鱼咬钩后的收线窗口更长，浮标移动更慢。\n把握时机，收起河水赠予的礼物。", "rule":"成功窗口扩大；单条鱼的价值不变"}
]

var cells: Array = []
var day = 1
var coins = 60
var seeds = 24
var stamina = 110.0
var max_stamina = 110.0
var time_left = DAY_SECONDS
var stage_value = 0
var lifetime_value = 0
var stage_wins = 0
var adversity = false
var weather = "晴朗"
var active = ""
var phase = "blessing"
var choices: Array = []
var rhythm: Array = []
var moisture: Array = []
var fed = false
var eggs = 0
var mine_hits: Array = [0, 0, 0]
var daily_earned = 0
var daily_harvest = 0
var summary: Dictionary = {}
var rng = RandomNumberGenerator.new()

func _init() -> void:
	rng.randomize()
	new_game()

func new_game() -> void:
	day = 1
	coins = 60
	seeds = 24
	stage_value = 0
	lifetime_value = 0
	stage_wins = 0
	adversity = false
	eggs = 0
	fed = false
	summary.clear()
	cells.clear()
	for y in ROWS:
		for x in COLS:
			cells.append({"tilled":false, "watered":false, "crop":-1, "kind":0})
	for y in 2:
		for x in 4:
			var cell: Dictionary = cells[index(Vector2i(x + 3, y + 2))]
			cell.tilled = true
			cell.crop = 3 if y == 0 else 1
	for x in 4:
		cells[index(Vector2i(x + 3, 4))].tilled = true
	begin_morning()

func season_index() -> int:
	return int((day - 1) / SEASON_DAYS) % 4

func season_name() -> String:
	return ["春", "夏", "秋", "冬"][season_index()]

func season_day() -> int:
	return (day - 1) % SEASON_DAYS + 1

func goal() -> int:
	return 120 + mini(int((day - 1) / 5), 12) * 36

func days_remaining() -> int:
	return 5 - (day - 1) % 5

func index(p: Vector2i) -> int:
	return p.y * COLS + p.x if p.x >= 0 and p.x < COLS and p.y >= 0 and p.y < ROWS else -1

func blessing(id: String) -> Dictionary:
	for b in BLESSINGS:
		if b.id == id:
			return b
	return {}

func begin_morning() -> void:
	phase = "blessing"
	time_left = DAY_SECONDS
	active = ""
	max_stamina = 100.0 if adversity else 110.0
	stamina = max_stamina
	rhythm.clear()
	moisture.clear()
	mine_hits = [0, 0, 0]
	fed = false
	daily_earned = 0
	daily_harvest = 0
	weather = "小雨" if day > 1 and rng.randf() < 0.22 else "晴朗"
	if weather == "小雨":
		for cell in cells:
			if cell.tilled:
				cell.watered = true
	roll_choices()

func roll_choices() -> void:
	var pool: Array = []
	var thirsty = 0
	for cell in cells:
		if cell.crop >= 0 and cell.crop < 3 and not cell.watered:
			thirsty += 1
	for b in BLESSINGS:
		if b.id == "dew" and (weather == "小雨" or thirsty == 0):
			continue
		pool.append(b.id)
	choices.clear()
	if day == 1:
		choices = ["canal", "furrow", "harvest"]
		return
	for i in 3:
		var n = rng.randi_range(0, pool.size() - 1)
		choices.append(pool[n])
		pool.remove_at(n)

func choose(id: String) -> void:
	if phase != "blessing" or not choices.has(id):
		return
	active = id
	phase = "playing"
	if active == "dew":
		var candidates: Array = []
		for i in cells.size():
			if cells[i].crop >= 0 and cells[i].crop < 3 and not cells[i].watered:
				candidates.append(i)
		for i in mini(6, candidates.size()):
			var n = rng.randi_range(0, candidates.size() - 1)
			cells[candidates[n]].watered = true
			candidates.remove_at(n)

func result(message: String, ok: bool = false, affected: Array = []) -> Dictionary:
	return {"message":message, "ok":ok, "affected":affected}

func act(p: Vector2i, direction: Vector2i, tool: int) -> Dictionary:
	if phase != "playing" or index(p) < 0:
		return result("走近田地，再使用农具")
	var targets: Array = [p]
	if tool == 0 and active == "furrow":
		var side = Vector2i(-direction.y, direction.x)
		targets.append(p + side)
		targets.append(p - side)
	if tool == 1 and active == "seedline":
		targets.append(p + direction)
	if tool == 2 and active == "canal":
		targets.append(p + direction)
		targets.append(p + direction * 2)
	if tool == 3 and active == "harvest":
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			targets.append(p + step)
	var valid: Array = []
	for pos in targets:
		var i = index(pos)
		if i < 0:
			continue
		var c: Dictionary = cells[i]
		if (tool == 0 and not c.tilled) or (tool == 1 and c.tilled and c.crop < 0) or (tool == 2 and c.tilled and not c.watered) or (tool == 3 and c.crop >= 3):
			valid.append(i)
	if valid.is_empty():
		return result(["这里已经开垦好了", "先锄出一格空田地", "这片田地不需要浇水", "等待作物成熟后采收"][tool])
	if tool == 1:
		if seeds == 0:
			return result("种子不足 · 到补给箱购买")
		valid.resize(mini(valid.size(), seeds))
	var cost = [4, 2, 3, 1][tool]
	if valid.size() > 1:
		cost += (valid.size() - 1) * (2 if tool == 0 else 1)
	if stamina < cost:
		return result("精力不足，回屋歇息吧")
	stamina -= cost
	for i in valid:
		var c: Dictionary = cells[i]
		match tool:
			0:
				c.tilled = true
				c.watered = weather == "小雨"
			1:
				c.crop = 0
				c.kind = season_index()
				seeds -= 1
			2:
				c.watered = true
				if active == "memory":
					moisture.erase(i)
					moisture.append(i)
					if moisture.size() > 5:
						moisture.pop_front()
			3:
				c.crop = -1
				add_income(24)
				daily_harvest += 1
	var bonus = ""
	if active == "rhythm":
		if rhythm.has(tool):
			rhythm.clear()
		rhythm.append(tool)
		if rhythm.size() == 3:
			stamina = minf(stamina + 5, max_stamina)
			rhythm.clear()
			bonus = " · 节拍完成 +5 精力"
	var message = ["开垦", "播种", "浇灌", "采收"][tool] + " %d 格" % valid.size() + bonus
	if tool == 3:
		message += "  +%d G" % (24 * valid.size())
	return result(message, true, valid)

func add_income(amount: int) -> void:
	coins += amount
	stage_value += amount
	lifetime_value += amount
	daily_earned += amount

func buy_seeds() -> Dictionary:
	if phase != "playing":
		return result("")
	if coins < 24:
		return result("需要 24 G · 每天也会收到 3 颗种子")
	coins -= 24
	seeds += 6
	return result("补给送达 · 6 颗种子", true)

func tend_chickens() -> Dictionary:
	if phase != "playing":
		return result("先开始今天的经营")
	if eggs > 0:
		var amount = eggs * 18
		eggs = 0
		add_income(amount)
		return result("收取鸡蛋  +%d G" % amount, true)
	if fed:
		return result("鸡群已经吃饱了 · 明天会下蛋")
	if seeds < 1:
		return result("喂食需要 1 颗种子")
	seeds -= 1
	fed = true
	return result("撒下谷物 · 两只小鸡开心地啄食", true)

func mine(which: int) -> Dictionary:
	if phase != "playing" or which < 0 or which >= mine_hits.size():
		return result("先开始今天的经营")
	if mine_hits[which] >= 3:
		return result("这个矿点采完了 · 明天刷新")
	if stamina < 5:
		return result("采矿需要 5 精力")
	stamina -= 5
	mine_hits[which] += 1
	if mine_hits[which] >= 3:
		add_income(26)
		if active == "echo":
			for other in 3:
				if absi(which - other) == 1 and mine_hits[other] < 2:
					mine_hits[other] += 1
		return result("矿石入袋  +26 G", true)
	return result("岩石出现裂痕  %d / 3" % mine_hits[which], true)

func finish_day() -> Dictionary:
	if phase != "playing":
		return summary
	var ended_day = day
	var grown = 0
	for i in cells.size():
		var c: Dictionary = cells[i]
		if c.crop >= 0 and c.crop < 3 and c.watered:
			c.crop += 1
			grown += 1
		c.watered = active == "memory" and moisture.has(i) and c.watered
	if fed:
		eggs = mini(eggs + 2, 8)
	var stage_text = "距离本阶段结算还剩 %d 天" % (days_remaining() - 1)
	var won = false
	if day % 5 == 0:
		won = stage_value >= goal()
		adversity = not won
		if won:
			coins += 45
			seeds += 6
			stage_wins += 1
			stage_text = "阶段完成！奖励 45 G + 6 颗种子"
		else:
			stage_text = "目标未达成 · 下一阶段精力上限 -10，可继续经营"
		stage_value = 0
	seeds += 3
	day += 1
	summary = {"day":ended_day, "grown":grown, "earned":daily_earned, "harvest":daily_harvest, "stage":stage_text, "won":won}
	phase = "summary"
	active = ""
	return summary

func to_save() -> Dictionary:
	return {"version":SAVE_VERSION,"day":day,"coins":coins,"seeds":seeds,"stamina":stamina,"max_stamina":max_stamina,"time_left":time_left,"stage_value":stage_value,"lifetime_value":lifetime_value,"stage_wins":stage_wins,"adversity":adversity,"weather":weather,"active":active,"phase":phase,"choices":choices,"rhythm":rhythm,"moisture":moisture,"fed":fed,"eggs":eggs,"mine_hits":mine_hits,"daily_earned":daily_earned,"daily_harvest":daily_harvest,"summary":summary,"cells":cells}

func load_save(data: Dictionary) -> bool:
	if data.get("version", 0) != SAVE_VERSION or not data.get("cells") is Array or data.cells.size() != COLS * ROWS:
		return false
	for c in data.cells:
		if not c is Dictionary or not c.has_all(["tilled", "watered", "crop", "kind"]):
			return false
	for key in to_save().keys():
		if key != "version" and data.has(key):
			if key in ["day", "coins", "seeds", "stage_value", "lifetime_value", "stage_wins", "eggs", "daily_earned", "daily_harvest"]:
				set(key, int(data[key]))
			else:
				set(key, data[key])
	day = maxi(day, 1)
	for values in [moisture, rhythm, mine_hits]:
		for i in values.size():
			values[i] = int(values[i])
	for cell in cells:
		cell.crop = int(cell.crop)
		cell.kind = int(cell.kind)
	stamina = clampf(stamina, 0.0, max_stamina)
	if phase not in ["blessing", "playing", "summary"]:
		begin_morning()
	return true
