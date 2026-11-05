extends SceneTree

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")

var failures := 0

func _initialize() -> void:
	_test_flow()
	_test_collision_and_chain()
	_test_rewards()
	_test_campaign()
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
	run.slot_runes[0] = 1
	run.field.active.assign([
		_balloon(3, 1, Vector2(430, 365)),
		_balloon(2, 2, Vector2(384, 365)),
		_balloon(0, 2, Vector2(325, 365)),
		_balloon(1, 3, Vector2(366, 365))
	])
	_check(run.fire(Vector2(1000, 365)), "Fire rune-equipped arrow")
	_check(not run.fire(Vector2(1000, 365)), "One shot at a time")
	run.tick(1.3)
	_check(run.base_score == 60 and run.chain_score == 10 and run.rune_score == 10, "Swept hit and overlapping effects score once")
	_check(run.last_shot == 80 and run.phase == Run.Phase.REWARD, "Finish entire chain before transition")

func _test_rewards() -> void:
	var run := Run.new()
	run.start(71)
	_check(_only_ball_kinds(run, [0]), "Only normal balloons before the first choice")
	_clear_level(run)
	run.choose(1)
	_check(run.level == 1 and run.phase == Run.Phase.SHOOTING, "First reward immediately starts level two")
	_check(_only_ball_kinds(run, [0, 2]), "Explosive choice cannot introduce gold or marked balloons")
	var repeated := Run.new()
	repeated.start(71)
	_clear_level(repeated)
	repeated.choose(1)
	_check(run.field.active == repeated.field.active and run.field.queue == repeated.field.queue, "Seed and choice reproduce field")
	_clear_level(run)
	run.choose(0)
	_check(run.phase == Run.Phase.RUNE_REWARD and run.level == 1, "Second clear grants both rewards")
	run.choose(0)
	_check(run.phase == Run.Phase.RUNE_SLOT, "Rune must be assigned before continuing")
	run.equip_rune(4)
	_check(run.level == 2 and run.slot_runes == [-1, -1, -1, -1, 0], "Player chooses the arrow slot")
	_check(_only_ball_kinds(run, [0, 1, 2]), "Third level includes only unlocked kinds")
	run.field.active.assign([_balloon(0, 1, Vector2(300, 365))])
	_shoot(run, Vector2(300, 365))
	_check(run.last_shot == 20, "Unmodified arrow does not get the rune bonus")
	run.select(4)
	run.field.active.assign([_balloon(1, 1, Vector2(300, 365))])
	_shoot(run, Vector2(300, 365))
	_check(run.last_shot == 25, "Only the selected arrow gets the rune bonus")
	run.start(71)
	_check(run.slot_runes.count(-1) == 5 and _only_ball_kinds(run, [0]), "Restart clears unlocks and equipment")

func _only_ball_kinds(run: Run, allowed: Array[int]) -> bool:
	return run.field.queue.all(func(kind: int) -> bool: return kind in allowed) and run.field.active.all(
		func(balloon: Dictionary) -> bool: return balloon.kind in allowed)

func _clear_level(run: Run) -> void:
	run.score = Rules.GOALS[run.level] - 10
	run.field.active.assign([_balloon(0, 0, Vector2(300, 365))])
	_shoot(run, Vector2(300, 365))

func _test_campaign() -> void:
	for seed_number in range(1, 160):
		var run := Run.new()
		run.start(seed_number)
		while run.phase == Run.Phase.SHOOTING:
			var targets := run.field.active.filter(func(b: Dictionary) -> bool:
				return b.pos.y > 170 and b.pos.y < 570)
			while targets.is_empty():
				run.tick(0.25)
				targets = run.field.active.filter(func(b: Dictionary) -> bool:
					return b.pos.y > 170 and b.pos.y < 570)
			targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return Rules.BALLOON_POINTS[a.kind] > Rules.BALLOON_POINTS[b.kind])
			var target: Dictionary = targets[0]
			var y: float = target.pos.y
			_shoot(run, _target(target, run.origin().x, y), y)
			if run.phase == Run.Phase.REWARD:
				run.choose(0)
			if run.phase == Run.Phase.RUNE_REWARD:
				run.choose(0)
				run.equip_rune(0)
		if run.phase == Run.Phase.WON and run.rune_score > 0:
			print("Gold campaign seed ", seed_number, " scores ", run.results, " rune bonus ", run.rune_score)
			return
	_check(false, "Gold campaign did not win with its rune")

func _target(balloon: Dictionary, x: float, y: float) -> Vector2:
	var point: Vector2 = balloon.pos
	point.y -= float(balloon.speed) * Vector2(x, y).distance_to(point) / Rules.SPEED
	return point

func _shoot(run: Run, aim: Vector2, y: float = 365.0) -> void:
	run.move((y - run.archer_y) / Rules.MOVE_SPEED, 1.0)
	if not run.fire(aim):
		_check(false, "Expected a legal shot")
		return
	for frame in 180:
		run.tick(1.0 / 60.0)
		if run.shot == null:
			return
	_check(false, "Shot should have finished")

func _balloon(id: int, kind: int, pos: Vector2) -> Dictionary:
	return {"id": id, "kind": kind, "slot": id, "pos": pos, "radius": 26.0, "speed": 0.0}
