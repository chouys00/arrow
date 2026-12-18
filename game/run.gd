extends RefCounted

const Rules = preload("res://game/rules.gd")
const Cards = preload("res://game/cards.gd")
const BalloonField = preload("res://game/balloons.gd")
const Shot = preload("res://game/shot.gd")

signal changed
signal popped(position: Vector2, kind: int, points: int)
signal fx(position: Vector2, kind: String) # fold / bounce 等視覺音效事件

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
var bonus_score := 0
var last_shot := -1
var results: Array[int] = []
var weights: Array[float] = [] # 氣球生成權重（5 種）
var quiver: Array[int] = []
var selected := 0
var slot_runes: Array[int] = []
var pending_rune := -1
var gust_charges := 0
var wind_meter := 0.0
var level_time := 0.0
var goal_time := -1.0
var extra_rewards := 0
# --- 卡池狀態 ---
var picks: Array[int] = [0, 0, 0] # 三流派氣球卡選取數
var owned: Dictionary = {} # 能力/中立卡 id -> true
var owned_order: Array[String] = [] # 取得順序（UI 圖示列）
var offers: Array[String] = [] # 目前三選一卡 id
var offer_is_wind := false # 目前是否為風勢額外三選一（保證稀有）
var rerolls_left := 0
var fire_zones: Array[Dictionary] = []
var residual_pending := false
var last_fire_time := -100.0
var nuclear_count := 0
var carry_pending := 0
var wind_time_bonus := 0.0 # 順風：風勢結算時間 -1 秒（每關一次）

func has(id: String) -> bool:
	return owned.has(id)

func arrow_count() -> int:
	return Rules.ARROWS + (1 if has("quiver_up") else 0)

func gust_cap() -> int:
	return Rules.GUST_CAP + (1 if has("gust_up") else 0)

func start(seed_number: int) -> void:
	seed_value = seed_number
	rng.seed = seed_number
	level = 0
	results.clear()
	weights.assign(Rules.BALLOON_WEIGHTS)
	picks = [0, 0, 0]
	owned.clear()
	owned_order.clear()
	offers.clear()
	offer_is_wind = false
	rerolls_left = 0
	slot_runes.resize(Rules.ARROWS + 1)
	slot_runes.fill(-1)
	pending_rune = -1
	gust_charges = 0
	wind_meter = 0.0
	extra_rewards = 0
	carry_pending = 0
	_begin_level()

func _begin_level() -> void:
	phase = Phase.SHOOTING
	archer_y = 365.0
	score = carry_pending
	base_score = carry_pending
	carry_pending = 0
	chain_score = 0
	rune_score = 0
	bonus_score = 0
	last_shot = -1
	shots.clear()
	fire_zones.clear()
	fire_cooldown = 0.0
	quiver.resize(arrow_count())
	quiver.fill(0)
	selected = 0
	level_time = 0.0
	goal_time = -1.0
	residual_pending = false
	last_fire_time = -100.0
	nuclear_count = 0
	wind_time_bonus = 0.0
	gust_charges = mini(gust_cap(), gust_charges + Rules.GUST_PER_LEVEL)
	field.begin(Rules.TOTALS[level] + (4 if has("quiver_up") else 0), Rules.CAPS[level], spawn_weights(), rng,
		0.9 if has("slow_field") else 1.0)
	changed.emit()

## 實際生成權重：代價卡讓對應球種出現率 ×2
func spawn_weights() -> Array[float]:
	var result := weights.duplicate()
	if has("unstable"):
		result[2] *= 2.0
	if has("gale"):
		result[4] *= 2.0
	return result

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
	var t := goal_time if goal_time >= 0.0 else level_time
	var gain := Rules.wind_gain(maxf(t - wind_time_bonus, 0.0))
	return gain * 1.2 if has("wind_charm") else gain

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
	var shot := Shot.new(slot_runes[selected], origin() + Vector2(Rules.ARROW_LENGTH, 0.0))
	if has("steady_hand"):
		shot.margin += 6.0
	shot.hunter = has("hunter_rhythm") and level_time - last_fire_time <= 2.0
	if residual_pending:
		shot.residual_left = 2
		residual_pending = false
	last_fire_time = level_time
	shots.append(shot)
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
	_tick_fire_zones(delta)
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

func _tick_fire_zones(delta: float) -> void:
	for index in range(fire_zones.size() - 1, -1, -1):
		var zone := fire_zones[index]
		zone.ttl -= delta
		var burning: Array[int] = []
		for balloon in field.active:
			if Rules.balloon_visible(balloon) \
					and Vector2(zone.pos).distance_to(balloon.pos) <= 120.0:
				burning.append(balloon.id)
		for id in burning:
			var balloon := field.take(id)
			if balloon.is_empty():
				continue
			var shot: Shot = zone.shot
			if shots.has(shot):
				_resolve_pop(shot, balloon, 0, "fire")
			else:
				# 箭已結算：燒破分直接入帳
				score += 7
				base_score += 7
				popped.emit(balloon.pos, balloon.kind, 7)
		if zone.ttl <= 0.0:
			fire_zones.remove_at(index)

