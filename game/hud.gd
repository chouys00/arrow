extends CanvasLayer

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")
const Cards = preload("res://game/cards.gd")
# --- 設計系統：固定色票（深藍底＋流派色＋金色強調）、8px 間距、圓角 12 ---
const INK := Color("#0a1628")
const PANEL := Color(0.06, 0.13, 0.24, 0.78) # 半透明面板
const PANEL_SOLID := Color("#10233f")
const PANEL_LIGHT := Color("#1a3a66")
const BORDER := Color("#2e5a86")
const CREAM := Color("#f7ead0")
const MUTED := Color("#9fc3e8")
const AMBER := Color("#f5c56c")
const DANGER := Color("#ff5a5a")
const SUCCESS := Color("#6fe3a5")
const COIN_FLIGHT := 0.45
const SCORE_FLASH := 0.18
const ARCH_ICONS := [
	preload("res://assets/art/balloon_explosive.png"),
	preload("res://assets/art/balloon_marked.png"),
	preload("res://assets/art/balloon_wind.png"),
]
const ARCH_FX_ICONS := [
	preload("res://assets/art/fx_explosion.png"),
	preload("res://assets/art/fx_mark.png"),
	preload("res://assets/art/fx_wind.png"),
]
const NEUTRAL_ICONS := {
	"quiver_up": preload("res://assets/art/icon_bow.png"),
	"gust_up": preload("res://assets/art/fx_gust.png"),
	"reroll": preload("res://assets/art/icon_wind.png"),
	"gold_bag": preload("res://assets/art/balloon_gold.png"),
	"wind_charm": preload("res://assets/art/icon_wind.png"),
	"steady_hand": preload("res://assets/art/icon_bow.png"),
	"slow_field": preload("res://assets/art/fx_gust.png"),
	"carryover": preload("res://assets/art/icon_coin.png"),
}

