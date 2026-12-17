extends SceneTree

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")
const Shot = preload("res://game/shot.gd")

var failures := 0

func _initialize() -> void:
	_test_flow()
	_test_collision_and_chain()
	_test_arrow_body()
	_test_density()
	_test_volley()
	_test_rewards()
	_test_spawn_weights()
	_test_campaign()
	_test_twelve_levels()
	print("Verification failures: ", failures)
	quit(1 if failures else 0)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _test_flow() -> void:
	var run := Run.new()
	run.start(42)
	_check(run.field.remaining == Rules.TOTALS[0] - 12 and run.field.active.size() == 12, "Opening counts")
	_check(run.field.active.filter(Rules.balloon_visible).size() == 1, "First balloon peeks in from below")
	for opening_balloon in run.field.active:
		_check(opening_balloon.pos.y > Rules.FIELD.end.y, "Opening starts at lower edge")
	_check(run.quiver.count(0) == 5, "Five normal arrows")
	var balloon := run.field.active[0]
	balloon.entry_delay = 0.0
	balloon.pos.y = Rules.FIELD.position.y - float(balloon.radius) - 20.0
	run.field.tick(0.01)
	_check(not run.field.active.has(balloon) and run.field.active.size() == 11,
		"Escaped balloon disappears and consumes the supply clock")
	var slot: int = balloon.slot
	run.field.tick(0.59)
	_check(run.field.active.size() == 11 and run.field.remaining == Rules.TOTALS[0] - 12, "Refill waits")
	run.field.tick(0.02)
	var replacement := run.field.active.back() as Dictionary
	_check(run.field.active.size() == 12 and run.field.remaining == Rules.TOTALS[0] - 13
		and replacement.slot == slot and replacement.pos.y - replacement.radius >= Rules.FIELD.end.y,
		"Refill preserves cap and starts below the field")
	run.field.active.clear()
	run.field.remaining = 0
	run.field.active.append(_balloon(999, 0, Vector2(320, 225)))
	for index in 5:
		_shoot(run, 571.0)
	_check(run.phase == Run.Phase.LOST, "Five misses lose")
	run.start(42)
	_check(run.phase == Run.Phase.SHOOTING and run.score == 0 and run.results.is_empty(), "Restart clears run")
	run.quiver.assign([-1, -1, -1, -1, 0])
	run.select(4)
	run.score = Rules.GOALS[0] - 10
	run.field.active.assign([_balloon(10, 0, Vector2(300, 365))])
	_shoot(run)
	_check(run.phase == Run.Phase.REWARD and run.level == 0
		and run.results == [Rules.GOALS[0]],
		"Last arrow reaching threshold opens the reward choice")
	run.start(42)
	run.field.remaining = 0
	run.field.active.assign([_balloon(10, 0, Vector2(300, 365))])
	_shoot(run)
	_check(run.phase == Run.Phase.LOST and run.quiver.count(-1) == 1, "Exhausted targets lose below goal")

func _test_collision_and_chain() -> void:
	var run := Run.new()
	run.start(12)
	run.slot_runes[0] = 1
	run.field.active.assign([
		_balloon(3, 1, Vector2(430, 365)),
		_balloon(2, 2, Vector2(384, 365)),
		_balloon(0, 2, Vector2(325, 365)),
		_balloon(1, 3, Vector2(366, 365))
	])
	_shoot(run)
	_check(run.base_score == 55 and run.chain_score == 6 and run.rune_score == 10, "Swept hit and overlapping effects score once")
	_check(run.last_shot == 71 and run.phase == Run.Phase.SHOOTING, "Finish entire chain before transition")

func _test_arrow_body() -> void:
	var shot := Shot.new(-1, Vector2(500, 365))
	var body := _balloon(10, 0, Vector2(466, 330))
	body.previous_pos = Vector2(466, 400)
	var feather := _balloon(11, 0, Vector2(431, 336))
	var clear := _balloon(12, 0, Vector2(466, 335))
	var contacts := shot.intersections(Vector2(503, 365), [body, feather, clear])
	_check(contacts.map(func(contact: Dictionary) -> int: return contact.id) == [11, 10],
		"Moving target crosses the shaft, fletching grazes, and a clear gap misses")
	var run := Run.new()
	run.start(12)
	var far_ball := _balloon(10, 0, Vector2(Rules.FIELD.end.x - 31, 400))
	far_ball.speed = 50.0
	run.field.active.assign([far_ball])
	run.shots.append(Shot.new(-1, Vector2(Rules.FIELD.end.x - 1, 365)))
	run.tick(0.5)
	_check(run.last_shot == 10, "Shaft can hit while the tip is already outside the range")

