extends RefCounted

const Rules = preload("res://game/rules.gd")

const OPENING_HEIGHT := 485.0
const WAVE_INTERVAL := 1.65
const REFILL_DELAY := 0.6
const EXIT_TAIL := 16.0

var active: Array[Dictionary] = []
var remaining := 0
var base_weights := PackedFloat32Array()
var next_id := 0
var refill: Dictionary[int, Vector2] = {}
var spawned_by_kind := [0, 0, 0, 0, 0]
var speed_factor := 1.0
var lane_limit := 16
var rng: RandomNumberGenerator

func begin(total: int, limit: int, weights: Array, random: RandomNumberGenerator, speed_scale := 1.0) -> void:
	active.clear()
	spawned_by_kind = [0, 0, 0, 0, 0]
	speed_factor = speed_scale
	lane_limit = limit
	remaining = total
	base_weights = PackedFloat32Array(weights)
	refill.clear()
	next_id = 0
	rng = random
	var first := INF
	for slot in mini(limit, total):
		var x := 320.0 + slot * 810.0 / maxf(limit - 1, 1)
		var balloon := _new_balloon(slot, x)
		var crossing_age := (_entry_y(balloon) - OPENING_HEIGHT) / float(balloon.speed)
		var flight := (_drift_x(balloon, crossing_age) - Rules.ARCHER_X - Rules.ARROW_LENGTH) / Rules.SPEED
		var entry := (slot % Rules.BALLOON_GROUPS) * WAVE_INTERVAL + flight - crossing_age
		balloon.entry_delay = entry
		first = minf(first, entry)
		active.append(balloon)
	# Start the earliest ball just inside the mask, and the rest below it.
	for balloon in active:
		balloon.entry_delay -= first
		if is_zero_approx(balloon.entry_delay):
			balloon.pos.y -= 4.0

func _new_balloon(slot: int, x: float) -> Dictionary:
	var kind := rng.rand_weighted(effective_weights(slot))
	spawned_by_kind[kind] += 1
	remaining -= 1
	var radius := 29.0 if kind == 2 else 26.0
	var balloon := {"id": next_id, "kind": kind, "slot": slot, "lane_x": x,
		"radius": radius, "speed": rng.randf_range(Rules.BALLOON_SPEEDS[kind][0], Rules.BALLOON_SPEEDS[kind][1]) * speed_factor,
		"amplitude": rng.randf_range(12.0, 28.0), "period": rng.randf_range(4.0, 7.0),
		"phase": rng.randf_range(0.0, TAU), "age": 0.0, "entry_delay": 0.0}
	balloon.pos = Vector2(_drift_x(balloon, 0.0), _entry_y(balloon))
	next_id += 1
	return balloon

func _entry_y(balloon: Dictionary) -> float:
	return Rules.FIELD.end.y + float(balloon.radius)

func _drift_x(balloon: Dictionary, age: float) -> float:
	return float(balloon.lane_x) + float(balloon.amplitude) * sin(
		float(balloon.phase) + TAU * age / float(balloon.period))

func effective_weights(slot := -1) -> PackedFloat32Array:
	var result := base_weights.duplicate()
	for balloon in active:
		result[balloon.kind] *= Rules.BALLOON_REPEAT_FACTOR
	# 巨箭球生成加權：前 12 道正常，最後 4 道（最靠右）大幅降低，避免後段射中變大浪費
	if slot >= 0 and result.size() > 4 and slot >= lane_limit - 4:
		result[4] *= 0.2
	return result

func tick(delta: float) -> void:
	var escaped: Array[Dictionary] = []
	for balloon in active:
		balloon.previous_pos = balloon.pos
		var delay: float = balloon.get("entry_delay", 0.0)
		if delay > delta:
			balloon.entry_delay = delay - delta
			continue
		var elapsed := delta - delay
		balloon.pos.y -= balloon.speed * elapsed
		# Stationary targets used by the rule checks have no drift.
		if not balloon.has("lane_x"):
			continue
		balloon.entry_delay = 0.0
		balloon.age += elapsed
		if balloon.pos.y + balloon.radius + EXIT_TAIL <= Rules.FIELD.position.y:
			# 總球數當時鐘：飄出畫面即消失，消耗總數後由下方補新球。
			escaped.append(balloon)
		balloon.pos.x = _drift_x(balloon, balloon.age)
	for balloon in escaped:
		active.erase(balloon)
		if balloon.has("lane_x") and remaining > 0:
			refill[balloon.slot] = Vector2(balloon.lane_x + rng.randf_range(-30.0, 30.0), REFILL_DELAY)
	for slot in refill.keys():
		var pending: Vector2 = refill[slot]
		pending.y -= delta
		if pending.y > 0.0:
			refill[slot] = pending
			continue
		if remaining > 0:
			active.append(_new_balloon(slot, pending.x))
		refill.erase(slot)

func take(id: int) -> Dictionary:
	for index in active.size():
		if active[index].id != id:
			continue
		var balloon := active.pop_at(index) as Dictionary
		if balloon.has("lane_x") and remaining > 0:
			var slot: int = balloon.slot
			refill[slot] = Vector2(balloon.lane_x + rng.randf_range(-30.0, 30.0), REFILL_DELAY)
		return balloon
	return {}

func gust() -> void:
	# 陣風：全場氣球種類、速度、車道重抽，位置保留。
	for balloon in active:
		if not balloon.has("lane_x"):
			continue
		var kind := rng.rand_weighted(effective_weights(balloon.slot))
		balloon.kind = kind
		balloon.radius = 29.0 if kind == 2 else 26.0
		balloon.speed = rng.randf_range(Rules.BALLOON_SPEEDS[kind][0], Rules.BALLOON_SPEEDS[kind][1]) * speed_factor
		balloon.lane_x = clampf(float(balloon.lane_x) + rng.randf_range(-60.0, 60.0), 320.0, 1130.0)
		balloon.pos.x = _drift_x(balloon, balloon.age)
		balloon.previous_pos = balloon.pos

func nearby(center: Vector2, radius: float) -> Array[int]:
	var result: Array[int] = []
	for balloon in active:
		if Rules.balloon_visible(balloon) and center.distance_to(balloon.pos) <= radius:
			result.append(balloon.id)
	result.sort()
	return result
