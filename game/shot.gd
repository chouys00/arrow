extends RefCounted

const Rules = preload("res://game/rules.gd")

var kind: int
var position: Vector2
var direction: Vector2
var hits := 0
var marked := false
var base := 0
var chain := 0
var rune := 0

func _init(arrow_kind: int, origin: Vector2, aim: Vector2) -> void:
	kind = arrow_kind
	position = origin
	direction = aim

func intersections(end: Vector2, balloons: Array[Dictionary]) -> Array[Dictionary]:
	var contacts: Array[Dictionary] = []
	var segment := end - position
	for balloon in balloons:
		var offset: Vector2 = position - balloon.pos
		var c := offset.length_squared() - float(balloon.radius) * float(balloon.radius)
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

func pop(balloon: Dictionary, runes: Array[int]) -> int:
	var balloon_kind: int = balloon.kind
	var points: int = Rules.BALLOON_POINTS[balloon_kind]
	var mark_points := Rules.MARK_BONUS if marked else 0
	var gold_points := Rules.GOLD_BONUS if balloon_kind == 1 and runes.has(0) else 0
	base += points
	chain += mark_points
	rune += gold_points
	hits += 1
	marked = marked or balloon_kind == 3
	return points + mark_points + gold_points

func settle(runes: Array[int]) -> void:
	if hits >= 2 and runes.has(1):
		rune += Rules.CHAIN_BONUS

func total() -> int:
	return base + chain + rune
