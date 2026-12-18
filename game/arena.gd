extends Node2D

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")
const INK := Color("#0a1628")
const LINE := Color("#3d6e8f")

const TEX_BG := preload("res://assets/art/background.png")
const TEX_BALLOONS := [
	preload("res://assets/art/balloon_normal.png"),
	preload("res://assets/art/balloon_gold.png"),
	preload("res://assets/art/balloon_explosive.png"),
	preload("res://assets/art/balloon_marked.png"),
	preload("res://assets/art/balloon_wind.png"),
]
const TEX_IDLE := preload("res://assets/art/archer_idle.png")
const TEX_DRAW := preload("res://assets/art/archer_draw.png")
const TEX_RELEASE := preload("res://assets/art/archer_release.png")
const TEX_ARROW := preload("res://assets/art/arrow.png")
const TEX_EXPLOSION := preload("res://assets/art/fx_explosion.png")
const TEX_POP := preload("res://assets/art/fx_pop.png")
const TEX_MARK := preload("res://assets/art/fx_mark.png")
const TEX_GUST := preload("res://assets/art/fx_gust.png")
const TEX_WIND := preload("res://assets/art/fx_wind.png")
const FONT := preload("res://assets/jf-openhuninn.ttf")

var run: Run
var effects: Array[Dictionary] = []
var release_timer := 0.0
var gust_timer := 0.0
var prev_shots := 0
var prev_gust := -1
var time := 0.0
var shake_timer := 0.0
var hitstop_until_msec := 0

func fx(at: Vector2, kind: String) -> void:
	# 變大特效（kind 4=巨箭漩渦，不顯示分數）
	effects.append({"pos": at, "kind": 4,
		"color": Color("#35c4e8"), "points": 0, "age": 0.0})

func pop(at: Vector2, kind: int, points: int) -> void:
	effects.append({"pos": at, "kind": kind, "color": Rules.BALLOON_COLORS[kind],
		"points": points, "age": 0.0})
	if kind == 2:
		# 爆炸：輕微震屏 + 頓幀（純視覺，45ms 後恢復）
		shake_timer = 0.35
		Engine.time_scale = 0.08
		hitstop_until_msec = Time.get_ticks_msec() + 45

func _process(delta: float) -> void:
	if hitstop_until_msec > 0 and Time.get_ticks_msec() >= hitstop_until_msec:
		hitstop_until_msec = 0
		Engine.time_scale = 1.0
	shake_timer = maxf(0.0, shake_timer - delta / maxf(Engine.time_scale, 0.01))
	time += delta
	release_timer = maxf(0.0, release_timer - delta)
	gust_timer = maxf(0.0, gust_timer - delta)
	if run != null:
		if run.shots.size() > prev_shots:
			release_timer = 0.4
		prev_shots = run.shots.size()
		if prev_gust >= 0 and run.gust_charges < prev_gust:
			gust_timer = 0.7
		prev_gust = run.gust_charges
	for index in range(effects.size() - 1, -1, -1):
		effects[index].age += delta
		if effects[index].age >= 0.8:
			effects.remove_at(index)
	queue_redraw()

