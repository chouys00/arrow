extends Node2D

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")
const Arena = preload("res://game/arena.gd")
const Hud = preload("res://game/hud.gd")

var run := Run.new()
var arena := Arena.new()
var hud := Hud.new()
var focused := true
var acceptance_log: FileAccess
var acceptance_console := false
var acceptance_elapsed := 0.0
var pop_voices: Array[AudioStreamPlayer] = []
var next_pop_voice := 0
var feedback_rng := RandomNumberGenerator.new()

func _ready() -> void:
	_bind_key(&"archer_up", KEY_W)
	_bind_key(&"archer_up", KEY_UP)
	_bind_key(&"archer_down", KEY_S)
	_bind_key(&"archer_down", KEY_DOWN)
	_bind_key(&"gust", KEY_G)
	for slot in Rules.ARROWS:
		_bind_key(StringName("slot_%d" % slot), KEY_1 + slot)
	InputMap.add_action(&"shoot")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event(&"shoot", click)
	arena.run = run
	add_child(arena)
	hud.run = run
	add_child(hud)
	hud.start_requested.connect(_start)
	hud.slot_requested.connect(run.select)
	hud.reward_requested.connect(run.choose)
	hud.rune_slot_requested.connect(run.equip_rune)
	run.changed.connect(hud.refresh)
	_prepare_pop_audio()
	run.popped.connect(_on_pop)
	get_window().focus_exited.connect(_suspend)
	get_window().focus_entered.connect(_resume)
	hud.refresh()
	# A fixed seed is useful for reproducing a balance issue in the editor.
	var args := OS.get_cmdline_user_args()
	for index in args.size() - 1:
		if args[index] == "--seed" and args[index + 1].is_valid_int():
			run.start(args[index + 1].to_int())
		if args[index] == "--acceptance-log":
			if OS.has_feature("web"):
				acceptance_console = args[index + 1] == "console"
			else:
				acceptance_log = FileAccess.open(args[index + 1], FileAccess.WRITE)
				if acceptance_log == null:
					push_error("Cannot open acceptance log: %s" % args[index + 1])

func _process(delta: float) -> void:
	if acceptance_log == null and not acceptance_console:
		return
	acceptance_elapsed += delta
	if acceptance_elapsed < 0.05:
		return
	acceptance_elapsed = 0.0
	var balloons: Array[Dictionary] = []
	for balloon in run.field.active:
		balloons.append({"id": balloon.id, "kind": balloon.kind,
			"x": balloon.pos.x, "y": balloon.pos.y, "speed": balloon.speed})
	var snapshot := JSON.stringify({"time": Time.get_unix_time_from_system(),
		"phase": run.phase, "level": run.level, "score": run.score,
		"results": run.results, "focused": focused, "archer_y": run.archer_y,
		"axis": Input.get_axis(&"archer_up", &"archer_down"),
		"selected": run.selected, "quiver": run.quiver,
		"slot_runes": run.slot_runes, "pending_rune": run.pending_rune,
		"shot": not run.shots.is_empty(), "balloons": balloons})
	if acceptance_console:
		print("ACCEPTANCE ", snapshot)
	else:
		acceptance_log.store_line(snapshot)
		acceptance_log.flush()

func _bind_key(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)

func _start() -> void:
	arena.effects.clear()
	hud.clear_hit_feedback()
	for voice in pop_voices:
		voice.stop()
	run.start(randi())

func _prepare_pop_audio() -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(2 * 1764)
	for index in 1764:
		var t := float(index) / stream.mix_rate
		var attack := minf(t / 0.001, 1.0)
		var release := 1.0 - smoothstep(0.05, 0.08, t)
		var tone := sin(TAU * (640.0 * t - 3100.0 * t * t)) * exp(-68.0 * t)
		var noise := feedback_rng.randf_range(-1.0, 1.0) * exp(-220.0 * t)
		var sample := (0.64 * tone + 0.25 * noise) * attack * release
		samples.encode_s16(index * 2, roundi(sample * 32767.0))
	stream.data = samples
	for index in 4:
		var voice := AudioStreamPlayer.new()
		voice.stream = stream
		voice.volume_db = -13.0
		add_child(voice)
		pop_voices.append(voice)

func _on_pop(at: Vector2, kind: int, points: int) -> void:
	arena.pop(at, kind, points)
	hud.launch_coin(arena.get_global_transform_with_canvas() * at)
	var voice := pop_voices[next_pop_voice]
	next_pop_voice = (next_pop_voice + 1) % pop_voices.size()
	voice.stop()
	voice.pitch_scale = feedback_rng.randf_range(0.93, 1.09)
	voice.play()

func _suspend() -> void:
	focused = false
	Input.action_release(&"archer_up")
	Input.action_release(&"archer_down")

func _resume() -> void:
	focused = true

func _physics_process(delta: float) -> void:
	if focused and run.phase == Run.Phase.SHOOTING:
		run.move(Input.get_axis(&"archer_up", &"archer_down"), delta)
		run.tick(delta)

func _unhandled_input(event: InputEvent) -> void:
	if not focused or run.phase != Run.Phase.SHOOTING:
		return
	if event is InputEventMouseButton and event.is_action_pressed(&"shoot"):
		var click: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if Rules.FIELD.has_point(click):
			run.fire()
	if event.is_action_pressed(&"gust"):
		run.gust()
	for slot in Rules.ARROWS:
		if event.is_action_pressed(StringName("slot_%d" % slot)):
			run.select(slot)
