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
	var segment := end - position
	for balloon in balloons:
		var offset: Vector2 = position - balloon.pos
		var radius := float(balloon.radius) + (Rules.WIDE_HIT_MARGIN if equipped_rune == 2 else 0.0)
		var c := offset.length_squared() - radius * radius
		var time := 0.0
		if c > 0.0:
			var a := segment.length_squared()
			var b := offset.dot(segment)
			var discriminant := b * b - a * c
			if a == 0.0 or discriminant < 0.0:
				continue
			time = (-b - sqrt(discriminant)) / a
		if time >= 0.0 and time <= 1.0:
			contacts.append({"id": balloon.id, "time": time})
	contacts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.id < b.id if a.time == b.time else a.time < b.time)
	return contacts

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
