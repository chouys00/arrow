extends CanvasLayer

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")
const CREAM := Color("#f3e3ba")
const MUTED := Color("#a5bcb1")
const AMBER := Color("#f5c56c")
const COIN_FLIGHT := 0.45
const SCORE_FLASH := 0.18
const BALL_SYMBOLS := ["◆", "×", "+"]
const BALL_EFFECTS := ["每顆 2 分", "炸開附近氣球", "每顆 1.5 分，同一箭後續破球多 0.3 分"]

signal start_requested
signal slot_requested(slot: int)
signal reward_requested(option: int)
signal rune_slot_requested(slot: int)

var run: Run
var screen := Control.new()
var header: Label
var status: Label
var footer: Label
var overlay: ColorRect
var panel: VBoxContainer
var progress: Label
var heading: Label
var detail: Label
var slots: Array[Button] = []
var rewards: Array[Button] = []
var rune_slots: Array[Button] = []
var start: Button
var coin_layer := Node2D.new()
var coins: Array[Dictionary] = []
var score_flash := 0.0

func _ready() -> void:
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.theme = _theme()
	var top := HBoxContainer.new()
	_place(top, Rect2(38, 18, 1204, 93))
	top.add_theme_constant_override("separation", 26)
	var identity := VBoxContainer.new()
	top.add_child(identity)
	var title := _label("風弦", 39, CREAM)
	identity.add_child(title)
	identity.add_child(_label("WINDSTRING  /  夜間靶場", 15, MUTED))
	header = _label("", 29, AMBER)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(header)
	status = _label("", 18, MUTED)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.custom_minimum_size.x = 335
	top.add_child(status)

	var bottom := HBoxContainer.new()
	_place(bottom, Rect2(38, 620, 1204, 78))
	bottom.add_theme_constant_override("separation", 8)
	footer = _label("", 17, CREAM)
	footer.custom_minimum_size.x = 380
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(footer)
	for slot in Rules.ARROWS:
		var button := _button("")
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(132, 65)
		button.pressed.connect(func() -> void: slot_requested.emit(slot))
		bottom.add_child(button)
		slots.append(button)

	screen.add_child(coin_layer)
	coin_layer.draw.connect(_draw_hit_feedback)
	overlay = ColorRect.new()
	overlay.color = Color("#081819dd")
	screen.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	var frame_style := _box(Color("#10282a"), Color("#4f6b60"))
	frame_style.border_color = Color("#98835a")
	frame_style.set_border_width(SIDE_TOP, 3)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		frame_style.set_content_margin(side, 34)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		frame_style.set_content_margin(side, 24)
	frame.add_theme_stylebox_override("panel", frame_style)
	center.add_child(frame)
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation", 14)
	panel.custom_minimum_size.x = 810
	frame.add_child(panel)
	progress = _label("", 18, AMBER)
	panel.add_child(progress)
	heading = _label("", 42, CREAM)
	panel.add_child(heading)
	detail = _label("", 21, MUTED)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(detail)
	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation", 8)
	panel.add_child(choices)
	for category in 3:
		var choice := _button("")
		choice.custom_minimum_size.y = 57
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.pressed.connect(func() -> void: reward_requested.emit(category))
		choices.add_child(choice)
		rewards.append(choice)
	var equip_row := HBoxContainer.new()
	equip_row.add_theme_constant_override("separation", 8)
	panel.add_child(equip_row)
	for slot in Rules.ARROWS:
		var button := _button("")
		button.custom_minimum_size.y = 78
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void: rune_slot_requested.emit(slot))
		equip_row.add_child(button)
		rune_slots.append(button)
	start = _button("開始試射")
	start.custom_minimum_size = Vector2(240, 58)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(func() -> void: start_requested.emit())
	panel.add_child(start)

func launch_coin(viewport_position: Vector2) -> void:
	var origin := coin_layer.get_global_transform_with_canvas().affine_inverse() * viewport_position
	coins.append({"origin": origin, "age": 0.0})
	coin_layer.queue_redraw()

func clear_hit_feedback() -> void:
	coins.clear()
	score_flash = 0.0
	coin_layer.queue_redraw()

func _process(delta: float) -> void:
	if run.phase == Run.Phase.SHOOTING:
		refresh()
	if coins.is_empty() and score_flash <= 0.0:
		return
	score_flash = maxf(0.0, score_flash - delta)
	for index in range(coins.size() - 1, -1, -1):
		coins[index].age += delta
		if coins[index].age >= COIN_FLIGHT:
			coins.remove_at(index)
			score_flash = SCORE_FLASH
	coin_layer.queue_redraw()

