extends SceneTree

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")

func _initialize() -> void:
	var seed_start := 1
	var aim_error := 0.0
	var args := OS.get_cmdline_user_args()
	for i in args.size() - 1:
		if args[i] == "--seed-start": seed_start = args[i + 1].to_int()
		if args[i] == "--aim-error": aim_error = args[i + 1].to_float()
	var failures := 0
	var rows: Array[Dictionary] = []
	for build in 4:
		for misses in [0, 1]:
			var reached := [0, 0, 0, 0, 0, 0]
			var cleared := [0, 0, 0, 0, 0, 0]
			var spare := [0, 0, 0, 0, 0, 0]
			for seed_number in range(seed_start, seed_start + 100):
				var aiming := RandomNumberGenerator.new()
				aiming.seed = seed_number + 10000
				var run := Run.new()
				run.start(seed_number)
				var visited := -1
				while run.phase == Run.Phase.SHOOTING:
					if visited != run.level:
						visited = run.level
						reached[visited] += 1
						if misses == 1:
							if not shoot(run, 599.0):
								quit(1)
								return
					if run.phase != Run.Phase.SHOOTING:
						break
					var targets := candidates(run)
					for wait_frame in 600:
						if not targets.is_empty():
							break
						run.tick(1.0 / 60.0)
						targets = candidates(run)
					if targets.is_empty():
						push_error("No aimable target")
						quit(1)
						return
					if not shoot(run, float(targets[0].aim) + aiming.randf_range(-aim_error, aim_error)):
						quit(1)
						return
					if run.phase == Run.Phase.REWARD or run.phase == Run.Phase.WON:
						cleared[visited] += 1
						spare[visited] += run.quiver.size() - run.quiver.count(-1)
						if run.phase == Run.Phase.WON:
							break
						run.choose(build if build < 3 else visited % 3)
						if run.phase == Run.Phase.RUNE_REWARD:
							run.choose(0 if build == 0 else (1 if build == 1 else 2))
							run.equip_rune(0 if run.slot_runes[0] == -1 else 1)
			var row := {"build": build, "misses_per_level": misses, "reached": reached,
				"cleared": cleared, "unused_arrows_on_clear": spare}
			rows.append(row)
			print(JSON.stringify(row))
			if cleared[5] < (90 if misses == 0 else 75):
				failures += 1
	var report := {"seeds": 100, "seed_start": seed_start, "aim_error": aim_error,
		"goals": Rules.GOALS, "caps": Rules.CAPS, "results": rows, "failures": failures}
	var output := FileAccess.open("res://build/balance-latest.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "\t"))
	quit(1 if failures else 0)

func candidates(run: Run) -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	for balloon in run.field.active:
		var dx: float = balloon.pos.x - run.origin().x - Rules.ARROW_LENGTH
		var flight := maxf(dx / Rules.SPEED, 0.0)
		var travel := maxf(flight - float(balloon.entry_delay), 0.0)
		var y: float = balloon.pos.y - balloon.speed * travel
		if y < 160 or y > 560:
			continue
		var value := 0
		for other in run.field.active:
			var other_dx: float = other.pos.x - run.origin().x - Rules.ARROW_LENGTH
			var other_travel := maxf(other_dx / Rules.SPEED - float(other.entry_delay), 0.0)
			var other_y: float = other.pos.y - other.speed * other_travel
			if absf(other_y - y) <= other.radius:
				value += Rules.BALLOON_POINTS[other.kind]
		targets.append({"aim": y, "value": value, "x": balloon.pos.x})
	targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.x < b.x if a.value == b.value else a.value > b.value)
	return targets

func shoot(run: Run, y: float) -> bool:
	run.move((y - run.archer_y) / Rules.MOVE_SPEED, 1.0)
	if not run.fire():
		push_error("Illegal simulated shot")
		return false
	for frame in 400:
		run.tick(1.0 / 60.0)
		if run.shots.is_empty():
			return true
	push_error("Simulated shot did not settle")
	return false
