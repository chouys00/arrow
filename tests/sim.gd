extends SceneTree
## 平衡模擬：逐卡強度係數（同 context 有/無卡配對種子）與完整 campaign 通關率。
## 用法：
##   --mode coeff --card jump_blast --context blast --seeds 200
##   --mode campaign --strategy blast --policy normal --seeds 100
## context: blast/mark/wind（該流派選 2 次氣球卡）/ neutral（三流派各 1 次）
## policy: normal（瞄準誤差12px）/ casual（26px）/ fast（等待短、連射）/ random（亂射）

const Rules = preload("res://game/rules.gd")
const Cards = preload("res://game/cards.gd")
const Run = preload("res://game/run.gd")

var max_wait := 8.0
var aim_error := 12.0
var random_aim := false
var overlap := false
var cap_base := -1

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var opts := {}
	for i in args.size() - 1:
		if args[i].begins_with("--"):
			opts[args[i].trim_prefix("--")] = args[i + 1]
	var seeds := int(opts.get("seeds", "100"))
	cap_base = int(opts.get("capbase", "-1"))
	match opts.get("mode", "campaign"):
		"coeff":
			_coeff(opts.get("card", ""), opts.get("context", "blast"), seeds,
				int(opts.get("level", "5")), opts)
		"firstpick":
			_firstpick(seeds, int(opts.get("level", "5")), opts.get("arch", "wind"))
		"campaign":
			_campaign(opts.get("strategy", "blast"), opts.get("policy", "normal"), seeds)
	quit(0)

func _context(name: String) -> Dictionary:
	match name:
		"blast": return {"picks": [2, 0, 0], "weights": [6.0, 0.0, 1.7, 0.0, 0.0]}
		"mark": return {"picks": [0, 2, 0], "weights": [6.0, 0.0, 0.0, 1.7, 0.0]}
		"wind": return {"picks": [0, 0, 2], "weights": [6.0, 0.0, 0.0, 0.0, 1.7]}
		_: return {"picks": [1, 1, 1], "weights": [6.0, 0.0, 1.0, 1.0, 1.0]}

func _coeff(card_id: String, context_name: String, seeds: int, level: int, opts: Dictionary = {}) -> void:
	var ctx := _context(context_name)
	if opts.has("weights"):
		var w: Array = []
		for part in String(opts.weights).split(","):
			w.append(part.to_float())
		ctx.weights = w
	if opts.has("picks"):
		var p: Array = []
		for part in String(opts.picks).split(","):
			p.append(part.to_int())
		ctx.picks = p
	var card := Cards.by_id(card_id)
	# 獵手節奏需要連射節奏才觸發；其餘用正常節奏
	overlap = card_id == "hunter_rhythm"
	max_wait = 1.2 if overlap else 3.5
	aim_error = 12.0
	var base_total := 0
	var card_total := 0
	for seed_number in range(1, seeds + 1):
		base_total += _play_level(seed_number, level, ctx.picks, [], ctx.weights)
		var weights: Array = ctx.weights.duplicate()
		if card_id == "gold_bag":
			weights[1] = 1.0
		card_total += _play_level(seed_number, level, ctx.picks, [card_id], weights)
	var ratio := float(card_total) / maxf(base_total, 1)
	print(JSON.stringify({"card": card_id, "name": card.get("name", "?"),
		"rarity": card.get("rarity", "?"), "target": card.get("target", 0),
		"context": context_name, "capbase": cap_base, "seeds": seeds, "level": level + 1,
		"base_avg": snappedf(float(base_total) / seeds / 10.0, 0.01),
		"card_avg": snappedf(float(card_total) / seeds / 10.0, 0.01),
		"ratio": snappedf(ratio, 0.001)}))

