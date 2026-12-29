class_name FarmUI
extends CanvasLayer

signal tool_selected(tool: int)
signal blessing_selected(id: String)
signal rest_requested
signal continue_requested
signal supplies_requested
signal pause_requested
signal restart_requested
signal reel_requested

const INK = Color("243e37")
const PAPER = Color("f4eed6")
const MUTED = Color("9fbba5")
const GOLD = Color("e1bf75")
const ACCENTS = [Color("8ed0bb"), Color("dcbb81"), Color("c6c878")]

var root: Control
var calendar: Label
var clock_label: Label
var money: Label
var seed_label: Label
var goal_label: Label
var goal_bar: ProgressBar
var energy_bar: ProgressBar
var energy_label: Label
var blessing_title: Label
var blessing_desc: Label
var context_label: Label
var toast_label: Label
var hint_label: Label
var rest_button: Button
var supply_button: Button
var tools: Array = []
var overlay: Control
var modal: PanelContainer
var modal_content: VBoxContainer
var fish_layer: Control
var fish_track: ColorRect
var fish_zone: ColorRect
var fish_marker: ColorRect
var fish_label: Label
var toast_time = 0.0
var reset_armed = false
var shown_tool = -1

func _ready() -> void:
	layer = 10
	root = Control.new()
	root.name = "HUD"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.theme = make_theme()
	_build_hud()
	_build_overlay()
	_build_fishing()

func make_theme() -> Theme:
	var theme = Theme.new()
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	theme.default_font = font
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "Button", PAPER)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("708d7e"))
	theme.set_stylebox("normal", "Button", box(Color("385d4d"), Color("648571"), 7))
	theme.set_stylebox("hover", "Button", box(Color("52775b"), GOLD, 7))
	theme.set_stylebox("pressed", "Button", box(GOLD, Color("f0dca4"), 7))
	theme.set_stylebox("disabled", "Button", box(Color("30473d"), Color("526252"), 7))
	theme.set_stylebox("focus", "Button", box(Color.TRANSPARENT, GOLD, 7))
	return theme

func box(fill: Color, border: Color = Color("547563"), radius: int = 8) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.shadow_color = Color(0.07, 0.13, 0.10, 0.24)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 4)
	return style

func panel(rect: Rect2, parent: Node = root, fill: Color = INK) -> PanelContainer:
	var p = PanelContainer.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", box(fill))
	parent.add_child(p)
	return p

func column(parent: Node, gap: int = 8) -> VBoxContainer:
	var c = VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	parent.add_child(c)
	return c

func row(parent: Node, gap: int = 14) -> HBoxContainer:
	var r = HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	parent.add_child(r)
	return r

func label(text: String, parent: Node, font_size: int = 18, color: Color = PAPER) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func button(text: String, parent: Node, callback: Callable, min_size: Vector2 = Vector2(0, 44)) -> Button:
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func bar(parent: Node, color: Color, height: float) -> ProgressBar:
	var b = ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size.y = height
	b.add_theme_stylebox_override("background", box(Color("182f29"), Color("182f29"), 3))
	b.add_theme_stylebox_override("fill", box(color, color, 3))
	parent.add_child(b)
	return b

