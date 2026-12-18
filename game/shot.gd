extends RefCounted

const Rules = preload("res://game/rules.gd")

var equipped_rune: int
var position: Vector2
var velocity := Vector2(Rules.SPEED, 0.0)
var hits := 0
var marked := false
var base := 0
var chain := 0
var rune := 0
var bonus := 0 # 能力卡加分（折點/連鎖層/密度/無限迴風）
# --- 能力卡狀態 ---
var shadow := false # 影箭：破球固定 0.5 分、不觸發特殊效果
var margin := 0.0 # 穩手 +8（寬刃符文 +10）
var hunter := false # 獵手節奏：本箭標記加成翻倍
var residual_left := 0 # 餘標：前 N 顆吃標記加成
var mark_count := 0 # 標記後已破球數（乘法標記疊乘）
var folds := 0
var bounced := false
var fold_reward_pending := false
var speed_boosted := false
var mark_chained := false
var jump_triggers := 0
var max_chain_depth := 0

func _init(slot_rune: int, origin: Vector2) -> void:
	equipped_rune = slot_rune
	position = origin
	if slot_rune == 2:
		margin = Rules.WIDE_HIT_MARGIN

func axis() -> Vector2:
	return velocity.normalized()

func intersections(end: Vector2, balloons: Array[Dictionary]) -> Array[Dictionary]:
	var contacts: Array[Dictionary] = []
	var dir := axis()
	var perp := dir.orthogonal()
	var tail := -dir * Rules.ARROW_LENGTH
	var head_up := -dir * 10.0 + perp * 4.0
	var head_down := -dir * 10.0 - perp * 4.0
	var feather_up := tail + perp * 4.0
	var feather_down := tail - perp * 4.0
	var feather_end := tail + dir * 12.0
	for balloon in balloons:
		if not Rules.balloon_visible(balloon):
			continue
		# In the arrow's frame, sweep the moving balloon past the visible arrow.
		var previous: Vector2 = balloon.get("previous_pos", balloon.pos)
		var from := previous - position
		var to: Vector2 = balloon.pos - end
		var radius := float(balloon.radius) + margin
		var seg_min := Vector2(minf(tail.x, 0.0), minf(tail.y, 0.0)) - Vector2.ONE * (radius + 5.0)
		var seg_max := Vector2(maxf(tail.x, 0.0), maxf(tail.y, 0.0)) + Vector2.ONE * (radius + 5.0)
		if maxf(from.x, to.x) < seg_min.x or minf(from.x, to.x) > seg_max.x \
				or minf(from.y, to.y) > seg_max.y or maxf(from.y, to.y) < seg_min.y:
			continue
		var time := _segment_contact(from, to, tail, Vector2.ZERO,
			radius + Rules.ARROW_SHAFT_WIDTH * 0.5)
		var feather_radius := radius + Rules.ARROW_FEATHER_WIDTH * 0.5
		time = minf(time, _segment_contact(from, to, feather_up,
			feather_end, feather_radius))
		time = minf(time, _segment_contact(from, to, feather_down,
			feather_end, feather_radius))
		time = minf(time, _segment_contact(from, to, head_up, Vector2.ZERO, radius))
		time = minf(time, _segment_contact(from, to, head_down, Vector2.ZERO, radius))
		if time <= 1.0:
			contacts.append({"id": balloon.id, "time": time})
	contacts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.id < b.id if a.time == b.time else a.time < b.time)
	return contacts

static func _segment_contact(from: Vector2, to: Vector2, start: Vector2, end: Vector2,
		radius: float) -> float:
	# A thickened segment consists of a strip and two round ends.
	var motion := to - from
	var axis := (end - start).normalized()
	var normal := axis.orthogonal()
	var offset := from - start
	var width := (end - start).length()
	var y := offset.dot(normal)
	var x := offset.dot(axis)
	if absf(y) <= radius and x >= 0.0 and x <= width:
		return 0.0
	var time := minf(_circle_contact(offset, motion, radius),
		_circle_contact(from - end, motion, radius))
	var dy := motion.dot(normal)
	if absf(y) > radius and y * dy < 0.0:
		var crossing := (signf(y) * radius - y) / dy
		var along := x + crossing * motion.dot(axis)
		if along >= 0.0 and along <= width:
			time = minf(time, crossing)
	return time

static func _circle_contact(offset: Vector2, motion: Vector2, radius: float) -> float:
	var c := offset.length_squared() - radius * radius
	if c <= 0.0:
		return 0.0
	var a := motion.length_squared()
	var b := offset.dot(motion)
	var discriminant := b * b - a * c
	if a == 0.0 or b >= 0.0 or discriminant < 0.0:
		return INF
	return (-b - sqrt(discriminant)) / a

func settle() -> void:
	if hits >= 2 and equipped_rune == 1:
		rune += Rules.CHAIN_BONUS

func total() -> int:
	return base + chain + rune + bonus