func _test_density() -> void:
	var best_hits: Array[int] = []
	for level in Rules.GOALS.size():
		var best := 0
		for time_step in range(4, 37):
			var run := Run.new()
			run.start(42)
			run.level = level
			run._begin_level()
			for frame in time_step * 15:
				run.tick(1.0 / 60.0)
			_shoot(run, 485.0)
			best = maxi(best, run.last_shot / 10)
		best_hits.append(best)
	_check(best_hits == [3, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4], "Opening layout supports three to four direct hits")
	print("Opening maximum direct hits by level: ", best_hits)

func _test_volley() -> void:
	var run := Run.new()
	run.start(12)
	run.field.active.assign([
		_balloon(100, 0, Vector2(320, 365)),
		_balloon(101, 0, Vector2(440, 365)),
		_balloon(102, 0, Vector2(650, 365)),
		_balloon(103, 0, Vector2(800, 415)),
	])
	run.slot_runes[1] = 2
	_check(run.fire(), "First arrow fires")
	_check(not run.fire(), "Cooldown prevents instant repeat")
	run.tick(Rules.FIRE_INTERVAL)
	run.archer_y = 450.0
	_check(run.fire() and run.shots.size() == 2, "Second arrow can fly during first shot")
	_check(run.shots[0].position.y == 365.0 and run.shots[1].position.y == 450.0,
		"Each arrow keeps its own launch height")
	for frame in 330:
		run.tick(1.0 / 60.0)
	_check(run.phase == Run.Phase.SHOOTING and run.score == 30 and run.shots.size() == 1,
		"First arrow hits three while the second is still flying")
	run.score = Rules.GOALS[0]
	_check(not run.fire(), "Cannot spend another arrow once goal is reached")
	for frame in 120:
		run.tick(1.0 / 60.0)
	_check(run.phase == Run.Phase.REWARD and run.level == 0 and run.results == [Rules.GOALS[0] + 10],
		"Wide rune grazes balloon and settles into the reward choice")

func _test_rewards() -> void:
	var run := Run.new()
	run.start(71)
	_check(_only_ball_kinds(run, [0]), "Only normal balloons before the first choice")
	_clear_level(run)
	_check(run.level == 0 and run.phase == Run.Phase.REWARD,
		"Clearing a level opens the three-choice reward")
	run.choose(1)
	_check(run.level == 1 and run.phase == Run.Phase.SHOOTING and run.weights == [6, 0, Rules.BALLOON_WEIGHT_STEP, 0],
		"Reward choice adds one weight step to the chosen kind and advances")
	_check(_only_ball_kinds(run, [0, 2]), "Explosive choice cannot introduce gold or marked balloons")
	run.field.active.assign([_balloon(0, 1, Vector2(300, 365))])
	_shoot(run)
	_check(run.last_shot == 20, "Unmodified arrow does not get the rune bonus")
	run.start(71)
	_check(run.slot_runes.count(-1) == 5 and _only_ball_kinds(run, [0]), "Restart clears unlocks and equipment")

func _only_ball_kinds(run: Run, allowed: Array[int]) -> bool:
	for kind in run.field.base_weights.size():
		if run.field.base_weights[kind] > 0.0 and kind not in allowed:
			return false
	return run.field.active.all(func(balloon: Dictionary) -> bool: return balloon.kind in allowed)

