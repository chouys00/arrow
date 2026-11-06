extends RefCounted

const Rules = preload("res://game/rules.gd")

var equipped_rune: int
var position: Vector2
var hits := 0
var marked := false
var base := 0
var chain := 0
var rune := 0

func _init(slot_rune: int, origin: Vector2) -> void:
	equipped_rune = slot_rune
	position = origin

func intersections(end: Vector2, balloons: Array[Dictionary]) -> Array[Dictionary]:
	var contacts: Array[Dictionary] = []
	for balloon in balloons:
		if not Rules.balloon_visible(balloon):
			continue
		# In the arrow's frame, sweep the moving balloon past the visible arrow.
		var previous: Vector2 = balloon.get("previous_pos", balloon.pos)
		var from := previous - position
		var to: Vector2 = balloon.pos - end
		var radius := float(balloon.radius) + (Rules.WIDE_HIT_MARGIN if equipped_rune == 2 else 0.0)
		if maxf(from.x, to.x) < -Rules.ARROW_LENGTH - radius - 1.25 \
				or minf(from.x, to.x) > radius + 1.25 \
				or minf(from.y, to.y) > radius + 5.0 or maxf(from.y, to.y) < -radius - 5.0:
			continue
		var time := _segment_contact(from, to, Rules.ARROW_TAIL, Vector2.ZERO,
			radius + Rules.ARROW_SHAFT_WIDTH * 0.5)
		var feather_radius := radius + Rules.ARROW_FEATHER_WIDTH * 0.5
		time = minf(time, _segment_contact(from, to, Rules.ARROW_FEATHER_UP,
			Rules.ARROW_FEATHER_END, feather_radius))
		time = minf(time, _segment_contact(from, to, Rules.ARROW_FEATHER_DOWN,
			Rules.ARROW_FEATHER_END, feather_radius))
		time = minf(time, _segment_contact(from, to, Rules.ARROW_HEAD_UP, Vector2.ZERO, radius))
		time = minf(time, _segment_contact(from, to, Rules.ARROW_HEAD_DOWN, Vector2.ZERO, radius))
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

func pop(balloon: Dictionary) -> int:
	var balloon_kind: int = balloon.kind
	var points: int = Rules.BALLOON_POINTS[balloon_kind]
	var mark_points := Rules.MARK_BONUS if marked else 0
	var gold_points := Rules.GOLD_BONUS if balloon_kind == 1 and equipped_rune == 0 else 0
	base += points
	chain += mark_points
	rune += gold_points
	hits += 1
	marked = marked or balloon_kind == 3
	return points + mark_points + gold_points

func settle() -> void:
	if hits >= 2 and equipped_rune == 1:
		rune += Rules.CHAIN_BONUS

func total() -> int:
	return base + chain + rune