signal start_requested
signal gust_requested
signal slot_requested(slot: int)
signal reward_requested(option: int)
signal rune_slot_requested(slot: int)
signal reroll_requested
signal coin_arrived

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
var owned_label: Label
var level_label: Label
var card_parts: Array[Dictionary] = []
var reroll_button: Button
var intro_box: VBoxContainer
var abilities_button: Button
var abilities_overlay: ColorRect
var abilities_list: VBoxContainer
var abilities_open := false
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
	# HUD 貼邊角、中央淨空：左標題 / 中分數主層級 / 右次要狀態，皆半透明面板
	var top := HBoxContainer.new()
	_place(top, Rect2(24, 16, 1232, 88))
	top.add_theme_constant_override("separation", 16)
	var identity := _panel_box()
	identity.custom_minimum_size.x = 230
	top.add_child(identity)
	var identity_box := VBoxContainer.new()
	identity_box.add_theme_constant_override("separation", 0)
	identity.add_child(identity_box)
	identity_box.add_child(_label("風弦", 34, CREAM))
	identity_box.add_child(_label("WINDSTRING · 夜間靶場", 13, MUTED))
	var score_panel := _panel_box()
	score_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(score_panel)
	var score_box := VBoxContainer.new()
	score_box.add_theme_constant_override("separation", 0)
	score_panel.add_child(score_box)
	level_label = _label("", 15, MUTED)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_box.add_child(level_label)
	header = _label("", 36, AMBER)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_box.add_child(header)
	var status_panel := _panel_box()
	status_panel.custom_minimum_size.x = 350
	top.add_child(status_panel)
	status = _label("", 16, MUTED)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_panel.add_child(status)

	var bottom := HBoxContainer.new()
	_place(bottom, Rect2(24, 616, 1232, 88))
	bottom.add_theme_constant_override("separation", 8)
	footer = _label("", 15, CREAM)
	footer.custom_minimum_size.x = 280
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(footer)
	abilities_button = _button("能力\nTab")
	abilities_button.focus_mode = Control.FOCUS_NONE
	abilities_button.custom_minimum_size = Vector2(84, 72)
	abilities_button.pressed.connect(func() -> void: toggle_abilities())
	bottom.add_child(abilities_button)
	_animate_button(abilities_button)
	gust_button = _button("陣風\nG")
	gust_button.focus_mode = Control.FOCUS_NONE
	gust_button.custom_minimum_size = Vector2(84, 72)
	gust_button.pressed.connect(func() -> void: gust_requested.emit())
	bottom.add_child(gust_button)
	_animate_button(gust_button)
	for slot in Rules.ARROWS + 1:
		var button := _button("")
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(104, 72)
		button.pressed.connect(func() -> void: slot_requested.emit(slot))
		bottom.add_child(button)
		slots.append(button)
		_animate_button(button)

	var owned_panel := _panel_box()
	_place(owned_panel, Rect2(24, 564, 760, 30))
	owned_label = _label("", 14, MUTED)
	owned_panel.add_child(owned_label)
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
	var frame_style := _box(PANEL_SOLID, BORDER)
	frame_style.border_color = AMBER
	frame_style.set_border_width(SIDE_TOP, 3)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		frame_style.set_content_margin(side, 34)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		frame_style.set_content_margin(side, 24)
	frame.add_theme_stylebox_override("panel", frame_style)
	center.add_child(frame)
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation", 10)
	panel.custom_minimum_size.x = 880
	frame.add_child(panel)
	progress = _label("", 15, AMBER)
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(progress)
	heading = _label("", 40, CREAM)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(heading)
	detail = _label("", 18, MUTED)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(detail)
	intro_box = VBoxContainer.new()
	intro_box.add_theme_constant_override("separation", 8)
	panel.add_child(intro_box)
	_build_intro()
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
	# 直式卡片：頂部標題牌＋圖示窗＋流派標籤＋底部說明框
	var choices := HBoxContainer.new()
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("separation", 16)
	panel.add_child(choices)
	for category in 3:
		var choice := _button("")
		choice.custom_minimum_size = Vector2(272, 296)
		choice.pressed.connect(func() -> void: _pick_card(category))
		choices.add_child(choice)
		rewards.append(choice)
		_animate_button(choice)
		var card_box := VBoxContainer.new()
		card_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card_box.offset_left = 16
		card_box.offset_right = -16
		card_box.offset_top = 14
		card_box.offset_bottom = -14
		card_box.add_theme_constant_override("separation", 8)
		card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		choice.add_child(card_box)
		var gem := _label("", 20, AMBER)
		gem.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card_box.add_child(gem)
		var card_title := _label("", 27, CREAM)
		card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card_box.add_child(card_title)
		var icon_window := PanelContainer.new()
		icon_window.custom_minimum_size.y = 104
		icon_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_box.add_child(icon_window)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_window.add_child(icon)
		var tag := _label("", 15, MUTED)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card_box.add_child(tag)
		var desc := _label("", 16, CREAM)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_box.add_child(desc)
		card_parts.append({"gem": gem, "title": card_title, "icon": icon,
			"window": icon_window, "tag": tag, "desc": desc})
	reroll_button = _button("重抽（剩 1 次）")
	reroll_button.custom_minimum_size = Vector2(220, 44)
	reroll_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reroll_button.pressed.connect(func() -> void:
		_represent_cards = true
		reroll_requested.emit())
	panel.add_child(reroll_button)
	_animate_button(reroll_button)
	var equip_row := HBoxContainer.new()
	equip_row.add_theme_constant_override("separation", 8)
	panel.add_child(equip_row)
	for slot in Rules.ARROWS + 1:
		var button := _button("")
		button.custom_minimum_size.y = 78
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void: rune_slot_requested.emit(slot))
		equip_row.add_child(button)
		rune_slots.append(button)
		_animate_button(button)
	start = _button("開始")
	start.custom_minimum_size = Vector2(260, 60)
	start.add_theme_font_size_override("font_size", 24)
	var start_style := _box(AMBER, Color("#ffe1a0"))
	start_style.set_border_width_all(3)
	start.add_theme_stylebox_override("normal", start_style)
	start.add_theme_color_override("font_color", INK)
	start.add_theme_color_override("font_hover_color", INK)
	start.add_theme_color_override("font_focus_color", INK)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(func() -> void: start_requested.emit())
	panel.add_child(start)
	_animate_button(start)
	_build_abilities_panel()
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


