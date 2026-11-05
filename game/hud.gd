extends CanvasLayer

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")
const CREAM := Color("#f3e3ba")
const MUTED := Color("#a5bcb1")
const AMBER := Color("#f5c56c")

signal start_requested
signal slot_requested(slot: int)
signal reward_requested(category: int)

var run: Run
var screen := Control.new()
var header: Label
var status: Label
var footer: Label
var overlay: ColorRect
var panel: VBoxContainer
var heading: Label
var detail: Label
var slots: Array[Button] = []
var rewards: Array[Button] = []
var start: Button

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

	overlay = ColorRect.new()
	overlay.color = Color("#081819dd")
	screen.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation", 18)
	panel.custom_minimum_size.x = 840
	center.add_child(panel)
	heading = _label("", 48, CREAM)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(heading)
	detail = _label("", 21, MUTED)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(detail)
	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation", 8)
	panel.add_child(choices)
	for category in 3:
		var choice := _button("")
		choice.custom_minimum_size.y = 54
		choice.pressed.connect(func() -> void: reward_requested.emit(category))
		choices.add_child(choice)
		rewards.append(choice)
	start = _button("開始試射")
	start.custom_minimum_size = Vector2(240, 58)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(func() -> void: start_requested.emit())
	panel.add_child(start)

func refresh() -> void:
	var playing := run.phase == Run.Phase.SHOOTING
	var choosing := run.phase == Run.Phase.REWARD
	overlay.visible = not playing
	header.text = "第 %d / 3 關　　%d / %d 分" % [run.level + 1, run.score, Rules.GOALS[run.level]]
	var rune_names: PackedStringArray = []
	for rune in run.runes:
		rune_names.append(Rules.RUNE_NAMES[rune])
	var build := "符文：%s" % "、".join(rune_names) if not rune_names.is_empty() else "尚無符文"
	status.text = "氣球剩餘 %02d　·　箭矢 %d / %d\n%s" % [
		run.field.active.size() + run.field.queue.size(), run.quiver.size() - run.quiver.count(-1),
		Rules.ARROWS, build]
	footer.text = "W/S 或 ↑↓ 移動　｜　左鍵射擊\n%s" % (
		"上一箭 +%d 分" % run.last_shot if run.last_shot >= 0 else "滑鼠瞄準　｜　1–5 選箭")
	for slot in slots.size():
		var kind := run.quiver[slot] if slot < run.quiver.size() else -1
		slots[slot].text = "%02d\n%s" % [slot + 1, Rules.ARROW_NAMES[kind] if kind >= 0 else "已用完"]
		slots[slot].disabled = not playing or kind < 0
		slots[slot].set_pressed_no_signal(kind >= 0 and slot == run.selected)
	if playing:
		return
	start.visible = not choosing
	for choice in rewards:
		choice.visible = choosing
	if run.phase == Run.Phase.READY:
		heading.text = "風弦"
		detail.text = "夜間靶場　/　每關五支箭，連過三關\n\nW/S 或 ↑↓ 移動　｜　滑鼠瞄準與射擊　｜　1–5 選箭\n青色 ○ 普通　　金色 ◆ 20 分　　紅色 × 爆裂　　紫色 + 標記"
		start.text = "開始試射"
	else:
		heading.text = "選一項獎勵" if choosing else ("三關通過" if run.phase == Run.Phase.WON else "本輪結束")
		detail.text = "第 %d 關　%d / %d 分\n氣球 %d　＋　標記連鎖 %d　＋　符文 %d" % [
			run.level + 1, run.score, Rules.GOALS[run.level], run.base_score, run.chain_score, run.rune_score]
		if choosing:
			rewards[0].text = "氣球池　｜　提高%s在後續關卡的出現機率" % Rules.BALLOON_NAMES[run.offers[0]]
			rewards[1].text = "箭筒　｜　%s替換一格普通箭" % Rules.ARROW_NAMES[run.offers[1]]
			rewards[2].text = "%s　｜　%s" % [Rules.RUNE_NAMES[run.offers[2]], Rules.RUNE_TEXT[run.offers[2]]]
		else:
			detail.text += "\n整輪得分 %d　｜　場次 %d" % [run.results.reduce(func(a: int, b: int) -> int: return a + b, 0), run.seed_value]
			start.text = "重新開局"
	if choosing:
		rewards[0].grab_focus()
	else:
		start.grab_focus()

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
	result.set_stylebox("normal", "Button", _box(Color("#183639"), Color("#587670")))
	result.set_stylebox("hover", "Button", _box(Color("#275051"), AMBER))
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
