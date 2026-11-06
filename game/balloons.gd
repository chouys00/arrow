extends RefCounted

const Rules = preload("res://game/rules.gd")

var active: Array[Dictionary] = []
var remaining := 0
var base_weights := PackedFloat32Array()
var random := RandomNumberGenerator.new()
var cap := 0
var next_id := 0
var lane_y: Array[float] = []

func begin(total: int, limit: int, weights: Array[int], rng: RandomNumberGenerator) -> void:
	active.clear()
	remaining = total
	base_weights = PackedFloat32Array(weights)
	random = rng
	cap = limit
	next_id = 0
	lane_y.clear()
	var top := Rules.FIELD.position.y - Rules.BALLOON_MARGIN
	var span := Rules.FIELD.size.y + 2.0 * Rules.BALLOON_MARGIN
	for slot in cap:
		# Offset distant lanes so groups line up when the arrow reaches them.
		var flight := (_lane_x(slot) - Rules.ARCHER_X - Rules.ARROW_LENGTH) / Rules.SPEED
		var phase := 48.0 + (slot % Rules.BALLOON_GROUPS) * span / Rules.BALLOON_GROUPS
		lane_y.append(top + fposmod(phase + flight * Rules.BALLOON_SPEED, span))
		_spawn(slot)

func _lane_x(slot: int) -> float:
	return 320.0 + slot * 810.0 / maxf(cap - 1, 1)

func _spawn(slot: int) -> void:
	if remaining <= 0:
		return
	# 開場與補位都依當下在場數量抽選，不預抽候補球種。
	var kind := random.rand_weighted(effective_weights())
	remaining -= 1
	active.append({"id": next_id, "kind": kind, "slot": slot, "pos": Vector2(_lane_x(slot), lane_y[slot]),
		"radius": 29.0 if kind == 2 else 26.0, "speed": Rules.BALLOON_SPEED})
	next_id += 1

func effective_weights() -> PackedFloat32Array:
	var result := base_weights.duplicate()
	for balloon in active:
		result[balloon.kind] *= Rules.BALLOON_REPEAT_FACTOR
	return result

func tick(delta: float) -> void:
	var top := Rules.FIELD.position.y - Rules.BALLOON_MARGIN
	var span := Rules.FIELD.size.y + 2.0 * Rules.BALLOON_MARGIN
	var wrapped: Array[int] = []
	for slot in cap:
		lane_y[slot] -= Rules.BALLOON_SPEED * delta
		if lane_y[slot] < top:
			lane_y[slot] = top + fposmod(lane_y[slot] - top, span)
			wrapped.append(slot)
	for balloon in active:
		balloon.pos.y -= balloon.speed * delta
		if balloon.pos.y < top:
			balloon.pos.y = top + fposmod(balloon.pos.y - top, span)
	for slot in wrapped:
		if not active.any(func(balloon: Dictionary) -> bool: return balloon.slot == slot):
			_spawn(slot)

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