# ---------- 開局簡介（一頁面板） ----------
func _build_intro() -> void:
	var rows := [
		["目標", AMBER, "連過 12 關；每關 5 支箭，分數達標就過關"],
		["操作", CREAM, "W/S 或 ↑↓ 移動　｜　左鍵射箭　｜　G 陣風重抽場面　｜　Tab 看能力"],
		["爆破", Cards.ARCH_COLORS[0], "紅色爆裂球聚集連鎖，一爆清一片"],
		["標記", Cards.ARCH_COLORS[1], "紫色標記球打底，同一箭破得越多加分越多"],
		["巨箭", Cards.ARCH_COLORS[2], "藍色巨箭球射破後，這一箭立刻變大、判定變寬"],
		["三選一", AMBER, "每過一關選 1 張卡，組出你的 build"],
		["風勢", Color("#35c4e8"), "越快達標累積越多，滿格額外再選一次卡"],
	]
	for row in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 16)
		var key := _label(row[0], 20, row[1])
		key.custom_minimum_size.x = 96
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(key)
		var text := _label(row[2], 19, CREAM)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(text)
		intro_box.add_child(line)

# ---------- 已選能力面板（Tab／按鈕開關，開啟時暫停） ----------
func _build_abilities_panel() -> void:
	abilities_overlay = ColorRect.new()
	abilities_overlay.color = Color("#060f22d9")
	abilities_overlay.visible = false
	screen.add_child(abilities_overlay)
	abilities_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	abilities_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	var style := _box(PANEL_SOLID, BORDER)
	style.border_color = AMBER
	style.set_border_width(SIDE_TOP, 3)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, 28)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 20)
	frame.add_theme_stylebox_override("panel", style)
	center.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(760, 540)
	frame.add_child(box)
	var title := _label("已選能力", 32, CREAM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	abilities_list = VBoxContainer.new()
	abilities_list.add_theme_constant_override("separation", 6)
	abilities_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(abilities_list)
	var close := _button("關閉（Tab）")
	close.custom_minimum_size = Vector2(200, 48)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void: toggle_abilities(false))
	box.add_child(close)
	_animate_button(close)

func toggle_abilities(open := not abilities_open) -> void:
	abilities_open = open
	abilities_overlay.visible = open
	if open:
		_rebuild_abilities()

func _rebuild_abilities() -> void:
	for child in abilities_list.get_children():
		child.queue_free()
	_ability_section("氣球卡")
	var any_balloon := false
	for arch in 3:
		if run.picks[arch] > 0:
			any_balloon = true
			var card := Cards.by_id(["balloon_blast", "balloon_mark", "balloon_wind"][arch])
			_ability_row(card, "×%d" % run.picks[arch])
	if not any_balloon:
		abilities_list.add_child(_label("　尚未選取", 17, MUTED))
	_ability_section("能力卡")
	var any_ability := false
	for id in run.owned_order:
		var card := Cards.by_id(id)
		if card.arch >= 0:
			any_ability = true
			_ability_row(card, Cards.RARITY_NAMES[card.rarity])
	if not any_ability:
		abilities_list.add_child(_label("　尚未選取", 17, MUTED))
	_ability_section("中立卡")
	var any_neutral := false
	for id in run.owned_order:
		var card := Cards.by_id(id)
		if card.arch < 0:
			any_neutral = true
			_ability_row(card, Cards.RARITY_NAMES[card.rarity])
	if not any_neutral:
		abilities_list.add_child(_label("　尚未選取", 17, MUTED))

func _ability_section(copy: String) -> void:
	var label := _label(copy, 20, AMBER)
	abilities_list.add_child(label)