func _draw() -> void:
	var field := Rules.FIELD
	if shake_timer > 0.0:
		var magnitude := 7.0 * shake_timer / 0.35
		draw_set_transform(Vector2(randf_range(-magnitude, magnitude),
			randf_range(-magnitude, magnitude)), 0.0, Vector2.ONE)
	draw_texture_rect(TEX_BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.05, 0.12, 0.25))
	draw_rect(field, Color(0.05, 0.12, 0.25, 0.18))
	for x in range(208, 1238, 52):
		draw_line(Vector2(x, 129), Vector2(x, 138), LINE, 2.0)
		draw_line(Vector2(x, 590), Vector2(x, 601), LINE, 2.0)
	var origin := run.origin()
	if run.phase == Run.Phase.SHOOTING:
		for index in 11:
			var a := 0.25 + 0.55 * (0.5 + 0.5 * sin(time * 4.0 - index * 0.6))
			draw_circle(origin + Vector2(46.0 + index * 11.0, 0.0), 1.8,
				Color(0.75, 0.9, 1.0, a), true, -1, true)
	_draw_archer(origin)
	for balloon in run.field.active:
		if Rules.balloon_visible(balloon) or (balloon.pos.y < field.position.y
				and balloon.pos.y + balloon.radius + 16.0 > field.position.y):
			_draw_balloon(balloon)
	for zone in run.fire_zones:
		var flicker := 0.75 + 0.25 * sin(time * 18.0 + zone.pos.x)
		draw_circle(zone.pos, 120.0, Color(1.0, 0.45, 0.15, 0.20 * flicker))
		draw_arc(zone.pos, 120.0, 0, TAU, 48, Color(1.0, 0.6, 0.25, 0.55 * flicker), 3.0, true)
		draw_texture_rect(TEX_EXPLOSION, Rect2(zone.pos - Vector2(70, 70), Vector2(140, 140)),
			false, Color(1, 1, 1, 0.35 * flicker))
	for shot in run.shots:
		var tip: Vector2 = shot.position
		# 巨箭變大：視覺尺寸隨變大次數放大，判定寬度同步增加
		var scale := 1.0 + 0.55 * shot.grow_level
		var size := Vector2(76, 25) * scale
		var dir: Vector2 = shot.velocity.normalized()
		draw_line(tip - dir * size.x, tip - dir * (size.x + 44.0),
			Color(0.35, 0.85, 1, 0.65) if shot.grow_level > 0 else Color(0.7, 0.9, 1, 0.35),
			2.0 + 2.5 * shot.grow_level, true)
		if shot.grow_level > 0:
			draw_circle(tip - dir * size.x * 0.5, 16.0 * scale, Color(0.3, 0.85, 1, 0.18))
		draw_set_transform(tip, shot.velocity.angle(), Vector2.ONE)
		draw_texture_rect(TEX_ARROW, Rect2(-Vector2(size.x, size.y * 0.5), size), false,
			Color(0.75, 0.97, 1.0) if shot.grow_level > 0 else Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if gust_timer > 0.0:
		var t := 1.0 - gust_timer / 0.7
		for row in 3:
			var gx := lerpf(120.0, 1050.0, t) - row * 90.0
			var gy := 230.0 + row * 130.0 + sin(time * 9.0 + row) * 12.0
			draw_texture_rect(TEX_GUST, Rect2(gx, gy, 220, 133), false,
				Color(1, 1, 1, 0.75 * (1.0 - t * 0.5)))
	for effect in effects:
		_draw_effect(effect)
	draw_rect(Rect2(0, 0, 1280, field.position.y), INK)
	draw_rect(Rect2(0, field.end.y, 1280, 118), INK)
	draw_rect(Rect2(field.end.x, 0, 1280 - field.end.x, 720), INK)
	draw_rect(field, LINE, false, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_effect(effect: Dictionary) -> void:
	var age: float = effect.age
	var pos: Vector2 = effect.pos
	var kind: int = effect.kind
	var fade := 1.0 - age / 0.8
	var tex: Texture2D = TEX_POP
	var base := 92.0
	if kind == 2:
		tex = TEX_EXPLOSION
		base = 210.0
	elif kind == 3:
		tex = TEX_MARK
		base = 120.0
	elif kind == 4:
		tex = TEX_WIND
		base = 130.0
	elif kind == 5:
		tex = TEX_GUST
		base = 110.0
	# 破裂縮放彈跳：先脹大再回彈（squash & stretch）
	var bounce := 1.0 + 0.4 * sin(minf(age / 0.28, 1.0) * PI) * (1.0 - age / 0.8)
	var grow := base * (0.55 + age * 1.15) * bounce
	var squash := Vector2(grow * (2.0 - bounce) * 0.92, grow)
	draw_texture_rect(tex, Rect2(pos - squash * 0.5, squash),
		false, Color(1, 1, 1, fade))
	if kind == 2:
		draw_arc(pos, 30.0 + age * 230.0, 0, TAU, 48,
			Color(1.0, 0.55, 0.25, fade * 0.8), 4.0, true)
	var color: Color = effect.color
	color.a = fade
	# 分數浮字彈跳：字級先放大回彈，位置帶輕微弧線
	var font_size := roundi(26.0 * (1.0 + 0.55 * exp(-age * 7.0) * cos(age * 18.0)))
	var sway := sin(age * 9.0) * 4.0 * (1.0 - age / 0.8)
	if effect.points > 0:
		draw_string(FONT, pos + Vector2(-15 + sway, -34 - age * 56),
			"+" + Rules.score_text(effect.points), HORIZONTAL_ALIGNMENT_LEFT, -1,
			maxi(font_size, 18), color)

func _draw_archer(at: Vector2) -> void:
	var tex: Texture2D = TEX_IDLE
	var height := 118.0
	if release_timer > 0.0:
		tex = TEX_RELEASE
	elif run.phase == Run.Phase.SHOOTING:
		tex = TEX_DRAW
	var width := height * tex.get_width() / tex.get_height()
	var rect := Rect2(at + Vector2(-width * 0.62, -height * 0.52), Vector2(width, height))
	draw_texture_rect(tex, rect, false)

func _draw_balloon(balloon: Dictionary) -> void:
	var at: Vector2 = balloon.pos
	var radius: float = balloon.radius
	var tex: Texture2D = TEX_BALLOONS[balloon.kind]
	var bob := sin(time * 2.2 + at.x * 0.05) * 0.03
	var width := radius * 2.15 * (1.0 + bob)
	var height := radius * 2.15 * tex.get_height() / tex.get_width() * (1.0 - bob)
	var rect := Rect2(at - Vector2(width * 0.5, height * (0.42 + bob)), Vector2(width, height))
	draw_texture_rect(tex, rect, false)
	if balloon.kind == 3:
		var pulse := 0.35 + 0.3 * sin(time * 5.0)
		draw_arc(at, radius + 7.0, 0, TAU, 40, Color(0.8, 0.55, 1.0, pulse), 2.5, true)
	elif balloon.kind == 4:
		var pulse := 0.35 + 0.3 * sin(time * 6.0)
		draw_arc(at, radius + 7.0, time * 2.0, time * 2.0 + TAU * 0.75, 40,
			Color(0.3, 0.85, 1.0, pulse), 3.0, true)