func _build_hud() -> void:
	var cal = column(panel(Rect2(20, 16, 278, 80)), 2)
	var top = row(cal)
	calendar = label("春 01 · 第 1 天", top, 22)
	calendar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clock_label = label("01:30", top, 26, GOLD)
	label("晨露农场    /    MORNINGDEW", cal, 12, MUTED)
	var goal = column(panel(Rect2(310, 16, 350, 80)), 8)
	goal_label = label("五日订单 · 0 / 120 G", goal, 16)
	goal_bar = bar(goal, GOLD, 10)
	var stats = column(panel(Rect2(672, 16, 360, 80)), 5)
	var stats_top = row(stats)
	money = label("60 G", stats_top, 22, GOLD)
	money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_label = label("种子 24", stats_top, 17)
	energy_label = label("精力 110", stats_top, 14, MUTED)
	energy_bar = bar(stats, Color("abd18a"), 10)
	rest_button = button("歇息  ☾", root, func(): rest_requested.emit(), Vector2(126, 48))
	rest_button.position = Vector2(1044, 18)
	var pause = button("Ⅱ", root, func(): pause_requested.emit(), Vector2(66, 48))
	pause.position = Vector2(1182, 18)
	var side = column(panel(Rect2(20, 118, 188, 172), root, Color("29473dde")), 9)
	label("TODAY'S BLESSING", side, 11, MUTED)
	blessing_title = label("等待晨曦", side, 21, GOLD)
	blessing_desc = label("选择今天的祝福\n再开始农场生活", side, 14)
	blessing_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blessing_desc.custom_minimum_size = Vector2(150, 84)
	var badges = label("木屋  /  补给\n\n鸡舍  /  矿点  /  河塘", root, 12, Color("3e6347"))
	badges.position = Vector2(28, 302)
	var art_credit = label("Art · Cup Nooble", root, 11, Color("425e3a"))
	art_credit.position = Vector2(890, 689)
	var hotbar = panel(Rect2(426, 626, 430, 78))
	var slots = row(hotbar, 8)
	for i in 4:
		var b = button(["1  锄地", "2  播种", "3  浇水", "4  收获"][i], slots, func(): tool_selected.emit(i), Vector2(91, 48))
		b.add_theme_font_size_override("font_size", 16)
		tools.append(b)
	supply_button = button("补给箱\n6 颗种子 · 24 G", root, func(): supplies_requested.emit(), Vector2(188, 72))
	supply_button.position = Vector2(1064, 630)
	supply_button.add_theme_font_size_override("font_size", 16)
	var help = column(panel(Rect2(20, 632, 340, 68), root, Color("29473de8")), 0)
	label("WASD 移动    1—4 切换农具", help, 15)
	label("E / 空格 互动    Esc 暂停", help, 13, MUTED)
	context_label = label("", root, 17)
	context_label.position = Vector2(330, 576)
	context_label.size = Vector2(620, 30)
	context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	context_label.add_theme_color_override("font_shadow_color", Color("29473d"))
	context_label.add_theme_constant_override("shadow_offset_x", 2)
	context_label.add_theme_constant_override("shadow_offset_y", 2)
	toast_label = label("", root, 19, Color("fff3be"))
	toast_label.position = Vector2(380, 104)
	toast_label.size = Vector2(570, 38)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_shadow_color", INK)
	toast_label.add_theme_constant_override("shadow_offset_y", 2)