func _ability_row(card: Dictionary, tag: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var icon := TextureRect.new()
	icon.texture = _card_icon(card)
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var text_box := VBoxContainer.new()
	text_box.add_theme_constant_override("separation", 0)
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := _label("%s　【%s】" % [card.name, tag], 19, Cards.color_of(card))
	text_box.add_child(name_label)
	var desc := _label(card.desc, 16, CREAM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_box.add_child(desc)
	row.add_child(text_box)
	abilities_list.add_child(row)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB or event.physical_keycode == KEY_TAB:
			toggle_abilities()
			get_viewport().set_input_as_handled()
		elif abilities_open and event.keycode == KEY_ESCAPE:
			toggle_abilities(false)
			get_viewport().set_input_as_handled()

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

const MAX_COINS := 24 # 同時飛行代表物上限，超過合併（不再新增）
var _score_pop := 0.0

func launch_coin(viewport_position: Vector2) -> void:
	if coins.size() >= MAX_COINS:
		return
	var origin := coin_layer.get_global_transform_with_canvas().affine_inverse() * viewport_position
	# 連鎖破球依序飛入：依目前排隊數錯開延遲（age 負值＝等待出發）
	var delay := minf(coins.size() * 0.06, 0.6)
	coins.append({"origin": origin, "age": -delay})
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
	# 分數到達跳動放大
	if _score_pop > 0.0:
		_score_pop = maxf(0.0, _score_pop - delta * 5.0)
		header.pivot_offset = header.size * 0.5
		header.scale = Vector2.ONE * (1.0 + 0.22 * sin(_score_pop * PI))
	elif header.scale != Vector2.ONE:
		header.scale = Vector2.ONE
	if coins.is_empty() and score_flash <= 0.0:
		return
	score_flash = maxf(0.0, score_flash - delta)
	for index in range(coins.size() - 1, -1, -1):
		coins[index].age += delta
		if coins[index].age >= COIN_FLIGHT:
			coins.remove_at(index)
			score_flash = SCORE_FLASH
			_score_pop = 1.0
			coin_arrived.emit()
	coin_layer.queue_redraw()

func _draw_hit_feedback() -> void:
	# 目標進度條（分數面板下）
	var goal_bar := Rect2(490, 104, 300, 8)
	coin_layer.draw_rect(goal_bar, Color(0.10, 0.20, 0.36, 0.9), true)
	coin_layer.draw_rect(goal_bar, BORDER, false, 1.0)
	var goal_frac := clampf(float(run.live_score()) / Rules.GOALS[run.level], 0.0, 1.0)
	coin_layer.draw_rect(Rect2(goal_bar.position, Vector2(goal_bar.size.x * goal_frac, goal_bar.size.y)),
		AMBER, true)
	# 風勢條：累積 % + 本關即時增益（衰減中）
	var bar := Rect2(928, 108, 300, 10)
	coin_layer.draw_rect(bar, Color("#0a1a33"), true)
	coin_layer.draw_rect(bar, Color("#3d6e8f"), false, 2.0)
	var filled := clampf(run.wind_meter / 100.0, 0.0, 1.0)
	coin_layer.draw_rect(Rect2(bar.position, Vector2(bar.size.x * filled, bar.size.y)),
		Color("#35c4e8"), true)
	var gain := clampf(run.current_wind_gain() / 100.0, 0.0, 1.0 - filled)
	coin_layer.draw_rect(Rect2(bar.position + Vector2(bar.size.x * filled, 0),
		Vector2(bar.size.x * gain, bar.size.y)), Color(0.6, 0.95, 1.0, 0.55), true)
	var wind_tex := preload("res://assets/art/icon_wind.png")
	coin_layer.draw_texture_rect(wind_tex, Rect2(896, 98, 28, 28), false)
	var font := header.get_theme_font("font")
	var font_size := header.get_theme_font_size("font_size")
	var score_width := font.get_string_size(header.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var viewport_target := header.get_global_transform_with_canvas() * (header.size * 0.5)
	var target := coin_layer.get_global_transform_with_canvas().affine_inverse() * viewport_target
	if score_flash > 0.0:
		var glow := AMBER
		glow.a = 0.65 * score_flash / SCORE_FLASH
		coin_layer.draw_line(target + Vector2(-score_width * 0.5, 21.0),
			target + Vector2(score_width * 0.5, 21.0), glow, 2.0, true)
	for coin in coins:
		if coin.age < 0.0:
			continue # 錯開延遲中，尚未出發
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
		# 分數光點（抽象星芒，非金幣，避免誤導有貨幣系統）：光暈＋四角星＋亮核
		coin_layer.draw_circle(at, radius * 1.9, Color(1.0, 0.85, 0.45, 0.22))
		var star := PackedVector2Array()
		for i in 8:
			var ang := TAU * i / 8.0 + _anim_time * 3.0
			var r := radius * 1.5 if i % 2 == 0 else radius * 0.45
			star.append(at + Vector2.from_angle(ang) * r)
		coin_layer.draw_colored_polygon(star, Color("#ffd98a"))
		coin_layer.draw_circle(at, radius * 0.5, Color("#fff6dd"))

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
	level_label.text = "第 %d / %d 關" % [run.level + 1, Rules.GOALS.size()]
	# 即時分數：已結算＋飛行中箭已破的分數，射破當下就跳動（結算分 run.score 要等箭飛出才入帳）
	var live: int = run.live_score()
	var reached: bool = live >= Rules.GOALS[run.level]
	header.text = "%s / %s 分%s" % [Rules.score_text(live),
		Rules.score_text(Rules.GOALS[run.level]), "　達標！" if reached and playing else ""]
	header.add_theme_color_override("font_color", SUCCESS if reached else AMBER)
	status.text = "氣球剩餘 %02d　·　箭矢 %d / %d　·　陣風 %d（G）　·　風勢 %d%%（本關 +%d%%）" % [
		Rules.TOTALS[0] if ready else run.field.active.size() + run.field.remaining,
		Rules.ARROWS if ready else run.quiver.size() - run.quiver.count(-1),
		run.arrow_count(), Rules.GUST_PER_LEVEL if ready else run.gust_charges,
		roundi(run.wind_meter), roundi(run.current_wind_gain())]
	var shot_status := "移到氣球即將經過的高度　｜　1–6 選箭"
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
	for slot in slots.size():
		slots[slot].visible = slot < run.arrow_count()
	owned_label.text = _owned_summary()
	if playing:
		if transitioned:
			_play_level_intro()
		return
	intro_box.visible = run.phase == Run.Phase.READY
	detail.visible = run.phase != Run.Phase.READY
	settle_box.visible = run.phase in [Run.Phase.REWARD, Run.Phase.WON, Run.Phase.LOST]
	results_box.visible = run.phase == Run.Phase.WON
	progress.text = ""
	progress.visible = choosing or equipping
	start.visible = not choosing and not equipping
	reroll_button.visible = choosing_ball and run.rerolls_left > 0
	reroll_button.text = "重抽（剩 %d 次）" % run.rerolls_left
	for choice in rewards:
		choice.visible = choosing
	for slot in rune_slots.size():
		rune_slots[slot].visible = equipping
		if equipping:
			rune_slots[slot].text = "%02d\n%s" % [slot + 1, _arrow_label(slot)]
	if run.phase == Run.Phase.READY:
		progress.visible = true
		progress.text = "夜間靶場 · WINDSTRING"
		heading.text = "風弦"
		start.text = "開始"
	else:
		heading.text = "十二關通過" if run.phase == Run.Phase.WON else "本輪結束"
		detail.text = "第 %d 關　%s / %s 分\n氣球 %s　＋　標記連鎖 %s" % [
			run.level + 1, Rules.score_text(run.score), Rules.score_text(Rules.GOALS[run.level]),
			Rules.score_text(run.base_score), Rules.score_text(run.chain_score)]
		if Rules.ARROW_RUNES_ENABLED:
			detail.text += "　＋　符文 %s" % Rules.score_text(run.rune_score)
		if choosing_ball:
			heading.text = "風勢滿格！額外選擇" if run.offer_is_wind else "選擇卡牌"
			progress.text = "風勢獎勵　／　保證稀有" if run.offer_is_wind else "過關整備　／　三選一"
			detail.text += "\n" + _owned_summary()
			for option in rewards.size():
				if option >= run.offers.size():
					rewards[option].visible = false
					continue
				var card := Cards.by_id(run.offers[option])
				var arch_name: String = Cards.ARCH_NAMES[card.arch] if card.arch >= 0 else "中立"
				var suffix := ""
				if card.rarity == "balloon":
					suffix = "（已選 %d/%d）" % [run.picks[card.arch], Cards.MAX_BALLOON_PICKS]
				var parts := card_parts[option]
				parts.title.text = card.name + suffix
				parts.title.add_theme_color_override("font_color", Cards.color_of(card))
				parts.tag.text = "【 %s · %s 】" % [arch_name, Cards.RARITY_NAMES[card.rarity]]
				parts.tag.add_theme_color_override("font_color",
					DANGER if card.rarity == "cost" else MUTED)
				parts.desc.text = card.desc
				parts.icon.texture = _card_icon(card)
				# 稀有雙通道：金邊＋寶石；代價紅邊＋紅標籤
				parts.gem.text = "◆" if card.rarity == "rare" else "◇"
				parts.gem.add_theme_color_override("font_color",
					AMBER if card.rarity == "rare" else BORDER)
				_style_card(rewards[option], card, parts.window)
		elif choosing_rune:
			heading.text = "選一枚符文"
			progress.text = "整備　02 / 03　·　選符文"
			for option in rewards.size():
				card_parts[option].title.text = Rules.RUNE_NAMES[option]
				card_parts[option].desc.text = Rules.RUNE_TEXT[option]
				card_parts[option].tag.text = "【 符文 】"
				card_parts[option].gem.text = "◇"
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

func _card_icon(card: Dictionary) -> Texture2D:
	if card.rarity == "balloon":
		return ARCH_ICONS[card.arch]
	if card.arch >= 0:
		return ARCH_FX_ICONS[card.arch]
	return NEUTRAL_ICONS.get(card.id, ARCH_FX_ICONS[2])

func _style_card(button: Button, card: Dictionary, window: PanelContainer) -> void:
	# 流派色邊框＋深藍底微染流派色；稀有金邊加粗、代價紅邊；hover 發光
	var arch_color: Color = Cards.color_of(card)
	var border := arch_color
	var width := 3
	if card.rarity == "rare":
		border = AMBER
		width = 5
	elif card.rarity == "cost":
		border = DANGER
		width = 4
	var bg := PANEL_SOLID.lerp(arch_color, 0.16)
	var normal := _box(bg, border)
	normal.set_border_width_all(width)
	normal.set_corner_radius_all(16)
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lerp(arch_color, 0.22)
	hover.border_color = border.lerp(Color.WHITE, 0.45)
	hover.shadow_color = Color(arch_color, 0.55)
	hover.shadow_size = 12
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.lerp(AMBER, 0.35)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	var window_style := _box(Color(0.03, 0.07, 0.15, 0.85), arch_color)
	window_style.set_corner_radius_all(12)
	window.add_theme_stylebox_override("panel", window_style)

func _panel_box() -> PanelContainer:
	var panel_container := PanelContainer.new()
	var style := _box(PANEL, BORDER)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, 16)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 8)
	panel_container.add_theme_stylebox_override("panel", style)
	panel_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return panel_container

func _owned_summary() -> String:
	var parts: Array[String] = []
	for arch in 3:
		if run.picks[arch] > 0:
			parts.append("%s×%d" % [Cards.ARCH_NAMES[arch], run.picks[arch]])
	for id in run.owned_order:
		parts.append(Cards.by_id(id).name)
	return "已擁有：" + ("、".join(parts) if not parts.is_empty() else "（尚無）")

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
	typeface.base_font = preload("res://assets/jf-openhuninn.ttf")
	typeface.variation_embolden = 0.15
	result.default_font = typeface
	result.default_font_size = 20
	# 文字陰影確保深底可讀
	for type_name in ["Label", "Button"]:
		result.set_color("font_shadow_color", type_name, Color(0, 0, 0, 0.65))
		result.set_constant("shadow_offset_x", type_name, 2)
		result.set_constant("shadow_offset_y", type_name, 2)
	result.set_color("font_color", "Button", CREAM)
	result.set_color("font_hover_color", "Button", Color.WHITE)
	result.set_color("font_pressed_color", "Button", INK)
	result.set_color("font_disabled_color", "Button", Color(MUTED, 0.45))
	result.set_color("font_focus_color", "Button", CREAM)
	# 按鈕三態＋禁用態：normal 深藍 / hover 亮藍金邊發光 / pressed 金底 / disabled 暗淡
	var normal := _box(PANEL_LIGHT, BORDER)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	result.set_stylebox("normal", "Button", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#24508f")
	hover.border_color = AMBER
	hover.shadow_color = Color(AMBER, 0.4)
	hover.shadow_size = 8
	result.set_stylebox("hover", "Button", hover)
	result.set_stylebox("pressed", "Button", _box(AMBER, AMBER))
	var disabled := _box(Color(0.04, 0.08, 0.16, 0.7), Color(BORDER, 0.4))
	result.set_stylebox("disabled", "Button", disabled)
	var focus := _box(Color.TRANSPARENT, CREAM)
	focus.set_border_width_all(2)
	result.set_stylebox("focus", "Button", focus)
	return result

func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = border
	result.set_border_width_all(2)
	result.set_corner_radius_all(12)
	return result
