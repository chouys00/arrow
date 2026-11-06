extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred(&"_verify")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func _verify() -> void:
	if OS.get_cmdline_user_args().has("--packed"):
		_check(not ResourceLoader.exists("res://tests/verify.gd"), "Tests excluded from export")
		_check(not FileAccess.file_exists("res://docs/PROJECT_SPEC.md"), "Internal docs excluded from export")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.run.start(1)
	await physics_frame
	game.get_window().focus_entered.emit()
	var start_y: float = game.run.archer_y
	_key(KEY_UP, true)
	await create_timer(0.15).timeout
	_check(game.run.archer_y < start_y - 10, "Held Up moves before focus exit")
	game.get_window().focus_exited.emit()
	var suspended_y: float = game.run.archer_y
	await create_timer(0.15).timeout
	_check(is_equal_approx(game.run.archer_y, suspended_y), "No movement while unfocused")
	_key(KEY_UP, false)
	game.get_window().focus_entered.emit()
	await create_timer(0.15).timeout
	_check(is_equal_approx(game.run.archer_y, suspended_y), "Released outside does not stick on return")
	_check(game.run.quiver.count(0) == 5 and game.run.shots.is_empty(), "Focus return does not shoot")
	_key(KEY_W, true)
	await create_timer(0.1).timeout
	_key(KEY_W, false)
	_check(game.run.archer_y < suspended_y, "Physical W also moves")
	game.run.start(1)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game.get_global_transform_with_canvas() * Vector2(1000, 175)
	game._unhandled_input(click)
	_check(game.run.shots.size() == 1 and game.run.shots[0].position.y == game.run.archer_y,
		"Click far above archer still shoots horizontally")
	_check(game.hud.coins.is_empty() and not game.pop_voices[0].playing,
		"Shooting without a hit does not trigger feedback")
	game.run.popped.emit(Vector2(400, 330), 0, 10)
	_check(game.hud.coins.size() == 1 and game.pop_voices[0].playing,
		"A pop starts both the coin and its sound")
	game.hud._process(0.46)
	_check(game.hud.coins.is_empty() and game.hud.score_flash > 0.0 and game.run.score == 0,
		"Coin arrival flashes without changing the score")
	game.run.start(1)
	game.run.score = 30
	# Restart through the UI signal, after injecting stale visual effects.
	game.arena.effects.append({"age": 0.0})
	game.run.popped.emit(Vector2(450, 330), 0, 10)
	game.hud.start_requested.emit()
	_check(game.run.score == 0 and game.run.results.is_empty(), "UI restart clears score")
	_check(game.run.quiver.count(0) == 5 and game.arena.effects.is_empty(), "UI restart clears arrows and effects")
	_check(game.hud.coins.is_empty() and game.hud.score_flash == 0.0,
		"UI restart clears coins and score flash")
	# Let the audio mixer release stopped playback before the test exits.
	await create_timer(0.15).timeout
	print("Scene verification failures: ", failures)
	quit(1 if failures else 0)
