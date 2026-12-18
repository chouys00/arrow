extends RefCounted

const Rules = preload("res://game/rules.gd")

const APPEAR_STAGGER := 0.5
const APPEAR_DURATION := 0.35
const REFILL_DELAY := 0.3
const ENTRY_BOOST_FACTOR := 2.6
const ENTRY_BOOST_ZONE := 220.0
const EXIT_TAIL := 16.0

var active: Array[Dictionary] = []
var kind_caps: Array[int] = [99, 2, 2, 2, 2]
var base_weights := PackedFloat32Array()
var next_id := 0
var refill: Dictionary[int, Vector2] = {}
var spawned_by_kind := [0, 0, 0, 0, 0]
var speed_factor := 1.0
var lane_limit := 16
var rng: RandomNumberGenerator

func begin(limit: int, weights: Array, caps: Array, random: RandomNumberGenerator, speed_scale := 1.0) -> void:
	active.clear()
	spawned_by_kind = [0, 0, 0, 0, 0]
	speed_factor = speed_scale
	lane_limit = limit
	kind_caps.assign(caps)
	base_weights = PackedFloat32Array(weights)
	refill.clear()
	next_id = 0
	rng = random
	# 開局預填滿場：四列高度交錯、列內錯開（不消耗 rng），保留一箭掃一列的對齊機會；
	# 高度涵蓋全場上下邊緣，模擬穩態串流，避免第一波同步上飄後與底部補球之間出現空窗。
	var heights: Array[float] = []
	for slot in limit:
		var row := (slot * 7) % 4
		var jitter := fposmod(slot * 0.6180339887, 1.0) * 0.2 - 0.1
		heights.append(clampf(0.125 + row * 0.25 + jitter, 0.02, 0.98))
	for slot in limit:
		var x := 320.0 + slot * 810.0 / maxf(limit - 1, 1)
		var balloon := _new_balloon(slot, x)
		var top := Rules.FIELD.position.y - 6.0
		var bottom := Rules.FIELD.end.y + 6.0
		balloon.pos.y = lerpf(top, bottom, heights[slot])
		balloon.previous_pos = balloon.pos
		balloon.appear = -APPEAR_STAGGER * slot / maxf(limit - 1, 1)
		active.append(balloon)

func _new_balloon(slot: int, x: float) -> Dictionary:
	var kind := rng.rand_weighted(effective_weights(slot))
	spawned_by_kind[kind] += 1
	var radius := 29.0 if kind == 2 else 26.0
	var balloon := {"id": next_id, "kind": kind, "slot": slot, "lane_x": x,
		"radius": radius, "speed": rng.randf_range(Rules.BALLOON_SPEEDS[kind][0], Rules.BALLOON_SPEEDS[kind][1]) * speed_factor,
		"amplitude": rng.randf_range(12.0, 28.0), "period": rng.randf_range(4.0, 7.0),
		"phase": rng.randf_range(0.0, TAU), "age": 0.0, "entry_delay": 0.0, "appear": 1.0}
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
	var counts := [0, 0, 0, 0, 0]
	for balloon in active:
		result[balloon.kind] *= Rules.BALLOON_REPEAT_FACTOR
		counts[balloon.kind] += 1
	# 特殊球場上上限：達上限的種類抽選權重歸零
	for kind in result.size():
		if counts[kind] >= kind_caps[kind]:
			result[kind] = 0.0
	# 巨箭球生成加權：前 12 道正常，最後 4 道（最靠右）大幅降低，避免後段射中變大浪費
	if slot >= 0 and result.size() > 4 and slot >= lane_limit - 4:
		result[4] *= 0.2
	return result

func tick(delta: float) -> void:
	for balloon in active:
		balloon.previous_pos = balloon.pos
		balloon.appear = minf(1.0, float(balloon.get("appear", 1.0)) + delta / APPEAR_DURATION)
		var delay: float = balloon.get("entry_delay", 0.0)
		if delay > delta:
			balloon.entry_delay = delay - delta
			continue
		var elapsed := delta - delay
		# 補球進場加速：從底部快速升入場內再恢復正常速度，縮短破球後的密度空窗。
		var speed_factor_now := 1.0
		if balloon.get("entry_boost", false):
			if balloon.pos.y > Rules.FIELD.end.y - ENTRY_BOOST_ZONE:
				speed_factor_now = ENTRY_BOOST_FACTOR
			else:
				balloon.entry_boost = false
		balloon.pos.y -= balloon.speed * speed_factor_now * elapsed
		# Stationary targets used by the rule checks have no drift.
		if not balloon.has("lane_x"):
			continue
		balloon.entry_delay = 0.0
		balloon.age += elapsed
		if balloon.pos.y + balloon.radius + EXIT_TAIL <= Rules.FIELD.position.y:
			# 循環：飄出頂部後從同一道車道下方飄回，同一顆同球種（速度/擺動保留）。
			balloon.pos.y += Rules.FIELD.size.y + 2.0 * float(balloon.radius) + EXIT_TAIL
			balloon.previous_pos = balloon.pos
		balloon.pos.x = _drift_x(balloon, balloon.age)
	for slot in refill.keys():
		var pending: Vector2 = refill[slot]
		pending.y -= delta
		if pending.y > 0.0:
			refill[slot] = pending
			continue
		var balloon := _new_balloon(slot, pending.x)
		balloon.pos.y = Rules.FIELD.end.y + float(balloon.radius) * 0.4
		balloon.previous_pos = balloon.pos
		balloon.appear = 0.0
		balloon.entry_boost = true
		active.append(balloon)
		refill.erase(slot)

func take(id: int) -> Dictionary:
	for index in active.size():
		if active[index].id != id:
			continue
		var balloon := active.pop_at(index) as Dictionary
		if balloon.has("lane_x"):
			var slot: int = balloon.slot
			refill[slot] = Vector2(balloon.lane_x + rng.randf_range(-30.0, 30.0), REFILL_DELAY)
		return balloon
	return {}

func nearby(center: Vector2, radius: float) -> Array[int]:
	var result: Array[int] = []
	for balloon in active:
		if Rules.balloon_visible(balloon) and center.distance_to(balloon.pos) <= radius:
			result.append(balloon.id)
	result.sort()
	return result