func _advance_shot(shot: Shot, delta: float) -> bool:
	# 彈跳：碰上下邊界反彈一次
	if has("bounce") and not shot.bounced and not shot.shadow:
		if (shot.position.y <= Rules.FIELD.position.y + 6.0 and shot.velocity.y < 0.0) \
				or (shot.position.y >= Rules.FIELD.end.y - 6.0 and shot.velocity.y > 0.0):
			shot.velocity.y = -shot.velocity.y * 0.2
			shot.bounced = true
			fx.emit(shot.position, "bounce")
	var end := shot.position + shot.velocity * delta
	var exit_x := Rules.FIELD.end.x + Rules.ARROW_LENGTH
	for contact in shot.intersections(end, field.active):
		if lerpf(shot.position.x, end.x, contact.time) > exit_x:
			break
		var balloon := field.take(contact.id)
		if balloon.is_empty():
			continue
		_resolve_pop(shot, balloon, 0, "shadow" if shot.shadow else "arrow")
	shot.position = end
	return end.x >= exit_x or end.y < Rules.FIELD.position.y - 90.0 \
		or end.y > Rules.FIELD.end.y + 90.0

## 破球結算。source: arrow 直接命中 / explosion 爆炸 / jump 跳爆引爆 /
## markchain 標記連鎖 / fire 火區 / shadow 影箭（後兩者固定 0.5 分、不觸發特殊效果）
func _resolve_pop(shot: Shot, first: Dictionary, depth: int, source: String) -> void:
	var pending: Array[Dictionary] = [{"balloon": first, "depth": depth, "source": source}]
	while not pending.is_empty():
		var item: Dictionary = pending.pop_front()
		var balloon: Dictionary = item.balloon
		var item_depth: int = item.depth
		var item_source: String = item.source
		shot.max_chain_depth = maxi(shot.max_chain_depth, item_depth)
		var points := _score_pop(shot, balloon, item_source)
		popped.emit(balloon.pos, balloon.kind, points)
		if item_source in ["fire", "shadow"]:
			continue
		if balloon.kind == 2:
			_explode(shot, balloon, item_depth, pending)
		if balloon.kind == 3 and item_source == "arrow" and has("mark_chain") \
				and not shot.mark_chained:
			for other in field.active:
				if other.kind == 3 and Rules.balloon_visible(other):
					var chained := field.take(other.id)
					if not chained.is_empty():
						shot.mark_chained = true
						pending.append({"balloon": chained, "depth": item_depth,
							"source": "markchain"})
					break
		if balloon.kind == 4 and item_source == "arrow":
			_fold(shot)

func _explode(shot: Shot, balloon: Dictionary, depth: int,
		pending: Array[Dictionary]) -> void:
	var radius := 95.0 if has("jump_blast") else Rules.BALLOON_BLAST
	if has("nuclear"):
		if nuclear_count < 1:
			radius *= 2.2
			nuclear_count += 1
		else:
			radius *= 1.15
	for id in field.nearby(balloon.pos, radius):
		var victim := field.take(id)
		if not victim.is_empty():
			pending.append({"balloon": victim, "depth": depth + 1, "source": "explosion"})
	if has("jump_blast") and shot.jump_triggers < 3:
		shot.jump_triggers += 1
		var visible := field.active.filter(Rules.balloon_visible)
		for i in range(visible.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: Dictionary = visible[i]
			visible[i] = visible[j]
			visible[j] = tmp
		for target in visible.slice(0, 2):
			var victim := field.take(target.id)
			if not victim.is_empty():
				pending.append({"balloon": victim, "depth": depth + 1, "source": "jump"})
	if has("magnet_blast"):
		var outside := field.active.filter(func(b: Dictionary) -> bool:
			return Rules.balloon_visible(b) \
				and Vector2(balloon.pos).distance_to(b.pos) > radius)
		outside.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return Vector2(balloon.pos).distance_to(a.pos) \
				< Vector2(balloon.pos).distance_to(b.pos))
		for target in outside.slice(0, 2):
			var pulled: Vector2 = balloon.pos + (target.pos - balloon.pos) * 0.55
			if target.has("lane_x"):
				target.lane_x = float(target.lane_x) + (pulled.x - target.pos.x)
			target.pos = pulled
			target.previous_pos = pulled
			target.entry_delay = 0.0
	if has("fire_zone"):
		fire_zones.append({"pos": balloon.pos, "ttl": 3.0, "shot": shot})

func _fold(shot: Shot) -> void:
	var cap := 999 if has("infinite_wind") else Rules.FOLD_CAP
	if shot.folds >= cap:
		return
	shot.folds += 1
	var direction := -1.0 # 向上偏折
	if has("gale") and rng.randf() < 0.5:
		direction = 1.0
	shot.velocity.y += direction * Rules.FOLD_VY
	if has("fold_reward"):
		shot.fold_reward_pending = true
	if has("infinite_wind"):
		shot.bonus += 9
	if has("tailwind"):
		shot.bonus += 4
	if has("tailwind") and not shot.speed_boosted:
		shot.velocity *= 1.2
		shot.speed_boosted = true
		wind_time_bonus = 1.0
	if has("shadow_arrow"):
		var shadow := Shot.new(-1, shot.position \
			+ shot.velocity.normalized().orthogonal() * 44.0)
		shadow.velocity = shot.velocity
		shadow.shadow = true
		shots.append(shadow)
	fx.emit(shot.position, "fold")