func _draw_hit_feedback() -> void:
	var font := header.get_theme_font("font")
	var font_size := header.get_theme_font_size("font_size")
	var prefix := "第 %d / %d 關　　" % [run.level + 1, Rules.GOALS.size()]
	var prefix_width := font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var score_width := font.get_string_size(header.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x - prefix_width
	var viewport_target := header.get_global_transform_with_canvas() * (header.size * 0.5 + Vector2(prefix_width * 0.5, 0))
	var target := coin_layer.get_global_transform_with_canvas().affine_inverse() * viewport_target
	if score_flash > 0.0:
		var glow := AMBER
		glow.a = 0.65 * score_flash / SCORE_FLASH
		coin_layer.draw_line(target + Vector2(-score_width * 0.5, 21.0),
			target + Vector2(score_width * 0.5, 21.0), glow, 2.0, true)
	for coin in coins:
		var origin: Vector2 = coin.origin
		var lift := origin + Vector2(0.0, -18.0)
		var age: float = coin.age
		var at := origin.lerp(lift, 1.0 - pow(1.0 - minf(age / 0.09, 1.0), 2.0))
		var radius := 8.0
		if age >= 0.09:
			var travel := (age - 0.09) / (COIN_FLIGHT - 0.09)
			var t := travel * travel
			var bend := lift.lerp(target, 0.45) + Vector2(48.0, -42.0)
			at = lift.lerp(bend, t).lerp(bend.lerp(target, t), t)
			radius *= 1.0 - 0.85 * smoothstep(0.65, 1.0, travel)
		coin_layer.draw_circle(at, radius + 1.0, Color("#65401e"), true, -1.0, true)
		coin_layer.draw_circle(at, radius, AMBER, true, -1.0, true)
		coin_layer.draw_arc(at, radius * 0.65, 3.5, 5.1, 10, CREAM, 1.0, true)

func refresh() -> void:
	var playing := run.phase == Run.Phase.SHOOTING
	var choosing_ball := run.phase == Run.Phase.REWARD
	var choosing_rune := run.phase == Run.Phase.RUNE_REWARD
	var equipping := run.phase == Run.Phase.RUNE_SLOT
	var choosing := choosing_ball or choosing_rune
	overlay.visible = not playing
	if not playing:
		clear_hit_feedback()
	header.text = "第 %d / %d 關　　%s / %s 分" % [run.level + 1, Rules.GOALS.size(), Rules.score_text(run.score), Rules.score_text(Rules.GOALS[run.level])]
	status.text = "氣球剩餘 %02d　·　箭矢 %d / %d　·　陣風 %d（G）　·　風勢 %d%%（本關 +%d%%）" % [
		run.field.active.size() + run.field.remaining, run.quiver.size() - run.quiver.count(-1),
		Rules.ARROWS, run.gust_charges, int(run.wind_meter), int(run.current_wind_gain())]
	var shot_status := "移到氣球即將經過的高度　｜　1–5 選箭"
	if run.last_shot >= 0:
		shot_status = "上一箭 +%s 分" % Rules.score_text(run.last_shot)
	if not run.shots.is_empty():
		shot_status += "　｜　%d 支箭飛行中" % run.shots.size()
	footer.text = "W/S 或 ↑↓ 移動　｜　左鍵水平射擊\n%s" % shot_status
	for slot in slots.size():
		var kind := run.quiver[slot] if slot < run.quiver.size() else -1
		slots[slot].text = "%02d\n%s" % [slot + 1, _arrow_label(slot) if kind >= 0 else "已用完"]
		slots[slot].disabled = not playing or kind < 0
		slots[slot].add_theme_color_override("font_color", AMBER if kind >= 0 and run.slot_runes[slot] >= 0 else CREAM)
		slots[slot].set_pressed_no_signal(kind >= 0 and slot == run.selected)
	if playing:
		return
	progress.text = ""
	progress.visible = choosing or equipping
	start.visible = not choosing and not equipping
	for choice in rewards:
		choice.visible = choosing
	for slot in rune_slots.size():
		rune_slots[slot].visible = equipping
		if equipping:
			rune_slots[slot].text = "%02d\n%s" % [slot + 1, _arrow_label(slot)]
	if run.phase == Run.Phase.READY:
		heading.text = "風弦"
		detail.text = "夜間靶場　/　每關五支箭，連過十二關\n\nW/S 或 ↑↓ 移動　｜　左鍵水平射擊　｜　1–5 選箭\n青色 ○ 普通　　金色 ◆ 2 分　　紅色 × 爆裂　　紫色 + 標記 1.5 分"

		start.text = "開始試射"
	else:
		heading.text = "十二關通過" if run.phase == Run.Phase.WON else "本輪結束"
		detail.text = "第 %d 關　%s / %s 分\n氣球 %s　＋　標記連鎖 %s" % [
			run.level + 1, Rules.score_text(run.score), Rules.score_text(Rules.GOALS[run.level]),
			Rules.score_text(run.base_score), Rules.score_text(run.chain_score)]
		if Rules.ARROW_RUNES_ENABLED:
			detail.text += "　＋　符文 %s" % Rules.score_text(run.rune_score)
		if choosing_ball:
			heading.text = "選擇球種"
			progress.text = "過關整備　／　球池"
			if Rules.ARROW_RUNES_ENABLED and (run.level + 1) % 2 == 0:
				progress.text = "整備　01 選球　／　02 選符文　／　03 裝備箭位"
			for option in rewards.size():
				var kind := option + 1
				var action := "提高出現率" if run.weights[kind] > 0 else "加入球池"
				rewards[option].text = "%s　%s　｜　%s　·　%s" % [BALL_SYMBOLS[option],
					Rules.BALLOON_NAMES[kind], action, BALL_EFFECTS[option]]
				rewards[option].add_theme_color_override("font_color", Rules.BALLOON_COLORS[kind])
		elif choosing_rune:
			heading.text = "選一枚符文"
			progress.text = "整備　02 / 03　·　選符文"
			for option in rewards.size():
				rewards[option].text = "%02d　%s　｜　%s" % [option + 1, Rules.RUNE_NAMES[option], Rules.RUNE_TEXT[option]]
				rewards[option].add_theme_color_override("font_color", CREAM)
		elif equipping:
			heading.text = "選擇要裝備的箭位"
			progress.text = "整備　03 / 03　·　裝備箭位"
			detail.text = "%s　｜　%s\n選定箭位後進入下一關，符文只對該箭位生效。" % [
				Rules.RUNE_NAMES[run.pending_rune], Rules.RUNE_TEXT[run.pending_rune]]
		else:
			detail.text += "\n整輪得分 %s　｜　場次 %d" % [Rules.score_text(run.results.reduce(func(a: int, b: int) -> int: return a + b, 0)), run.seed_value]
			start.text = "重新開局"
	if choosing:
		rewards[0].grab_focus()
	elif equipping:
		rune_slots[0].grab_focus()
	else:
		start.grab_focus()

func _arrow_label(slot: int) -> String:
	var rune := run.slot_runes[slot]
	return Rules.RUNE_NAMES[rune] if rune >= 0 else "普通箭"

func _place(control: Control, bounds: Rect2) -> void:
	screen.add_child(control)
	control.position = bounds.position
	control.size = bounds.size
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _label(copy: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = copy
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _button(copy: String) -> Button:
	var button := Button.new()
	button.text = copy
	return button

func _theme() -> Theme:
	var result := Theme.new()
	var typeface := FontVariation.new()
	typeface.base_font = preload("res://assets/NotoSansTC.ttf")
	typeface.variation_embolden = 0.35
	result.default_font = typeface
	result.default_font_size = 20
	result.set_color("font_color", "Button", CREAM)
	result.set_color("font_hover_color", "Button", CREAM)
	result.set_color("font_pressed_color", "Button", Color("#162622"))
	result.set_color("font_disabled_color", "Button", MUTED)
	var normal := _box(Color("#183639"), Color("#587670"))
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	result.set_stylebox("normal", "Button", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#275051")
	hover.border_color = AMBER
	result.set_stylebox("hover", "Button", hover)
	result.set_stylebox("pressed", "Button", _box(AMBER, AMBER))
	result.set_stylebox("disabled", "Button", _box(Color("#10292a"), Color("#2b4748")))
	var focus := _box(Color.TRANSPARENT, CREAM)
	focus.set_border_width_all(2)
	result.set_stylebox("focus", "Button", focus)
	return result

func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = border
	result.set_border_width_all(1)
	result.set_corner_radius_all(4)
	return result
