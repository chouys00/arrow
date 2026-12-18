extends SceneTree
## 截圖驗證：xvfb-run godot --rendering-method gl_compatibility --audio-driver Dummy
##   --script tests/screenshot.gd -- --out ~/workspace/2026-12-17-windstring-art/screenshots

var out_dir := "/tmp"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size() - 1:
		if args[i] == "--out":
			out_dir = args[i + 1]
	call_deferred(&"_run")

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(out_dir + "/" + name)
	print("saved ", name)

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await create_timer(0.3).timeout
	# 10: HUD（爆破 build 進行中，箭飛行）
	game.run.start(42)
	game.run.level = 5
	game.run.debug_set_build([2, 1, 1], ["jump_blast", "fire_zone", "mark_chain"],
		[6.0, 0.0, 1.7, 1.0, 1.0])
	game.hud.refresh()
	await create_timer(3.2).timeout
	game.run.archer_y = 430.0
	game.run.fire()
	await create_timer(0.9).timeout
	await _save("10-hud.png")
	# 11: 三選一卡片（稀有/普通/代價三流派）
	game.run.start(7)
	game.run.level = 6
	game.run.debug_set_build([2, 2, 2], ["jump_blast", "mark_chain"], [6.0, 0.0, 1.7, 1.7, 1.7])
	game.run.score = 265
	game.run.results.assign([120, 160, 210, 220, 240, 260])
	game.run.phase = game.run.Phase.REWARD
	game.run.offers.assign(["nuclear", "giant_blade", "focused_hunter"])
	game.run.offer_is_wind = false
	game.run.rerolls_left = 1
	game.hud.refresh()
	await create_timer(1.8).timeout
	await _save("11-cards.png")
	# 12: 結算（通關十二關）
	game.run.start(9)
	game.run.level = 11
	game.run.score = 345
	game.run.base_score = 300
	game.run.chain_score = 45
	game.run.results.assign([125, 158, 205, 218, 231, 247, 259, 268, 285, 304, 318, 345])
	game.run.phase = game.run.Phase.WON
	game.hud.refresh()
	await create_timer(2.6).timeout
	await _save("12-won.png")
	# 13: 巨箭變大
	game.run.start(13)
	game.run.level = 4
	game.run.debug_set_build([0, 0, 3], ["giant_blade", "chain_grow"],
		[6.0, 0.0, 0.0, 0.0, 2.2])
	game.hud.refresh()
	await create_timer(3.0).timeout
	var target_y := 430.0
	for balloon in game.run.field.active:
		if balloon.kind == 4 and balloon.pos.y > 250 and balloon.pos.y < 560:
			target_y = balloon.pos.y - balloon.speed * (balloon.pos.x - 187.0) / 240.0
			break
	game.run.archer_y = clampf(target_y, 200.0, 560.0)
	game.run.fire()
	await create_timer(2.2).timeout
	await _save("13-giant-arrow.png")
	# 14: 主畫面（開始）
	game.run.phase = game.run.Phase.READY
	game.hud.refresh()
	await create_timer(0.6).timeout
	await _save("14-title.png")
	# 15: 開局簡介
	await _save("15-intro.png")
	# 16: 已選能力面板（遊戲中開啟，暫停）
	game.run.start(21)
	game.run.level = 5
	game.run.debug_set_build([2, 1, 1],
		["jump_blast", "fire_zone", "mark_chain", "gold_bag", "wind_charm"],
		[6.0, 0.0, 1.7, 1.0, 1.0])
	game.hud.refresh()
	await create_timer(1.2).timeout
	game.hud.toggle_abilities(true)
	await create_timer(0.6).timeout
	await _save("16-abilities.png")
	# 17: 射擊中即時分數（箭還在飛、已破分數已跳動，run.score 尚未入帳）
	game.hud.toggle_abilities(false)
	game.run.start(33)
	game.hud.refresh()
	await create_timer(3.0).timeout
	game.run.archer_y = 380.0
	game.run.fire()
	await create_timer(2.4).timeout
	print("17 live=", game.run.live_score(), " settled=", game.run.score,
		" header=", game.hud.header.text)
	await _save("17-live-score.png")
	# 18: 箭變大特寫（天穹巨箭第一支箭變大 2 次）
	game.run.start(55)
	game.run.level = 5
	game.run.debug_set_build([0, 0, 3], ["sky_giant", "giant_blade"],
		[6.0, 0.0, 0.0, 0.0, 2.2])
	game.hud.refresh()
	await create_timer(3.0).timeout
	game.run.archer_y = 400.0
	game.run.fire()
	await create_timer(1.6).timeout
	await _save("18-giant-arrow.png")
	# 19: 整數分數 HUD（射擊中，分數無小數）
	game.run.start(33)
	game.hud.refresh()
	await create_timer(3.0).timeout
	game.run.archer_y = 380.0
	game.run.fire()
	await create_timer(2.4).timeout
	print("19 header=", game.hud.header.text)
	await _save("19-int-score-hud.png")
	# 19b: 整數分數結算
	game.run.start(9)
	game.run.level = 11
	game.run.score = 345
	game.run.results.assign([125, 158, 205, 218, 231, 247, 259, 268, 285, 304, 318, 345])
	game.run.phase = game.run.Phase.WON
	game.hud.refresh()
	await create_timer(2.6).timeout
	await _save("19-int-score-settle.png")
	# 20: 場面改版 HUD（無氣球剩餘/陣風，球循環＋特殊球上限）
	game.run.start(42)
	game.run.level = 5
	game.run.debug_set_build([2, 1, 1], ["jump_blast", "field_bloom"],
		[6.0, 0.0, 1.7, 1.0, 1.0])
	game.hud.refresh()
	await create_timer(3.2).timeout
	game.run.archer_y = 430.0
	game.run.fire()
	await create_timer(0.9).timeout
	print("20 status=", game.hud.status.text, " caps=", game.run.kind_caps())
	await _save("20-field-cycle-hud.png")
	# 21: 開局預填滿場淡入+微浮升（左到右錯開，截在淡入中段）
	game.run.start(42)
	game.hud.refresh()
	await create_timer(0.45).timeout
	await _save("21-opening-prefill.png")
	quit(0)
