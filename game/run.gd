extends RefCounted

const Rules = preload("res://game/rules.gd")
const BalloonField = preload("res://game/balloons.gd")
const Shot = preload("res://game/shot.gd")

signal changed
signal popped(position: Vector2, kind: int, points: int)

enum Phase { READY, SHOOTING, REWARD, RUNE_REWARD, RUNE_SLOT, WON, LOST }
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
var quiver: Array[int] = []
var selected := 0
var slot_runes: Array[int] = []
var pending_rune := -1

func start(seed_number: int) -> void:
	seed_value = seed_number
	rng.seed = seed_number
	level = 0
	results.clear()
	weights.assign(Rules.BALLOON_WEIGHTS)
	slot_runes.resize(Rules.ARROWS)
	slot_runes.fill(-1)
	pending_rune = -1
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
	quiver.resize(Rules.ARROWS)
	quiver.fill(0)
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
	shot = Shot.new(slot_runes[selected], origin(), origin().direction_to(aim))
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
		_resolve_pop(balloon)
		if shot.equipped_rune != 2 or shot.hits >= Rules.PIERCE_HITS:
			_finish_shot()
			return
	shot.position = end
	if not Rules.FIELD.has_point(end):
		_finish_shot()

func _resolve_pop(first: Dictionary) -> void:
	var pending: Array[Dictionary] = [first]
	while not pending.is_empty():
		var balloon: Dictionary = pending.pop_front()
		var points := shot.pop(balloon)
		popped.emit(balloon.pos, balloon.kind, points)
		if balloon.kind == 2:
			for id in field.nearby(balloon.pos, Rules.BALLOON_BLAST):
				pending.append(field.take(id))

func _finish_shot() -> void:
	shot.settle()
	last_shot = shot.total()
	base_score += shot.base
	chain_score += shot.chain
	rune_score += shot.rune
	score += last_shot
	shot = null
	if score >= Rules.GOALS[level]:
		results.append(score)
		phase = Phase.REWARD
	elif quiver.count(-1) == Rules.ARROWS or (field.active.is_empty() and field.queue.is_empty()):
		results.append(score)
		phase = Phase.LOST
	else:
		field.refill()
	changed.emit()

func choose(option: int) -> void:
	if option < 0 or option >= 3:
		return
	if phase == Phase.REWARD:
		weights[option + 1] += 4
		if (level + 1) % 2 == 0:
			phase = Phase.RUNE_REWARD
			changed.emit()
		else:
			_advance()
	elif phase == Phase.RUNE_REWARD:
		pending_rune = option
		phase = Phase.RUNE_SLOT
		changed.emit()

func equip_rune(slot: int) -> void:
	if phase != Phase.RUNE_SLOT or slot < 0 or slot >= slot_runes.size():
		return
	slot_runes[slot] = pending_rune
	pending_rune = -1
	_advance()

func _advance() -> void:
	if level + 1 == Rules.GOALS.size():
		phase = Phase.WON
		changed.emit()
	else:
		level += 1
		_begin_level()
