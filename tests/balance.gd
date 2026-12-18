extends SceneTree
# Balance model: independent levels, prescribed balloon weights, all 5 arrows fired.
# After a shot reaches the goal the score/phase are reset so the remaining arrows
# still measure full-level output instead of truncating at the goal.
# Args: --weights 6,4,0,0 --wait 8 --aim-error 16 --seeds 100 --seed-start 1 --levels 0,1,2,3,4,5

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")

var max_wait := 8.0
var aim_error := 0.0
var fixed_aim := -1.0
var random_aim := false

func _initialize() -> void:
	var weights: Array = [6.0, 0.0, 0.0, 0.0, 0.0]
	var seeds := 100
	var seed_start := 1
	var levels: Array[int] = [0, 1, 2, 3, 4, 5]
	var args := OS.get_cmdline_user_args()
	for i in args.size() - 1:
		match args[i]:
			"--weights":
				weights.clear()
				for part in args[i + 1].split(","):
					weights.append(part.to_float())
			"--wait": max_wait = args[i + 1].to_float()
			"--aim-error": aim_error = args[i + 1].to_float()
			"--fixed-aim": fixed_aim = args[i + 1].to_float()
			"--random-aim": random_aim = args[i + 1].to_int() != 0
			"--seeds": seeds = args[i + 1].to_int()
			"--seed-start": seed_start = args[i + 1].to_int()
			"--levels":
				levels.clear()
				for part in args[i + 1].split(","):
					levels.append(part.to_int())
	for level in levels:
		var totals: Array[int] = []
		var per_arrow: Array[int] = []
		var popped := [0, 0, 0, 0, 0]
		var spawned := [0, 0, 0, 0, 0]
		var waits := 0.0
		var clear_times: Array[float] = []
		var shots := 0
		for seed_number in range(seed_start, seed_start + seeds):
			var aiming := RandomNumberGenerator.new()
			aiming.seed = seed_number * 7919 + level * 104729
			var run := Run.new()
			run.popped.connect(func(_pos: Vector2, kind: int, _points: int) -> void:
				popped[kind] += 1)
			run.start(seed_number)
			run.level = level
			run.weights.assign(weights)
			run._begin_level()
			# Stay on the final level index so reaching the goal cannot advance
			# into the next level's field mid-measurement.
			run.level = Rules.GOALS.size() - 1
			var guard := 0
			var shots_in_run := 0
			var cumulative := 0
			var cleared := false
			while run.phase == Run.Phase.SHOOTING:
				guard += 1
				if guard > 40:
					push_error("guard tripped")
					quit(1)
					return
				var plan := {"aim": aiming.randf_range(160.0, 568.0), "wait": 1.0, "value": 1.0} if random_aim else ({"aim": fixed_aim, "wait": 1.0, "value": 1.0} if fixed_aim >= 0.0 else plan_shot(run))
				if plan.is_empty():
					for f in 60:
						run.tick(1.0 / 60.0)
					continue
				var before: int = run.score
				var aim := float(plan.aim) + aiming.randf_range(-aim_error, aim_error)
				waits += float(plan.wait)
				shots += 1
				shots_in_run += 1
				if not shoot_at(run, aim, float(plan.wait)):
					quit(1)
					return
				per_arrow.append(run.last_shot)
				cumulative += run.last_shot
				if not cleared and cumulative >= Rules.GOALS[level]:
					cleared = true
					clear_times.append(snappedf(run.level_time, 0.01))
				if run.phase != Run.Phase.SHOOTING and run.quiver.count(-1) < Rules.ARROWS \
						and not (run.field.active.is_empty() and run.field.remaining == 0):
					run.results.clear()
					run.score = 0
					run.phase = Run.Phase.SHOOTING
			var total := 0
			for value in per_arrow.slice(per_arrow.size() - shots_in_run):
				total += value
			totals.append(total)
			for kind in 5:
				spawned[kind] += run.field.spawned_by_kind[kind]
		print(JSON.stringify({
			"level": level + 1, "weights": weights, "wait": max_wait,
			"aim_error": aim_error, "seeds": seeds, "totals": totals,
			"per_arrow": per_arrow, "popped": popped, "spawned": spawned,
			"avg_wait": snappedf(waits / maxf(shots, 1), 0.01), "clear_times": clear_times,
			"blast_radius": Rules.BALLOON_BLAST, "mark_bonus": Rules.MARK_BONUS,
			"points": Rules.BALLOON_POINTS,
		}))
	quit(0)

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
		w += 0.4
	if waits.is_empty() or waits[-1] < max_wait:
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
			for offset in [-0.85, 0.0, 0.85]:
				var aim := clampf(float(cand.y) + offset * float(cand.radius), 160.0, 568.0)
				aims[snappedf(aim, 1.0)] = aim
		for aim_value in aims.values():
			var aim := float(aim_value)
			if absf(aim - run.archer_y) > Rules.MOVE_SPEED * wait + 0.001:
				continue
			var value := line_value(preds, aim)
			var adjusted := value - wait * 0.05
			if adjusted > best_value:
				best_value = adjusted
				best = {"aim": aim, "wait": wait, "value": value}
	if best.is_empty() or float(best.value) <= 0.0:
		return {}
	return best

func line_value(preds: Array[Dictionary], aim: float) -> float:
	var queue: Array[Dictionary] = []
	for p in preds:
		if absf(float(p.y) - aim) <= float(p.radius):
			queue.append(p)
	if queue.is_empty():
		return 0.0
	queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x < b.x)
	var counted: Array[Dictionary] = []
	var value := 0.0
	var marked := false
	while not queue.is_empty():
		var h: Dictionary = queue.pop_front()
		if counted.has(h):
			continue
		counted.append(h)
		value += Rules.BALLOON_POINTS[int(h.kind)]
		if marked:
			value += Rules.MARK_BONUS
		if int(h.kind) == 3:
			marked = true
		if int(h.kind) == 2:
			for p in preds:
				if counted.has(p) or queue.has(p):
					continue
				if Vector2(float(p.x), float(p.y)).distance_to(
						Vector2(float(h.x), float(h.y))) <= Rules.BALLOON_BLAST:
					queue.append(p)
	return value

func shoot_at(run: Run, y: float, wait: float) -> bool:
	var steps := int(round(wait * 60.0))
	for f in steps:
		var dy := clampf(y - run.archer_y, -Rules.MOVE_SPEED / 60.0, Rules.MOVE_SPEED / 60.0)
		run.archer_y = clampf(run.archer_y + dy, 156.0, 571.0)
		run.tick(1.0 / 60.0)
		if run.phase != Run.Phase.SHOOTING:
			return true
	if not run.fire():
		push_error("Illegal simulated shot")
		return false
	for frame in 600:
		run.tick(1.0 / 60.0)
		if run.shots.is_empty():
			return true
	push_error("Simulated shot did not settle")
	return false
