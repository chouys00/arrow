extends RefCounted

const Rules = preload("res://game/rules.gd")
const BalloonField = preload("res://game/balloons.gd")
const Shot = preload("res://game/shot.gd")

signal changed
signal popped(position: Vector2, kind: int, points: int)

enum Phase { READY, SHOOTING, REWARD, WON, LOST }
var phase := Phase.READY
var field := BalloonField.new()
var rng := RandomNumberGenerator.new()
var seed_value := 0
var level := 0
var archer_y := 365.0
var shot: Shot
var score := 0
var base_score := 0
var chain_score := 0
var rune_score := 0
var last_shot := -1
var results: Array[int] = []
var weights: Array[int] = []
var equipped: Array[int] = []
var quiver: Array[int] = []
var selected := 0
var runes: Array[int] = []
var offers: Array[int] = []

func start(seed_number: int) -> void:
	seed_value = seed_number
	rng.seed = seed_number
	level = 0
	results.clear()
	weights.assign(Rules.BALLOON_WEIGHTS)
	equipped.clear()
	equipped.resize(Rules.ARROWS)
	runes.clear()
	_begin_level()

func _begin_level() -> void:
	phase = Phase.SHOOTING
	archer_y = 365.0
	score = 0
	base_score = 0
	chain_score = 0
	rune_score = 0
	last_shot = -1
	shot = null
	offers.clear()
	quiver = equipped.duplicate()
	selected = 0
	field.begin(Rules.TOTALS[level], Rules.CAPS[level], weights, rng)
	changed.emit()

func move(axis: float, delta: float) -> void:
	archer_y = clampf(archer_y + axis * Rules.MOVE_SPEED * delta, 156.0, 571.0)

func origin() -> Vector2:
	return Vector2(Rules.ARCHER_X, archer_y)

func select(slot: int) -> void:
	if phase == Phase.SHOOTING and slot >= 0 and slot < quiver.size() and quiver[slot] >= 0:
		selected = slot
		changed.emit()

func fire(aim: Vector2) -> bool:
	if phase != Phase.SHOOTING or shot != null or quiver[selected] < 0 or aim.x <= origin().x:
		return false
	shot = Shot.new(quiver[selected], origin(), origin().direction_to(aim))
	quiver[selected] = -1
	for slot in quiver.size():
		var next := (selected + slot + 1) % quiver.size()
		if quiver[next] >= 0:
			selected = next
			break
	changed.emit()
	return true

func tick(delta: float) -> void:
	if phase != Phase.SHOOTING:
		return
	field.tick(delta)
	if shot == null:
		return
	var end := shot.position + shot.direction * Rules.SPEED * delta
	for contact in shot.intersections(end, field.active):
		var balloon := field.take(contact.id)
		if balloon.is_empty():
			continue
		var blast := Rules.ARROW_BLAST if shot.kind == 2 else 0.0
		_resolve_pop(balloon, blast)
		if shot.kind != 1 or shot.hits >= Rules.PIERCE_HITS:
			_finish_shot()
			return
	shot.position = end
	if not Rules.FIELD.has_point(end):
		_finish_shot()

func _resolve_pop(first: Dictionary, arrow_blast: float) -> void:
	var pending: Array[Dictionary] = [first]
	var blast := arrow_blast
	while not pending.is_empty():
		var balloon: Dictionary = pending.pop_front()
		var points := shot.pop(balloon, runes)
		popped.emit(balloon.pos, balloon.kind, points)
		if balloon.kind == 2:
			blast = maxf(blast, Rules.BALLOON_BLAST)
		if blast > 0.0:
			for id in field.nearby(balloon.pos, blast):
				pending.append(field.take(id))
		blast = 0.0

func _finish_shot() -> void:
	shot.settle(runes)
	last_shot = shot.total()
	base_score += shot.base
	chain_score += shot.chain
	rune_score += shot.rune
	score += last_shot
	shot = null
	if score >= Rules.GOALS[level]:
		results.append(score)
		if level == Rules.GOALS.size() - 1:
			phase = Phase.WON
		else:
			phase = Phase.REWARD
			var rune_offer := rng.randi_range(0, 1) if runes.is_empty() else 1 - runes[0]
			offers.assign([rng.randi_range(1, 3), rng.randi_range(1, 2), rune_offer])
	elif quiver.count(-1) == Rules.ARROWS or (field.active.is_empty() and field.queue.is_empty()):
		results.append(score)
		phase = Phase.LOST
	else:
		field.refill()
	changed.emit()

func choose(category: int) -> void:
	if phase != Phase.REWARD or category < 0 or category >= offers.size():
		return
	var reward := offers[category]
	match category:
		0: weights[reward] += 4
		1: equipped[equipped.find(0)] = reward
		2: runes.append(reward)
	level += 1
	_begin_level()