## 單關全箭輸出（達標後重置 phase 繼續量測，不截斷）
func _play_level(seed_number: int, level: int, picks: Array, cards: Array,
		weights: Array) -> int:
	var aiming := RandomNumberGenerator.new()
	aiming.seed = seed_number * 7919 + level * 104729
	var run := Run.new()
	run.kind_cap_base_override = cap_base
	run.start(seed_number)
	run.level = level
	run.debug_set_build(picks, cards, weights)
	run.level = Rules.GOALS.size() - 1 # 避免達標跳關干擾量測
	var total := 0
	var guard := 0
	while run.quiver.count(-1) < run.arrow_count() or not run.shots.is_empty():
		guard += 1
		if guard > 4000:
			break
		if run.phase != Run.Phase.SHOOTING:
			run.results.clear()
			run.score = 0
			run.phase = Run.Phase.SHOOTING
		var can_fire := run.quiver.count(-1) < run.arrow_count() \
			and run.fire_cooldown <= 0.0 and (overlap or run.shots.is_empty())
		if can_fire:
			var plan := plan_shot(run)
			if plan.is_empty():
				_tick(run, 0.5)
				continue
			_wait_and_fire(run, float(plan.aim) + aiming.randf_range(-aim_error, aim_error),
				float(plan.wait))
		else:
			_tick(run, 1.0 / 60.0)
	# score 可能被重置過，改用分類累計（含能力 bonus）
	return run.base_score + run.chain_score + run.rune_score + run.bonus_score

func _tick(run: Run, delta: float) -> void:
	run.tick(delta)

func _wait_and_fire(run: Run, aim: float, wait: float) -> void:
	var steps := int(round(wait * 60.0))
	for f in steps:
		var dy := clampf(aim - run.archer_y, -Rules.MOVE_SPEED / 60.0,
			Rules.MOVE_SPEED / 60.0)
		run.archer_y = clampf(run.archer_y + dy, 156.0, 571.0)
		run.tick(1.0 / 60.0)
		if run.phase != Run.Phase.SHOOTING:
			run.results.clear()
			run.score = 0
			run.phase = Run.Phase.SHOOTING
	run.archer_y = clampf(aim, 156.0, 571.0)
	if not run.fire():
		# 達標鎖射等情況：清分數再射（量測模式）
		run.score = 0
		run.fire_cooldown = 0.0
		run.fire()

func _firstpick(seeds: int, level: int, arch_name: String = "wind") -> void:
	var arch: int = {"blast": 0, "mark": 1, "wind": 2}.get(arch_name, 2)
	var pick_picks := [0, 0, 0]
	pick_picks[arch] = 1
	var pick_weights := [6.0, 0.0, 0.0, 0.0, 0.0]
	pick_weights[Cards.ARCH_KINDS[arch]] = 1.0
	aim_error = 12.0
	max_wait = 3.5
	overlap = false
	var base_total := 0
	var pick_total := 0
	for seed_number in range(1, seeds + 1):
		base_total += _play_level(seed_number, level, [0, 0, 0], [], [6.0, 0.0, 0.0, 0.0, 0.0])
		pick_total += _play_level(seed_number, level, pick_picks, [], pick_weights)
	print(JSON.stringify({"mode": "firstpick", "arch": arch_name, "capbase": cap_base, "seeds": seeds, "level": level + 1,
		"base_avg": snappedf(float(base_total) / seeds / 10.0, 0.01),
		"pick_avg": snappedf(float(pick_total) / seeds / 10.0, 0.01),
		"ratio": snappedf(float(pick_total) / maxf(base_total, 1), 0.001)}))