func _test_spawn_weights() -> void:
	var run := Run.new()
	run.start(71)
	run.field.active.clear()
	run.field.base_weights = PackedFloat32Array([6, 1, 0, 0])
	run.field.active.assign([
		_balloon(100, 0, Vector2.ZERO), _balloon(101, 0, Vector2.ZERO),
		_balloon(102, 1, Vector2.ZERO)])
	_check(run.field.effective_weights() == PackedFloat32Array([6, 1, 0, 0]),
		"Spawn weights follow base weights; locked kinds stay zero")
	_check(run.weights == [6, 0, 0, 0], "Effective weights do not mutate reward weights")
	var gold_draws := 0
	for draw in 4000:
		run.field.active.assign([
			_balloon(100, 0, Vector2.ZERO), _balloon(101, 0, Vector2.ZERO),
			_balloon(102, 1, Vector2.ZERO)])
		run.field.remaining = 1
		var spawned := run.field._new_balloon(0, 320.0)
		gold_draws += int(spawned.kind == 1)
	_check(gold_draws > 470 and gold_draws < 680,
		"Spawn probabilities follow base 6:1 weights (about one gold in seven)")
	# 相同亂數狀態、不同補位前的球池：確保補位當下抽選，沒有預抽種類。
	for kind in [1, 3]:
		run.field.active.clear()
		run.field.base_weights = PackedFloat32Array([0, 0, 0, 0])
		run.field.base_weights[kind] = 1
		run.field.remaining = 1
		run.field.refill[0] = Vector2(320.0, 0.005)
		run.field.tick(0.01)
		_check(run.field.active.size() == 1 and run.field.active[0].kind == kind
			and run.field.remaining == 0, "Refill uses current weights and consumes one remaining balloon")

func _clear_level(run: Run) -> void:
	run.score = Rules.GOALS[run.level] - 10
	run.field.active.assign([_balloon(0, 0, Vector2(300, 365))])
	_shoot(run)

func _test_campaign() -> void:
	for seed_number in range(1, 160):
		var run := Run.new()
		run.start(seed_number)
		while run.phase == Run.Phase.SHOOTING or run.phase == Run.Phase.REWARD:
			if run.phase == Run.Phase.REWARD:
				run.choose(run.level % 3)
				continue
			var targets := run.field.active.filter(func(b: Dictionary) -> bool:
				return b.pos.y > 170 and b.pos.y < 570)
			while targets.is_empty():
				run.tick(0.25)
				targets = run.field.active.filter(func(b: Dictionary) -> bool:
					return b.pos.y > 170 and b.pos.y < 570)
			targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return Rules.BALLOON_POINTS[a.kind] > Rules.BALLOON_POINTS[b.kind])
			var target: Dictionary = targets[0]
			var distance: float = target.pos.x - run.origin().x - Rules.ARROW_LENGTH
			var y: float = target.pos.y - target.speed * distance / Rules.SPEED
			_shoot(run, y)
		if run.phase == Run.Phase.WON and run.rune_score == 0:
			print("Build campaign, seed ", seed_number, " scores ", run.results)
			return
	_check(false, "Build campaign did not win")

func _test_twelve_levels() -> void:
	_check(Rules.GOALS.size() == 12 and Rules.TOTALS.size() == 12 and Rules.CAPS.size() == 12, "Twelve complete level definitions")
	var run := Run.new()
	run.start(7)
	for level in 12:
		_check(run.level == level and run.phase == Run.Phase.SHOOTING, "Each of twelve levels begins shooting")
		_clear_level(run)
		if level == 11:
			_check(run.phase == Run.Phase.WON and run.results.size() == 12, "Final clear wins immediately without useless rewards")
			break
		_check(run.phase == Run.Phase.REWARD and run.level == level,
			"Clearing opens the reward choice")
		while run.phase == Run.Phase.REWARD:
			run.choose(level % 3)
	_check(run.slot_runes.count(-1) == 5, "No rune equipment in the demo campaign")
	run.start(7)
	_check(run.level == 0 and run.results.is_empty() and run.slot_runes.count(-1) == 5, "Restart after twelve-level victory resets progression")

func _shoot(run: Run, y: float = 365.0) -> void:

	run.move((y - run.archer_y) / Rules.MOVE_SPEED, 1.0)
	if not run.fire():
		_check(false, "Expected a legal shot")
		return
	for frame in 400:
		run.tick(1.0 / 60.0)
		if run.shots.is_empty():
			return
	_check(false, "Shot should have finished")

func _balloon(id: int, kind: int, pos: Vector2) -> Dictionary:
	return {"id": id, "kind": kind, "slot": id, "pos": pos, "radius": 26.0, "speed": 0.0}
