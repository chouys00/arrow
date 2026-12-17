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
var shots: Array[Shot] = []
var fire_cooldown := 0.0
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
var gust_charges := 0
var wind_meter := 0.0
var level_time := 0.0
var goal_time := -1.0
var extra_rewards := 0

func start(seed_number: int) -> void:
	seed_value = seed_number
	rng.seed = seed_number
	level = 0
	results.clear()
	weights.assign(Rules.BALLOON_WEIGHTS)
	slot_runes.resize(Rules.ARROWS)
	slot_runes.fill(-1)
	pending_rune = -1
	gust_charges = 0
	wind_meter = 0.0
	extra_rewards = 0
	_begin_level()

func _begin_level() -> void:
	phase = Phase.SHOOTING
	archer_y = 365.0
	score = 0
	base_score = 0
	chain_score = 0
	rune_score = 0
	last_shot = -1
	shots.clear()
	fire_cooldown = 0.0
	quiver.resize(Rules.ARROWS)
	quiver.fill(0)
	selected = 0
	level_time = 0.0
	goal_time = -1.0
	gust_charges = mini(Rules.GUST_CAP, gust_charges + Rules.GUST_PER_LEVEL)
	field.begin(Rules.TOTALS[level], Rules.CAPS[level], weights, rng)
	changed.emit()

func move(axis: float, delta: float) -> void:
	archer_y = clampf(archer_y + axis * Rules.MOVE_SPEED * delta, 156.0, 571.0)

func origin() -> Vector2:
	return Vector2(Rules.ARCHER_X, archer_y)

func live_score() -> int:
	var total := score
	for shot in shots:
		total += shot.total()
	return total

func current_wind_gain() -> float:
	return Rules.wind_gain(goal_time if goal_time >= 0.0 else level_time)

func gust() -> bool:
	if phase != Phase.SHOOTING or gust_charges <= 0:
		return false
	gust_charges -= 1
	field.gust()
	changed.emit()
	return true

func select(slot: int) -> void:
	if phase == Phase.SHOOTING and slot >= 0 and slot < quiver.size() and quiver[slot] >= 0:
		selected = slot
		changed.emit()

func fire() -> bool:
	if phase != Phase.SHOOTING or fire_cooldown > 0.0 or quiver[selected] < 0 or score >= Rules.GOALS[level]:
		return false
	shots.append(Shot.new(slot_runes[selected], origin() + Vector2(Rules.ARROW_LENGTH, 0.0)))
	fire_cooldown = Rules.FIRE_INTERVAL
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
	level_time += delta
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	field.tick(delta)
	var finished := false
	var index := 0
	while index < shots.size():
		if _advance_shot(shots[index], delta):
			_settle_shot(shots.pop_at(index))
			finished = true
		else:
			index += 1
	if goal_time < 0.0 and live_score() >= Rules.GOALS[level]:
		goal_time = level_time
	if finished:
		_finish_volley()
		changed.emit()
	elif shots.is_empty() and field.active.is_empty() and field.remaining == 0:
		_finish_volley()
		changed.emit()

func _advance_shot(shot: Shot, delta: float) -> bool:
	var end := shot.position + Vector2.RIGHT * Rules.SPEED * delta
	var exit_x := Rules.FIELD.end.x + Rules.ARROW_LENGTH
	for contact in shot.intersections(end, field.active):
		if lerpf(shot.position.x, end.x, contact.time) > exit_x:
			break
		var balloon := field.take(contact.id)
		if balloon.is_empty():
			continue
		_resolve_pop(shot, balloon)
	shot.position = end
	return end.x >= exit_x

func _resolve_pop(shot: Shot, first: Dictionary) -> void:
	var pending: Array[Dictionary] = [first]
	while not pending.is_empty():
		var balloon: Dictionary = pending.pop_front()
		var points := shot.pop(balloon)
		popped.emit(balloon.pos, balloon.kind, points)
		if balloon.kind == 2:
			for id in field.nearby(balloon.pos, Rules.BALLOON_BLAST):
				pending.append(field.take(id))

func _settle_shot(shot: Shot) -> void:
	shot.settle()
	last_shot = shot.total()
	base_score += shot.base
	chain_score += shot.chain
	rune_score += shot.rune
	score += last_shot

func _finish_volley() -> void:
	if not shots.is_empty():
		return
	if score >= Rules.GOALS[level]:
		results.append(score)
		wind_meter += Rules.wind_gain(goal_time if goal_time >= 0.0 else level_time)
		while wind_meter >= Rules.WIND_FULL:
			wind_meter -= Rules.WIND_FULL
			extra_rewards += 1
		if Rules.BUILD_REWARDS_ENABLED and level + 1 < Rules.GOALS.size():
			phase = Phase.REWARD
		else:
			_advance()
	elif quiver.count(-1) == Rules.ARROWS or (field.active.is_empty() and field.remaining == 0):
		results.append(score)
		phase = Phase.LOST

func choose(option: int) -> void:
	if option < 0 or option >= 3:
		return
	if phase == Phase.REWARD:
		weights[option + 1] += Rules.BALLOON_WEIGHT_STEP
		if extra_rewards > 0:
			extra_rewards -= 1
			changed.emit()
			return
		if Rules.ARROW_RUNES_ENABLED and (level + 1) % 2 == 0:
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