func _campaign(strategy: String, policy: String, seeds: int) -> void:
	match policy:
		"normal": aim_error = 12.0; max_wait = 3.5; overlap = false; random_aim = false
		"casual": aim_error = 26.0; max_wait = 3.0; overlap = false; random_aim = false
		"fast": aim_error = 16.0; max_wait = 1.6; overlap = true; random_aim = false
		"random": aim_error = 0.0; max_wait = 1.0; overlap = false; random_aim = true
	var reached := []
	reached.resize(Rules.GOALS.size())
	reached.fill(0)
	var cleared := []
	cleared.resize(Rules.GOALS.size())
	cleared.fill(0)
	var wins := 0
	var wind_extras := 0
	for seed_number in range(1, seeds + 1):
		var aiming := RandomNumberGenerator.new()
		aiming.seed = seed_number * 7919
		var run := Run.new()
		run.kind_cap_base_override = cap_base
		run.start(seed_number)
		var guard := 0
		while run.phase == Run.Phase.SHOOTING or run.phase == Run.Phase.REWARD:
			guard += 1
			if guard > 20000:
				break
			if run.phase == Run.Phase.REWARD:
				if run.offer_is_wind:
					wind_extras += 1
				_choose_by_strategy(run, strategy)
				continue
			if run.quiver.count(-1) == 0 and run.shots.is_empty():
				reached[run.level] += 1
			var can_fire := run.quiver.count(-1) < run.arrow_count() \
				and run.fire_cooldown <= 0.0 and (overlap or run.shots.is_empty())
			if can_fire:
				if random_aim:
					_wait_and_fire_campaign(run, aiming.randf_range(160.0, 568.0), 1.0)
				else:
					var plan := plan_shot(run)
					if plan.is_empty():
						run.tick(0.5)
						continue
					_wait_and_fire_campaign(run,
						float(plan.aim) + aiming.randf_range(-aim_error, aim_error),
						float(plan.wait))
			else:
				run.tick(1.0 / 60.0)
		for lvl in run.results.size():
			if run.results[lvl] >= Rules.GOALS[lvl]:
				cleared[lvl] += 1
		if run.phase == Run.Phase.WON:
			wins += 1
	print(JSON.stringify({"strategy": strategy, "policy": policy, "seeds": seeds,
		"wins": wins, "wind_extras_per_run": snappedf(float(wind_extras) / seeds, 0.01),
		"cleared_by_level": cleared}))

func _wait_and_fire_campaign(run: Run, aim: float, wait: float) -> void:
	var steps := int(round(wait * 60.0))
	for f in steps:
		var dy := clampf(aim - run.archer_y, -Rules.MOVE_SPEED / 60.0,
			Rules.MOVE_SPEED / 60.0)
		run.archer_y = clampf(run.archer_y + dy, 156.0, 571.0)
		run.tick(1.0 / 60.0)
		if run.phase != Run.Phase.SHOOTING:
			return
	run.archer_y = clampf(aim, 156.0, 571.0)
	run.fire()

func _choose_by_strategy(run: Run, strategy: String) -> void:
	var target: int = {"blast": 0, "mark": 1, "wind": 2}.get(strategy, -1)
	var best := 0
	var best_score := -1.0
	for i in run.offers.size():
		var card := Cards.by_id(run.offers[i])
		var value := 0.0
		if card.rarity == "neutral":
			value = 50.0
		elif card.rarity == "balloon":
			if target >= 0:
				value = 80.0 if card.arch == target else 30.0
				if card.arch == target and run.picks[target] >= 3:
					value = 45.0
			else:
				value = 70.0
		else:
			if target >= 0:
				value = 100.0 if card.arch == target else 60.0
			else:
				value = 90.0 + 10.0 * run.picks[card.arch]
			if card.rarity == "rare":
				value += 20.0
			if card.rarity == "cost":
				value -= 15.0
		if value > best_score:
			best_score = value
			best = i
	if best_score < 80.0 and run.rerolls_left > 0:
		run.reroll()
		_choose_by_strategy(run, strategy)
		return
	run.choose(best)

func predicted_y(balloon: Dictionary, t: float) -> float:
	var delay: float = balloon.get("entry_delay", 0.0)
	var move_t := maxf(t - delay, 0.0)
	var y: float = balloon.pos.y - float(balloon.speed) * move_t
	var radius: float = balloon.radius
	var cycle := 490.0 + 2.0 * radius
	var floor_y := 112.0 - radius
	while y < floor_y:
		y += cycle
	return y