func _build_overlay() -> void:
	overlay = Control.new()
	overlay.name = "ModalOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	var shade = ColorRect.new()
	shade.color = Color(0.07, 0.16, 0.12, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	modal = panel(Rect2(180, 136, 920, 460), overlay, Color("243e37"))
	modal_content = column(modal, 16)
	overlay.hide()

func clear_modal(title: String, subtitle: String) -> void:
	for child in modal_content.get_children():
		modal_content.remove_child(child)
		child.queue_free()
	var title_label = label(title, modal_content, 32, PAPER)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub = label(subtitle, modal_content, 16, MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay.show()

func show_blessings(state: FarmState) -> void:
	clear_modal("晨曦带来了礼物", "%s季 · 第 %d 天  /  %s  /  选择后开始今天的 90 秒" % [state.season_name(), state.day, state.weather])
	var cards = row(modal_content, 18)
	for i in state.choices.size():
		var b: Dictionary = state.blessing(state.choices[i])
		var p = PanelContainer.new()
		p.custom_minimum_size = Vector2(282, 266)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", box(Color("304e41"), ACCENTS[i], 8))
		cards.add_child(p)
		var c = column(p, 10)
		label(b.tag, c, 13, ACCENTS[i])
		label(b.name, c, 25)
		var desc = label(b.desc, c, 17)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(240, 100)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var rule = label(b.rule, c, 13, MUTED)
		rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rule.custom_minimum_size.y = 34
		button("选择这份祝福", c, func(): blessing_selected.emit(b.id))
	var note = label("田里已有 4 株成熟作物。按 4 切换收获，再走近采收。" if state.day == 1 else "规划今天的路线。田间、鸡舍、矿点和河塘的收成都计入阶段目标。", modal_content, 15, GOLD)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func show_summary(state: FarmState) -> void:
	var s = state.summary
	clear_modal("晚风收起了今天", "第 %d 天结束  ·  明天是%s季第 %d 天" % [s.get("day", 1), state.season_name(), state.season_day()])
	var numbers = row(modal_content, 22)
	for pair in [["今日收入", "%d G" % s.get("earned", 0)], ["采收作物", "%d 株" % s.get("harvest", 0)], ["夜间生长", "%d 株" % s.get("grown", 0)]]:
		var p = PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", box(Color("304e41")))
		numbers.add_child(p)
		var c = column(p)
		label(pair[0], c, 15, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label(pair[1], c, 32, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var status = label(s.get("stage", ""), modal_content, 21, GOLD)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.custom_minimum_size.y = 60
	label("补给已送达：3 颗种子。喂饱的小鸡也为你留下了鸡蛋。", modal_content, 17).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button("迎接新的一天", modal_content, func(): continue_requested.emit(), Vector2(0, 54))
	label("进度已自动保存", modal_content, 13, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func show_pause() -> void:
	reset_armed = false
	clear_modal("在树荫下歇一会儿", "时间已经暂停 · 再按 Esc 返回农场")
	label("WASD / 方向键：移动\n1—4：锄地、播种、浇水、收获\nE / 空格：操作面前田格，或与建筑互动\n鼠标：点击身边田格 / 选择农具\n钓鱼：等待咬钩，再在绿色区域按空格收线", modal_content, 19)
	button("继续经营", modal_content, func(): pause_requested.emit())
	button("开始新农场…", modal_content, func():
		if reset_armed:
			restart_requested.emit()
		else:
			reset_armed = true
			toast("再次点击“开始新农场”确认重置进度")
			show_reset_confirmation()
	)

func show_reset_confirmation() -> void:
	clear_modal("开始新的农场？", "当前进度会被替换。原存档会保留一份备份。")
	button("确认开始新农场", modal_content, func(): restart_requested.emit(), Vector2(0, 54))
	button("返回暂停菜单", modal_content, show_pause)

func hide_modal() -> void:
	overlay.hide()

func _build_fishing() -> void:
	fish_layer = Control.new()
	fish_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fish_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fish_layer)
	var p = panel(Rect2(410, 428, 460, 148), fish_layer)
	var c = column(p, 12)
	fish_label = label("等待鱼儿咬钩…", c, 20, GOLD)
	fish_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var track = Control.new()
	track.custom_minimum_size = Vector2(400, 20)
	c.add_child(track)
	fish_track = ColorRect.new()
	fish_track.color = Color("152d27")
	fish_track.size = Vector2(424, 20)
	track.add_child(fish_track)
	fish_zone = ColorRect.new()
	fish_zone.color = Color("81ba88")
	fish_zone.size = Vector2(90, 20)
	fish_zone.position.x = 210
	track.add_child(fish_zone)
	fish_marker = ColorRect.new()
	fish_marker.color = Color("fff0bc")
	fish_marker.size = Vector2(6, 26)
	fish_marker.position.y = -3
	track.add_child(fish_marker)
	button("空格 / E / 点击收线", c, func(): reel_requested.emit(), Vector2(0, 34))
	fish_layer.hide()

func update_fish(waiting: bool, progress: float, start: float, width: float) -> void:
	fish_layer.show()
	fish_label.text = "等待鱼儿咬钩…" if waiting else "咬钩了！在绿色区域收线"
	fish_marker.position.x = progress * 418
	fish_zone.position.x = start * 424
	fish_zone.size.x = width * 424
	fish_zone.visible = not waiting

func refresh(state: FarmState, tool: int, context: String) -> void:
	calendar.text = "%s %02d · 第 %d 天" % [state.season_name(), state.season_day(), state.day]
	var seconds = ceili(state.time_left)
	clock_label.text = "%02d:%02d" % [seconds / 60, seconds % 60]
	clock_label.modulate = Color("ffba91") if seconds <= 15 else Color.WHITE
	money.text = "%d G" % state.coins
	seed_label.text = "种子 %d" % state.seeds
	energy_label.text = "精力 %d" % ceili(state.stamina)
	energy_bar.value = state.stamina / state.max_stamina * 100.0
	goal_label.text = "五日收成  %d / %d G  ·  剩余 %d 天" % [state.stage_value, state.goal(), state.days_remaining()]
	goal_bar.value = state.stage_value / float(state.goal()) * 100
	if not state.active.is_empty():
		var b = state.blessing(state.active)
		blessing_title.text = b.name
		blessing_desc.text = b.rule + "\n\n" + state.weather + " · " + ("逆境中" if state.adversity else "精力充沛")
	else:
		blessing_title.text = "等待晨曦"
		blessing_desc.text = "新的一天\n新的经营方式"
	context_label.text = context
	rest_button.disabled = state.phase != "playing"
	supply_button.disabled = state.phase != "playing" or state.coins < 24
	if tool != shown_tool:
		shown_tool = tool
		for i in tools.size():
			tools[i].add_theme_stylebox_override("normal", box(Color("7c7147") if i == tool else Color("385d4d"), GOLD if i == tool else Color("648571"), 6))

func toast(text: String) -> void:
	toast_label.text = text
	toast_time = 2.6

func _process(delta: float) -> void:
	toast_time = maxf(0, toast_time - delta)
	toast_label.modulate.a = minf(1, toast_time * 2)