func _score_pop(shot: Shot, balloon: Dictionary, source: String) -> int:
	if source in ["fire", "shadow"]:
		var flat := 8 if source == "shadow" else 7
		shot.base += flat
		return flat
	var kind: int = balloon.kind
	var points: int = Rules.BALLOON_POINTS[kind]
	if kind == 2 and has("unstable"):
		points = 8
	if source == "markchain":
		points = 8
	if kind == 4 and has("gale"):
		points += 8
	if kind == 3 and has("focused_hunter"):
		points *= 2
	elif kind == 0 and has("focused_hunter"):
		points = maxi(5, points - 2)
	var total := points
	# 標記加成：已標記或餘標保留中
	if shot.marked or shot.residual_left > 0:
		var mark_bonus: int
		if has("mult_mark") and shot.marked:
			mark_bonus = roundi(points * (pow(1.32, shot.mark_count + 1) - 1.0) + 0.001)
		else:
			mark_bonus = Rules.MARK_BONUS * (2 if shot.hunter else 1)
		shot.chain += mark_bonus
		total += mark_bonus
		if not shot.marked:
			shot.residual_left -= 1
	if shot.marked:
		shot.mark_count += 1
	if kind == 3:
		shot.marked = true
	if shot.fold_reward_pending and source == "arrow":
		shot.bonus += 10
		total += 10
		shot.fold_reward_pending = false
	var gold_points := Rules.GOLD_BONUS if kind == 1 and shot.equipped_rune == 0 else 0
	shot.rune += gold_points
	total += gold_points
	shot.base += points
	shot.hits += 1
	return total

func _settle_shot(shot: Shot) -> void:
	shot.settle()
	if not shot.shadow:
		if has("density_reward") and shot.hits >= 6:
			shot.bonus += shot.hits * 2
		if has("chain_reward") and shot.max_chain_depth >= 2:
			shot.bonus += (shot.max_chain_depth - 1) * 10
		if has("residual_mark") and shot.marked:
			residual_pending = true
		last_shot = shot.total()
	base_score += shot.base
	chain_score += shot.chain
	rune_score += shot.rune
	bonus_score += shot.bonus
	score += shot.total()

func _finish_volley() -> void:
	if not shots.is_empty():
		return
	if score >= Rules.GOALS[level]:
		results.append(score)
		if has("carryover"):
			carry_pending = int((score - Rules.GOALS[level]) * 0.3)
		wind_meter += current_wind_gain()
		while wind_meter >= Rules.WIND_FULL:
			wind_meter -= Rules.WIND_FULL
			extra_rewards += 1
		if Rules.BUILD_REWARDS_ENABLED and level + 1 < Rules.GOALS.size():
			phase = Phase.REWARD
			offer_is_wind = false
			_draw_offers()
		else:
			_advance()
	elif quiver.count(-1) == arrow_count() \
			or (field.active.is_empty() and field.remaining == 0):
		results.append(score)
		phase = Phase.LOST

func _draw_offers() -> void:
	offers = Cards.draw_offers(rng, picks, owned, level, offer_is_wind)
	rerolls_left = 1 if has("reroll") else 0

func reroll() -> bool:
	if phase != Phase.REWARD or rerolls_left <= 0:
		return false
	rerolls_left -= 1
	offers = Cards.draw_offers(rng, picks, owned, level, offer_is_wind)
	changed.emit()
	return true

func choose(option: int) -> void:
	if phase != Phase.REWARD or option < 0 or option >= offers.size():
		return
	apply_card(offers[option])
	if extra_rewards > 0:
		extra_rewards -= 1
		offer_is_wind = true
		_draw_offers()
		changed.emit()
		return
	offer_is_wind = false
	if Rules.ARROW_RUNES_ENABLED and (level + 1) % 2 == 0:
		phase = Phase.RUNE_REWARD
		changed.emit()
	else:
		_advance()

func apply_card(id: String) -> void:
	var card := Cards.by_id(id)
	if card.is_empty():
		return
	match card.rarity:
		"balloon":
			var arch: int = card.arch
			if picks[arch] < Cards.MAX_BALLOON_PICKS:
				weights[Cards.ARCH_KINDS[arch]] += \
					Cards.BALLOON_WEIGHT_STEPS[picks[arch]]
				picks[arch] += 1
		_:
			if not owned.has(id):
				owned[id] = true
				owned_order.append(id)
				if id == "gold_bag":
					weights[1] += 1.0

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

## 測試/模擬用：直接設定 build 後重開目前關卡
func debug_set_build(new_picks: Array, card_ids: Array, new_weights: Array) -> void:
	picks.assign(new_picks)
	owned.clear()
	owned_order.clear()
	for id in card_ids:
		owned[id] = true
		owned_order.append(id)
	weights.assign(new_weights)
	gust_charges = 0
	_begin_level()