func plan_shot(run: Run) -> Dictionary:
	var best := {}
	var best_value := -1.0
	var waits: Array[float] = []
	var w := 0.0
	while w <= max_wait + 0.001:
		waits.append(w)
		w += 0.8
	if waits[-1] < max_wait:
		waits.append(max_wait)
	for wait in waits:
		var preds: Array[Dictionary] = []
		for balloon in run.field.active:
			var dx: float = balloon.pos.x - run.origin().x - Rules.ARROW_LENGTH
			var flight := maxf(dx / Rules.SPEED, 0.0)
			preds.append({"y": predicted_y(balloon, wait + flight), "x": balloon.pos.x,
				"kind": balloon.kind, "radius": balloon.radius})
		var aims := {}
		for cand in preds:
			for offset in [-0.8, 0.0, 0.8]:
				var aim := clampf(float(cand.y) + offset * float(cand.radius), 160.0, 568.0)
				aims[snappedf(aim, 1.0)] = aim
		for aim_value in aims.values():
			var aim := float(aim_value)
			if absf(aim - run.archer_y) > Rules.MOVE_SPEED * wait + 0.001:
				continue
			var value := line_value(run, preds, aim)
			var adjusted := value - wait * 0.5
			if adjusted > best_value:
				best_value = adjusted
				best = {"aim": aim, "wait": wait, "value": value}
	if best.is_empty() or float(best.value) <= 0.0:
		return {}
	return best

func line_value(run: Run, preds: Array[Dictionary], aim: float) -> float:
	# 軌跡感知估值：巨箭變大後判定寬度增加，後續命中以加寬判定估算
	var sorted := preds.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x < b.x)
	var counted: Array[Dictionary] = []
	var value := 0.0
	var marked := false
	var blast_radius := 95.0 if run.has("jump_blast") else Rules.BALLOON_BLAST
	var grows := 0
	var margin := 6.0 if run.has("steady_hand") else 0.0
	var y_cur := aim
	var explosion_queue: Array[Dictionary] = []
	for p in sorted:
		if absf(float(p.y) - y_cur) > float(p.radius) + 4.0 + margin:
			continue
		if counted.has(p):
			continue
		counted.append(p)
		value += _pred_points(run, p, marked)
		if marked:
			value += Rules.MARK_BONUS
		if int(p.kind) == 3:
			marked = true
		if int(p.kind) == 4:
			var cap := 999 if run.has("sky_giant") else Rules.GROW_CAP + (1 if run.has("chain_grow") else 0)
			if grows < cap:
				grows += 1
				var m := Rules.GROW_MARGIN * (1.25 if run.has("giant_blade") else 1.0)
				if run.has("heavy_giant"):
					m += 8.0
				margin += m
				if run.has("grow_shock"):
					value += 7.0
				if run.has("chain_grow") and grows >= 2:
					value += 3.0
		elif grows > 0 and run.has("giant_reward"):
			value += 1.0
		if int(p.kind) == 2:
			explosion_queue.append(p)
	while not explosion_queue.is_empty():
		var h: Dictionary = explosion_queue.pop_front()
		for p in preds:
			if counted.has(p):
				continue
			if Vector2(float(p.x), float(p.y)).distance_to(
					Vector2(float(h.x), float(h.y))) <= blast_radius:
				counted.append(p)
				value += _pred_points(run, p, marked)
				if marked:
					value += Rules.MARK_BONUS
				if int(p.kind) == 3:
					marked = true
				if int(p.kind) == 2:
					explosion_queue.append(p)
	return value

func _pred_points(run: Run, p: Dictionary, _marked: bool) -> float:
	var points := float(Rules.BALLOON_POINTS[int(p.kind)])
	if int(p.kind) == 2 and run.has("unstable"):
		points = 0.0
	if int(p.kind) == 3 and run.has("focused_hunter"):
		points *= 2.0
	return points
