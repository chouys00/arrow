extends CanvasLayer

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")
const CREAM := Color("#f3e3ba")
const MUTED := Color("#9fc3e8")
const AMBER := Color("#f5c56c")
const COIN_FLIGHT := 0.45
const SCORE_FLASH := 0.18
const BALL_SYMBOLS := ["◆", "×", "+"]
const BALL_EFFECTS := ["每顆 2 分", "炸開附近氣球", "每顆 1.5 分，同一箭後續破球多 0.3 分"]

signal start_requested
signal gust_requested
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
# --- 動畫層狀態（純視覺，不影響規則） ---
var frame_box: PanelContainer
var settle_box: VBoxContainer
var settle_score: Label
var settle_stars: Label
var settle_wind: ProgressBar
var settle_wind_text: Label
var results_box: HBoxContainer
var banner: Label
var fade_rect: ColorRect
var flash_rect: ColorRect
var gust_button: Button
var _prev_phase := -1
var _prev_level := -1
var _prev_wind := 0.0
var _wind_flash := 0.0
var _wind_full_announced := false
var _represent_cards := false
var _card_busy := false
var _anim_time := 0.0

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
	footer.custom_minimum_size.x = 300
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(footer)
	gust_button = _button("陣風\nG")
	gust_button.focus_mode = Control.FOCUS_NONE
	gust_button.custom_minimum_size = Vector2(92, 65)
	gust_button.pressed.connect(func() -> void: gust_requested.emit())
	bottom.add_child(gust_button)
	_animate_button(gust_button)
	for slot in Rules.ARROWS:
		var button := _button("")
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(132, 65)
		button.pressed.connect(func() -> void: slot_requested.emit(slot))
		bottom.add_child(button)
		slots.append(button)
		_animate_button(button)

	screen.add_child(coin_layer)
	coin_layer.draw.connect(_draw_hit_feedback)
	overlay = ColorRect.new()
	overlay.color = Color("#060f22cc")
	screen.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame_box = frame
	var frame_style := _box(Color("#0d1f3c"), Color("#3d6e8f"))
	frame_style.border_color = Color("#f5c56c")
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
	# 結算區：分數跳動累計、星級、風勢結算條、通關各關成績
	settle_box = VBoxContainer.new()
	settle_box.add_theme_constant_override("separation", 6)
	panel.add_child(settle_box)
	settle_score = _label("", 34, AMBER)
	settle_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settle_box.add_child(settle_score)
	settle_stars = _label("", 36, AMBER)
	settle_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settle_box.add_child(settle_stars)
	settle_wind_text = _label("", 18, MUTED)
	settle_wind_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settle_box.add_child(settle_wind_text)
	settle_wind = ProgressBar.new()
	settle_wind.min_value = 0.0
	settle_wind.max_value = 100.0
	settle_wind.show_percentage = false
	settle_wind.custom_minimum_size.y = 16
	var wind_bg := _box(Color("#0a1a33"), Color("#3d6e8f"))
	var wind_fill := _box(Color("#35c4e8"), Color("#35c4e8"))
	settle_wind.add_theme_stylebox_override("background", wind_bg)
	settle_wind.add_theme_stylebox_override("fill", wind_fill)
	settle_box.add_child(settle_wind)
	results_box = HBoxContainer.new()
	results_box.alignment = BoxContainer.ALIGNMENT_CENTER
	results_box.add_theme_constant_override("separation", 64)
	settle_box.add_child(results_box)
	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation", 8)
	panel.add_child(choices)
	var reward_icons := [preload("res://assets/art/balloon_gold.png"),
		preload("res://assets/art/balloon_explosive.png"),
		preload("res://assets/art/balloon_marked.png")]
	for category in 3:
		var choice := _button("")
		choice.icon = reward_icons[category]
		choice.expand_icon = true
		choice.custom_minimum_size.y = 57
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.pressed.connect(func() -> void: _pick_card(category))
		choices.add_child(choice)
		rewards.append(choice)
		_animate_button(choice)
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
		_animate_button(button)
	start = _button("開始試射")
	start.custom_minimum_size = Vector2(240, 58)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(func() -> void: start_requested.emit())
	panel.add_child(start)
	_animate_button(start)
	# 過場層：關卡橫幅、淡入淡出、風勢滿格閃光（皆不擋輸入）
	banner = _label("", 54, CREAM)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	banner.add_theme_constant_override("shadow_offset_x", 3)
	banner.add_theme_constant_override("shadow_offset_y", 3)
	_place(banner, Rect2(240, 210, 800, 90))
	banner.modulate.a = 0.0
	flash_rect = ColorRect.new()
	flash_rect.color = Color(0.55, 0.95, 1.0, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(flash_rect)
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.02, 0.05, 0.12, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(fade_rect)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# ---------- 動畫輔助 ----------
func _animate_button(button: Button) -> void:
	button.mouse_entered.connect(func() -> void:
		if not button.disabled and not _card_busy:
			_scale_to(button, 1.06, 0.12))
	button.mouse_exited.connect(func() -> void: _scale_to(button, 1.0, 0.12))
	button.button_down.connect(func() -> void:
		if not button.disabled:
			_scale_to(button, 0.94, 0.07))
	button.button_up.connect(func() -> void:
		if not button.disabled and not _card_busy:
			_scale_to(button, 1.06 if button.is_hovered() else 1.0, 0.12))

func _scale_to(control: Control, target: float, duration: float) -> void:
	control.pivot_offset = control.size * 0.5
	var old: Tween = control.get_meta("scale_tween", null)
	if old != null and old.is_valid():
		old.kill()
	var tween := create_tween()
	control.set_meta("scale_tween", tween)
	tween.tween_property(control, "scale", Vector2.ONE * target, duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _fade_in() -> void:
	fade_rect.color.a = 0.9
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", 0.0, 0.5)

func _show_banner(copy: String, hold := 0.85) -> void:
	banner.text = copy
	banner.pivot_offset = banner.size * 0.5
	banner.position.x = 240.0 - 60.0
	banner.scale = Vector2.ONE * 0.85
	banner.modulate.a = 0.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(banner, "position:x", 240.0, 0.32) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(banner, "scale", Vector2.ONE, 0.32) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(banner, "modulate:a", 1.0, 0.18)
	tween.chain().tween_interval(hold)
	tween.tween_property(banner, "modulate:a", 0.0, 0.35)
	tween.parallel().tween_property(banner, "position:x", 300.0, 0.35)

func _play_level_intro() -> void:
	_fade_in()
	_show_banner("第 %d 關　目標 %s 分" % [run.level + 1,
		Rules.score_text(Rules.GOALS[run.level])])
	_wind_full_announced = false

func _pop_panel() -> void:
	await get_tree().process_frame
	frame_box.pivot_offset = frame_box.size * 0.5
	frame_box.scale = Vector2.ONE * 0.92
	frame_box.modulate.a = 0.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(frame_box, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(frame_box, "modulate:a", 1.0, 0.2)

func _pop_cards(delay: float) -> void:
	for index in rewards.size():
		var card := rewards[index]
		card.disabled = false
		card.pivot_offset = card.size * 0.5
		card.scale = Vector2.ONE * 0.6
		card.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_interval(delay + index * 0.13)
		tween.set_parallel(true)
		tween.tween_property(card, "scale", Vector2.ONE, 0.38) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(card, "modulate:a", 1.0, 0.2)

func _pick_card(option: int) -> void:
	if _card_busy:
		return
	_card_busy = true
	var card := rewards[option]
	card.pivot_offset = card.size * 0.5
	for other in rewards:
		other.disabled = true
		if other != card:
			var fade := create_tween()
			fade.tween_property(other, "modulate:a", 0.0, 0.25)
			fade.parallel().tween_property(other, "scale", Vector2.ONE * 0.9, 0.25)
	var tween := create_tween()
	tween.tween_property(card, "scale", Vector2.ONE * 1.14, 0.14) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.08)
	tween.set_parallel(true)
	tween.tween_property(card, "scale", Vector2.ONE * 1.35, 0.28)
	tween.tween_property(card, "modulate:a", 0.0, 0.28)
	tween.chain().tween_callback(func() -> void:
		_card_busy = false
		_represent_cards = true
		reward_requested.emit(option))

func _present_settlement() -> void:
	# 結算：分數跳動累計 → 星級逐顆亮起 → 風勢條填充
	var goal: int = Rules.GOALS[run.level]
	var cleared := run.score >= goal
	var target_score := run.score
	settle_score.text = "0 分"
	settle_stars.text = ""
	var count := create_tween()
	count.tween_method(func(value: float) -> void:
		settle_score.text = "%s 分" % Rules.score_text(roundi(value)),
		0.0, float(target_score), 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var stars := 0
	if cleared:
		stars = 1
		if target_score >= goal * 1.15:
			stars = 2
		if target_score >= goal * 1.35:
			stars = 3
	for star in stars:
		var star_tween := create_tween()
		star_tween.tween_interval(0.85 + star * 0.28)
		star_tween.tween_callback(func() -> void:
			settle_stars.text += "★ "
			settle_stars.pivot_offset = settle_stars.size * 0.5
			settle_stars.scale = Vector2.ONE * 1.45
			var pop := create_tween()
			pop.tween_property(settle_stars, "scale", Vector2.ONE, 0.3) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	if not cleared:
		var fail_tween := create_tween()
		fail_tween.tween_interval(0.85)
		fail_tween.tween_callback(func() -> void: settle_stars.text = "未達標")
	var gain := run.current_wind_gain() if cleared else 0.0
	var wind_from := clampf(run.wind_meter - gain, 0.0, 100.0)
	if run.extra_rewards > 0 or (cleared and wind_from + gain >= 100.0):
		wind_from = clampf(100.0 - gain, 0.0, 100.0)
	settle_wind.value = wind_from
	settle_wind_text.text = "風勢 +%d%%　→　%d%%" % [roundi(gain), roundi(run.wind_meter)] \
		if cleared else "風勢 %d%%" % roundi(run.wind_meter)
	var wind_tween := create_tween()
	wind_tween.tween_interval(0.5)
	wind_tween.tween_property(settle_wind, "value",
		100.0 if wind_from + gain >= 100.0 else run.wind_meter, 0.7) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if run.phase == Run.Phase.WON:
		_present_results()
	elif run.phase == Run.Phase.REWARD:
		_show_banner("過關！", 0.55)
		_pop_cards(0.95)
	elif run.phase == Run.Phase.LOST:
		_show_banner("本輪結束", 0.7)

func _present_results() -> void:
	for child in results_box.get_children():
		child.queue_free()
	var columns: Array[VBoxContainer] = []
	for column in 2:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 3)
		results_box.add_child(box)
		columns.append(box)
	var total := 0
	for index in run.results.size():
		total += run.results[index]
		var line := _label("第 %2d 關　%s / %s 分" % [index + 1,
			Rules.score_text(run.results[index]),
			Rules.score_text(Rules.GOALS[index])], 19, CREAM)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.modulate.a = 0.0
		columns[0 if index < 6 else 1].add_child(line)
		var tween := create_tween()
		tween.tween_interval(0.9 + index * 0.11)
		tween.set_parallel(true)
		tween.tween_property(line, "modulate:a", 1.0, 0.25)
		line.pivot_offset = Vector2(110, 14)
		line.scale = Vector2.ONE * 1.18
		tween.tween_property(line, "scale", Vector2.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	settle_score.text = "總分 0 分"
	var count := create_tween()
	count.tween_interval(0.4)
	count.tween_method(func(value: float) -> void:
		settle_score.text = "總分 %s 分" % Rules.score_text(roundi(value)),
		0.0, float(total), 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_show_banner("十二關通過！", 1.0)

func launch_coin(viewport_position: Vector2) -> void:
	var origin := coin_layer.get_global_transform_with_canvas().affine_inverse() * viewport_position
	coins.append({"origin": origin, "age": 0.0})
	coin_layer.queue_redraw()

func clear_hit_feedback() -> void:
	coins.clear()
	score_flash = 0.0
	coin_layer.queue_redraw()

func _process(delta: float) -> void:
	_anim_time += delta
	if _wind_flash > 0.0:
		_wind_flash = maxf(0.0, _wind_flash - delta * 1.6)
		flash_rect.color.a = 0.4 * _wind_flash
	if run.phase == Run.Phase.SHOOTING:
		refresh()
		coin_layer.queue_redraw()
		# 陣風可用時脈衝提示
		if gust_button != null:
			gust_button.pivot_offset = gust_button.size * 0.5
			if run.gust_charges > 0 and not gust_button.is_hovered():
				var pulse := 1.0 + 0.05 * (0.5 + 0.5 * sin(_anim_time * 5.0))
				gust_button.scale = Vector2.ONE * pulse
			elif not gust_button.is_hovered():
				gust_button.scale = Vector2.ONE
		# 風勢即將滿格閃光提示
		var projected := run.wind_meter + run.current_wind_gain()
		if projected >= 100.0 and not _wind_full_announced and run.goal_time >= 0.0:
			_wind_full_announced = true
			_wind_flash = 1.0
			_show_banner("風勢滿格！額外三選一", 0.8)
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
	# 風勢條：累積 % + 本關即時增益（衰減中）
	var bar := Rect2(905, 96, 335, 12)
	coin_layer.draw_rect(bar, Color("#0a1a33"), true)
	coin_layer.draw_rect(bar, Color("#3d6e8f"), false, 2.0)
	var filled := clampf(run.wind_meter / 100.0, 0.0, 1.0)
	coin_layer.draw_rect(Rect2(bar.position, Vector2(bar.size.x * filled, bar.size.y)),
		Color("#35c4e8"), true)
	var gain := clampf(run.current_wind_gain() / 100.0, 0.0, 1.0 - filled)
	coin_layer.draw_rect(Rect2(bar.position + Vector2(bar.size.x * filled, 0),
		Vector2(bar.size.x * gain, bar.size.y)), Color(0.6, 0.95, 1.0, 0.55), true)
	var wind_tex := preload("res://assets/art/icon_wind.png")
	coin_layer.draw_texture_rect(wind_tex, Rect2(872, 84, 30, 30), false)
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
		var coin_tex := preload("res://assets/art/icon_coin.png")
		coin_layer.draw_texture_rect(coin_tex,
			Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false)

func refresh() -> void:
	var playing := run.phase == Run.Phase.SHOOTING
	var choosing_ball := run.phase == Run.Phase.REWARD
	var choosing_rune := run.phase == Run.Phase.RUNE_REWARD
	var equipping := run.phase == Run.Phase.RUNE_SLOT
	var choosing := choosing_ball or choosing_rune
	overlay.visible = not playing
	if not playing:
		clear_hit_feedback()
	var transitioned := run.phase != _prev_phase \
		or (playing and run.level != _prev_level and _prev_phase == Run.Phase.SHOOTING)
	var represent := _represent_cards
	_represent_cards = false
	_prev_phase = run.phase
	_prev_level = run.level
	var ready := run.phase == Run.Phase.READY
	if gust_button != null:
		gust_button.text = "陣風 %d\nG" % (Rules.GUST_PER_LEVEL if ready else run.gust_charges)
		gust_button.disabled = not playing or run.gust_charges <= 0
	header.text = "第 %d / %d 關　　%s / %s 分" % [run.level + 1, Rules.GOALS.size(), Rules.score_text(run.score), Rules.score_text(Rules.GOALS[run.level])]
	status.text = "氣球剩餘 %02d　·　箭矢 %d / %d　·　陣風 %d（G）　·　風勢 %d%%（本關 +%d%%）" % [
		Rules.TOTALS[0] if ready else run.field.active.size() + run.field.remaining,
		Rules.ARROWS if ready else run.quiver.size() - run.quiver.count(-1),
		Rules.ARROWS, Rules.GUST_PER_LEVEL if ready else run.gust_charges,
		roundi(run.wind_meter), roundi(run.current_wind_gain())]
	var shot_status := "移到氣球即將經過的高度　｜　1–5 選箭"
	if run.last_shot >= 0:
		shot_status = "上一箭 +%s 分" % Rules.score_text(run.last_shot)
	if not run.shots.is_empty():
		shot_status += "　｜　%d 支箭飛行中" % run.shots.size()
	footer.text = "W/S 或 ↑↓ 移動　｜　左鍵水平射擊\n%s" % shot_status
	for slot in slots.size():
		var kind := run.quiver[slot] if slot < run.quiver.size() else -1
		var slot_label := "普通箭" if ready else (_arrow_label(slot) if kind >= 0 else "已用完")
		slots[slot].text = "%02d\n%s" % [slot + 1, slot_label]
		slots[slot].disabled = not playing or kind < 0
		slots[slot].add_theme_color_override("font_color", AMBER if kind >= 0 and run.slot_runes[slot] >= 0 else CREAM)
		slots[slot].set_pressed_no_signal(kind >= 0 and slot == run.selected)
	if playing:
		if transitioned:
			_play_level_intro()
		return
	settle_box.visible = run.phase in [Run.Phase.REWARD, Run.Phase.WON, Run.Phase.LOST]
	results_box.visible = run.phase == Run.Phase.WON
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
	if represent and choosing:
		# 連續三選一（風勢額外獎勵）：結算不重播，卡片快速重新彈入
		_pop_cards(0.05)
	elif transitioned:
		_pop_panel()
		if settle_box.visible:
			_present_settlement()
		elif choosing:
			_pop_cards(0.25)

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
	var normal := _box(Color("#14315e"), Color("#3d6e8f"))
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	result.set_stylebox("normal", "Button", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#1d4a86")
	hover.border_color = AMBER
	result.set_stylebox("hover", "Button", hover)
	result.set_stylebox("pressed", "Button", _box(AMBER, AMBER))
	result.set_stylebox("disabled", "Button", _box(Color("#0a1a33"), Color("#24466e")))
	var focus := _box(Color.TRANSPARENT, CREAM)
	focus.set_border_width_all(2)
	result.set_stylebox("focus", "Button", focus)
	return result

func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = border
	result.set_border_width_all(2)
	result.set_corner_radius_all(10)
	return result
