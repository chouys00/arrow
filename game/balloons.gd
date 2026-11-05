extends RefCounted

const Rules = preload("res://game/rules.gd")

var active: Array[Dictionary] = []
var queue: Array[int] = []
var cap := 0
var next_id := 0

func begin(total: int, limit: int, weights: Array[int], rng: RandomNumberGenerator) -> void:
	active.clear()
	queue.clear()
	cap = limit
	next_id = 0
	for index in total:
		queue.append(rng.rand_weighted(PackedFloat32Array(weights)))
	# Keep a gold target available in every opening wave.
	queue[rng.randi_range(0, cap - 1)] = 1
	refill(true)

func refill(opening: bool = false) -> void:
	for slot in cap:
		if queue.is_empty():
			break
		if active.any(func(balloon: Dictionary) -> bool: return balloon.slot == slot):
			continue
		var kind: int = queue.pop_front()
		var x := 320.0 + slot * 810.0 / maxf(cap - 1, 1)
		var y := 227.0 + (slot % 3) * 108.0 if opening else Rules.FIELD.end.y + 28.0
		active.append({"id": next_id, "kind": kind, "slot": slot, "pos": Vector2(x, y),
			"radius": 29.0 if kind == 2 else 26.0, "speed": 45.0 + slot * 6.0})
		next_id += 1

func tick(delta: float) -> void:
	for balloon in active:
		balloon.pos.y -= balloon.speed * delta
		if balloon.pos.y < Rules.FIELD.position.y - balloon.radius:
			balloon.pos.y = Rules.FIELD.end.y + balloon.radius

func take(id: int) -> Dictionary:
	for index in active.size():
		if active[index].id == id:
			return active.pop_at(index)
	return {}

func nearby(center: Vector2, radius: float) -> Array[int]:
	var result: Array[int] = []
	for balloon in active:
		if center.distance_to(balloon.pos) <= radius:
			result.append(balloon.id)
	result.sort()
	return result
