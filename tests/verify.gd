extends SceneTree

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")

var failures := 0

func _initialize() -> void:
	_test_flow()
	_test_collision_and_chain()
	_test_repeatability()
	_test_campaign(0, 1)
	_test_campaign(2, 2)
	print("Verification failures: ", failures)
	quit(1 if failures else 0)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _test_flow() -> void:
	var run := Run.new()
	run.start(42)
	_check(run.field.queue.size() == 8 and run.field.active.size() == 4, "Opening counts")
	_check(run.quiver.count(0) == 5, "Five normal arrows")
	_check(not run.fire(Vector2(0, 365)), "Cannot shoot behind archer")
	var balloon := run.field.active[0]
	balloon.pos.y = Rules.FIELD.position.y - balloon.radius - 1
	run.tick(0.01)
	_check(balloon.pos.y > Rules.FIELD.end.y and run.field.active.size() == 4, "Wrap keeps the same balloon")
	for index in 5:
		_shoot(run, Vector2(120, 599))
	_check(run.phase == Run.Phase.LOST, "Five misses lose")
	run.start(42)
	_check(run.phase == Run.Phase.SHOOTING and run.score == 0 and run.results.is_empty(), "Restart clears run")
	run.quiver.assign([-1, -1, -1, -1, 0])
	run.select(4)
	run.score = 20
	run.field.active.assign([_balloon(10, 0, Vector2(300, 365))])
	_shoot(run, Vector2(300, 365))
	_check(run.phase == Run.Phase.REWARD and run.score == 30, "Last arrow reaching threshold wins")
	run.start(42)
	run.field.queue.clear()
	run.field.active.assign([_balloon(10, 0, Vector2(300, 365))])
	_shoot(run, Vector2(300, 365))
	_check(run.phase == Run.Phase.LOST and run.quiver.count(-1) == 1, "Exhausted targets lose below goal")

func _test_collision_and_chain() -> void:
	var run := Run.new()
	run.start(12)
	run.quiver[0] = 2
	run.runes.assign([0, 1])
	run.field.active.assign([
		_balloon(3, 1, Vector2(430, 365)),
		_balloon(2, 2, Vector2(384, 365)),
		_balloon(0, 3, Vector2(325, 365)),
		_balloon(1, 2, Vector2(366, 365))
	])
	_check(run.fire(Vector2(1000, 365)), "Fire explosive arrow")
	_check(not run.fire(Vector2(1000, 365)), "One shot at a time")
	run.tick(0.6)
	_check(run.base_score == 50 and run.chain_score == 15 and run.rune_score == 15, "Swept hit and overlapping effects score once")
	_check(run.last_shot == 80 and run.phase == Run.Phase.REWARD, "Finish entire chain before transition")

func _test_repeatability() -> void:
	var first := Run.new()
	var second := Run.new()
	for run in [first, second]:
		run.start(71)
		run.score = 25
		_shoot(run, _target(run.field.active[0], run.origin().x, run.field.active[0].pos.y), run.field.active[0].pos.y)
	_check(first.offers == second.offers and first.offers.size() == 3, "Seed reproduces reward choices")
	_check(first.field.queue == second.field.queue and first.field.active == second.field.active, "Seed reproduces field")

func _test_campaign(first_choice: int, second_choice: int) -> void:
	# Exercise the real movement, shot and reward functions with reproducible aim.
	for seed_number in range(1, 160):
		var run := Run.new()
		run.start(seed_number)
		var special_used := false
		while run.phase == Run.Phase.SHOOTING:
			for slot in run.quiver.size():
				if run.quiver[slot] > 0:
					run.select(slot)
					special_used = true
					break
			var targets := run.field.active.filter(func(b: Dictionary) -> bool:
				return b.pos.y > 170 and b.pos.y < 570)
			while targets.is_empty():
				run.tick(0.25)
				targets = run.field.active.filter(func(b: Dictionary) -> bool:
					return b.pos.y > 170 and b.pos.y < 570)
			targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return _priority(a, run) > _priority(b, run))
			var target: Dictionary = targets[0]
			var y: float = target.pos.y
			_shoot(run, _target(target, run.origin().x, y), y)
			if run.phase == Run.Phase.REWARD:
				run.choose(first_choice if run.level == 0 else second_choice)
		var build_worked := special_used and run.weights != Rules.BALLOON_WEIGHTS if first_choice == 0 else run.rune_score > 0 and not special_used
		if run.phase == Run.Phase.WON and build_worked:
			print("Campaign choices ", first_choice, "/", second_choice, " seed ", seed_number, " scores ", run.results, " rune bonus ", run.rune_score)
			return
	_check(false, "Campaign with reward choices %d/%d did not win" % [first_choice, second_choice])

func _priority(balloon: Dictionary, run: Run) -> int:
	var neighbors := run.field.nearby(balloon.pos, Rules.ARROW_BLAST).size() - 1
	return Rules.BALLOON_POINTS[balloon.kind] + (neighbors * 20 if balloon.kind == 2 or run.quiver[run.selected] == 2 else 0)

func _target(balloon: Dictionary, x: float, y: float) -> Vector2:
	var point: Vector2 = balloon.pos
	point.y -= float(balloon.speed) * Vector2(x, y).distance_to(point) / Rules.SPEED
	return point

func _shoot(run: Run, aim: Vector2, y: float = 365.0) -> void:
	run.move((y - run.archer_y) / Rules.MOVE_SPEED, 1.0)
	if not run.fire(aim):
		_check(false, "Expected a legal shot")
		return
	for frame in 120:
		run.tick(1.0 / 60.0)
		if run.shot == null:
			return
	_check(false, "Shot should have finished")

func _balloon(id: int, kind: int, pos: Vector2) -> Dictionary:
	return {"id": id, "kind": kind, "slot": id, "pos": pos, "radius": 26.0, "speed": 0.0}
