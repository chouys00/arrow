extends Node2D

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")
const INK := Color("#0c2325")
const PAPER := Color("#f3e3ba")
const LINE := Color("#436461")
const SYMBOLS := ["○", "◆", "×", "+"]

var run: Run
var effects: Array[Dictionary] = []

func pop(at: Vector2, kind: int, points: int) -> void:
	effects.append({"pos": at, "color": Rules.BALLOON_COLORS[kind], "points": points, "age": 0.0})

func _process(delta: float) -> void:
	for index in range(effects.size() - 1, -1, -1):
		effects[index].age += delta
		if effects[index].age >= 0.8:
			effects.remove_at(index)
	queue_redraw()

func _draw() -> void:
	var field := Rules.FIELD
	draw_rect(Rect2(0, 0, 1280, 720), INK)
	draw_rect(field, Color("#143638"))
	draw_circle(Vector2(1050, 234), 67, Color("#6d765c"), true, -1, true)
	for index in 42:
		var star := Vector2(205 + (index * 83) % 1000, 155 + (index * 47) % 228)
		if star.distance_to(Vector2(1050, 234)) > 73.0:
			draw_circle(star, 1.5 if index % 7 == 0 else 0.8, Color("#67827a"), true, -1, true)
	for band in 4:
		var points := PackedVector2Array([Vector2(field.position.x, field.end.y)])
		for step in 31:
			var x := field.position.x + field.size.x * step / 30.0
			var y := 438.0 + band * 39.0 + sin(step * 0.29 + band) * 26.0
			points.append(Vector2(x, y))
		points.append(field.end)
		draw_colored_polygon(points, Color("#1c4140").lerp(INK, band * 0.18))
	for x in range(208, 1238, 52):
		draw_line(Vector2(x, 129), Vector2(x, 138), LINE)
		draw_line(Vector2(x, 590), Vector2(x, 601), LINE)
	draw_line(Vector2(172, 145), Vector2(172, 585), LINE, 1.0)
	var origin := run.origin()
	if run.phase == Run.Phase.SHOOTING:
		for index in 11:
			draw_circle(origin + Vector2(38.0 + index * 11.0, 0.0), 1.6, Color("#a5ad87"), true, -1, true)
	_draw_archer(origin, Vector2.RIGHT)
	for balloon in run.field.active:
		if Rules.balloon_visible(balloon) or (balloon.pos.y < field.position.y
				and balloon.pos.y + balloon.radius + 16.0 > field.position.y):
			_draw_balloon(balloon)
	for shot in run.shots:
		var tip := shot.position
		draw_line(tip + Rules.ARROW_TAIL, tip, PAPER, Rules.ARROW_SHAFT_WIDTH, true)
		draw_colored_polygon(PackedVector2Array([tip, tip + Rules.ARROW_HEAD_DOWN,
			tip + Rules.ARROW_HEAD_UP]), Color("#f5c56c"))
		draw_line(tip + Rules.ARROW_FEATHER_DOWN, tip + Rules.ARROW_FEATHER_END,
			PAPER, Rules.ARROW_FEATHER_WIDTH, true)
		draw_line(tip + Rules.ARROW_FEATHER_UP, tip + Rules.ARROW_FEATHER_END,
			PAPER, Rules.ARROW_FEATHER_WIDTH, true)
	for effect in effects:
		var age: float = effect.age
		var pos: Vector2 = effect.pos
		var color: Color = effect.color
		color.a = 1.0 - age / 0.8
		draw_arc(pos, 18.0 + age * 80.0, 0, TAU, 32, color, 2.0, true)
		draw_string(ThemeDB.fallback_font, pos + Vector2(-15, -24 - age * 56),
			"+" + Rules.score_text(effect.points), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, color)
	# Frame masks keep entering and exiting targets inside the range.
	draw_rect(Rect2(0, 0, 1280, field.position.y), INK)
	draw_rect(Rect2(0, field.end.y, 1280, 118), INK)
	draw_rect(Rect2(field.end.x, 0, 1280 - field.end.x, 720), INK)
	draw_rect(field, LINE, false, 2.0)

func _draw_archer(at: Vector2, direction: Vector2) -> void:
	draw_circle(at + Vector2(-20, -17), 16, Color("#c6d9bb"), true, -1, true)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-38, -11), at + Vector2(-10, -30),
		at + Vector2(-9, 4), at + Vector2(1, 35), at + Vector2(-41, 35)]), Color("#638e77"))
	draw_line(at + Vector2(-26, 0), at + direction * 18, PAPER, 5.0, true)
	var bow := at + direction * 8
	var angle := direction.angle()
	draw_arc(bow, 26, angle - 1.05, angle + 1.05, 24, Color("#f5c56c"), 4.0, true)
	draw_line(bow + Vector2.from_angle(angle - 1.05) * 26,
		bow + Vector2.from_angle(angle + 1.05) * 26, PAPER, 1.0, true)

func _draw_balloon(balloon: Dictionary) -> void:
	var at: Vector2 = balloon.pos
	var radius: float = balloon.radius
	var color: Color = Rules.BALLOON_COLORS[balloon.kind]
	draw_polyline(PackedVector2Array([at + Vector2(0, radius), at + Vector2(-3, radius + 9),
		at + Vector2(4, radius + 16)]), color.darkened(0.24), 1.5, true)
	draw_circle(at + Vector2(2, 3), radius + 2.5, INK, true, -1, true)
	draw_circle(at, radius, color, true, -1, true)
	draw_arc(at, radius - 5, 3.5, 4.8, 12, color.lightened(0.55), 2.4, true)
	var symbol: String = SYMBOLS[balloon.kind]
	var font := preload("res://assets/NotoSansTC.ttf")
	var width := font.get_string_size(symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	draw_string(font, at + Vector2(-width / 2, 8), symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, INK)
