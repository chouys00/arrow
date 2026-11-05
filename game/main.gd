extends Node2D

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")
const Arena = preload("res://game/arena.gd")
const Hud = preload("res://game/hud.gd")

var run := Run.new()
var arena := Arena.new()
var hud := Hud.new()
var focused := true

func _ready() -> void:
	_bind_key(&"archer_up", KEY_W)
	_bind_key(&"archer_up", KEY_UP)
	_bind_key(&"archer_down", KEY_S)
	_bind_key(&"archer_down", KEY_DOWN)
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
	run.popped.connect(arena.pop)
	get_window().focus_exited.connect(_suspend)
	get_window().focus_entered.connect(_resume)
	hud.refresh()
	# A fixed seed is useful for reproducing a balance issue in the editor.
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--seed" and args[1].is_valid_int():
		run.start(args[1].to_int())

func _bind_key(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)

func _start() -> void:
	arena.effects.clear()
	run.start(randi())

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
		var aim: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if Rules.FIELD.has_point(aim):
			run.fire(aim)
	for slot in Rules.ARROWS:
		if event.is_action_pressed(StringName("slot_%d" % slot)):
			run.select(slot)
