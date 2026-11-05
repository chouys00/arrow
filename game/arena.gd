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
	var aim := get_global_mouse_position()
	var direction := Vector2.RIGHT
	if run.phase == Run.Phase.SHOOTING and field.has_point(aim) and aim.x > origin.x:
		direction = origin.direction_to(aim)
		for index in 11:
			draw_circle(origin + direction * (34.0 + index * 11.0), 1.6, Color("#a5ad87"), true, -1, true)
		draw_arc(aim, 9.0, 0, TAU, 24, PAPER, 1.3, true)
	_draw_archer(origin, direction)
	for balloon in run.field.active:
		var pos: Vector2 = balloon.pos
		if pos.y >= field.position.y + 8 and pos.y <= field.end.y - 8:
			_draw_balloon(balloon)
	if run.shot != null:
		var shot := run.shot
		var tip := shot.position
		var side := shot.direction.orthogonal()
		var tail := tip - shot.direction * 39.0
		draw_line(tail, tip, PAPER, 2.5, true)
		var shoulder := tip - shot.direction * 10.0
		draw_colored_polygon(PackedVector2Array([tip, shoulder + side * 4.0,
			shoulder - side * 4.0]), Color("#f5c56c"))
		var fletching := tip - shot.direction * 29.0
		draw_line(tail + side * 4.0, fletching, PAPER, 2.0, true)
		draw_line(tail - side * 4.0, fletching, PAPER, 2.0, true)
	for effect in effects:
		var age: float = effect.age
		var pos: Vector2 = effect.pos
		var color: Color = effect.color
		color.a = 1.0 - age / 0.8
		draw_arc(pos, 18.0 + age * 80.0, 0, TAU, 32, color, 2.0, true)
		draw_string(ThemeDB.fallback_font, pos + Vector2(-15, -24 - age * 56),
			"+%d" % effect.points, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, color)
	# Frame masks keep entering and exiting targets inside the range.
	draw_rect(Rect2(0, 91, 1280, 37), INK)
	draw_rect(Rect2(0, field.end.y, 1280, 118), INK)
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
