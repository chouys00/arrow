extends SceneTree

const Rules = preload("res://game/rules.gd")
const Run = preload("res://game/run.gd")
const Shot = preload("res://game/shot.gd")
const Cards = preload("res://game/cards.gd")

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
	_test_card_pool()
	_test_abilities()
	print("Verification failures: ", failures)
	quit(1 if failures else 0)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _test_flow() -> void:
	var run := Run.new()
	run.start(42)
	_check(run.field.active.size() == 12, "Opening counts")
	_check(run.field.active.filter(Rules.balloon_visible).size() == 12, "Opening field prefilled")
	for opening_balloon in run.field.active:
		_check(opening_balloon.pos.y > Rules.FIELD.position.y
			and opening_balloon.pos.y < Rules.FIELD.end.y, "Opening balloons distributed in field")
	_check(Rules.GOALS[0] == 120, "First goal is 120")
	_check(run.quiver.count(0) == 5, "Five normal arrows")
	var balloon := run.field.active[0]
	balloon.entry_delay = 0.0
	balloon.pos.y = Rules.FIELD.position.y - float(balloon.radius) - 20.0
	var escaped_kind: int = balloon.kind
	var escaped_slot: int = balloon.slot
	run.field.tick(0.01)
	_check(run.field.active.has(balloon) and run.field.active.size() == 12
		and balloon.kind == escaped_kind and balloon.slot == escaped_slot
		and balloon.pos.y > Rules.FIELD.end.y - 10.0,
		"Escaped balloon cycles back below in same lane, same kind")
	run.field.active.clear()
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
	# 無總球數限制：只射一箭未達標不會因球耗盡失敗
	run.start(42)
	run.field.active.assign([_balloon(10, 0, Vector2(300, 365))])
	_shoot(run)
	_check(run.phase == Run.Phase.SHOOTING and run.quiver.count(-1) == 1,
		"No balloon supply limit; only arrows limit the level")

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
	_check(run.base_score == 61 and run.chain_score == 10 and run.rune_score == 10, "Swept hit and overlapping effects score once")
	_check(run.last_shot == 81 and run.phase == Run.Phase.SHOOTING, "Finish entire chain before transition")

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
	# 預填高度涵蓋全場並列內錯開（消除開局空窗），第 2 關最高直擊 4 顆屬預期
	_check(best_hits == [4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5], "Prefilled opening supports four to five direct hits")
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
	for frame in 252:
		run.tick(1.0 / 60.0)
	_check(run.phase == Run.Phase.SHOOTING and run.score == 30 and run.shots.size() == 1,
		"First arrow hits three while the second is still flying")
	run.score = Rules.GOALS[0]
	_check(not run.fire(), "Cannot spend another arrow once goal is reached")
	for frame in 60:
		run.tick(1.0 / 60.0)
	_check(run.phase == Run.Phase.REWARD and run.level == 0 and run.results == [Rules.GOALS[0] + 10],
		"Wide rune grazes balloon and settles into the reward choice")

func _test_rewards() -> void:
	var run := Run.new()
	run.start(71)
	_check(_only_ball_kinds(run, [0]), "Only normal balloons before the first choice")
	_clear_level(run)
	_check(run.level == 0 and run.phase == Run.Phase.REWARD and run.offers.size() == 3,
		"Clearing a level opens the three-choice reward")
	# 第一抽無已投資流派：只能是氣球卡或中立卡（能力卡前提鎖）
	for id in run.offers:
		_check(Cards.by_id(id).rarity in ["balloon", "neutral"],
			"Ability cards locked before first balloon pick")
	var blast_index := run.offers.find("balloon_blast")
	if blast_index >= 0:
		run.choose(blast_index)
		_check(run.level == 1 and run.phase == Run.Phase.SHOOTING
			and run.weights == [6.0, 0.0, 1.0, 0.0, 0.0] and run.picks == [1, 0, 0],
			"Balloon card adds first weight step and advances")
		_check(_only_ball_kinds(run, [0, 2]), "Explosive choice cannot introduce other kinds")
	else:
		run.choose(0)
	run.field.active.assign([_balloon(0, 1, Vector2(300, 365))])
	_shoot(run)
	_check(run.last_shot == 30, "Gold balloon scores 30 without rune bonus")
	run.start(71)
	_check(run.slot_runes.count(-1) == 6 and _only_ball_kinds(run, [0])
		and run.picks == [0, 0, 0] and run.owned.is_empty(),
		"Restart clears unlocks and equipment")

func _only_ball_kinds(run: Run, allowed: Array[int]) -> bool:
	for kind in run.field.base_weights.size():
		if run.field.base_weights[kind] > 0.0 and kind not in allowed:
			return false
	return run.field.active.all(func(balloon: Dictionary) -> bool: return balloon.kind in allowed)

func _test_spawn_weights() -> void:
	var run := Run.new()
	run.start(71)
	run.field.active.clear()
	run.field.base_weights = PackedFloat32Array([6, 1, 0, 0, 0])
	run.field.active.assign([
		_balloon(100, 0, Vector2.ZERO), _balloon(101, 0, Vector2.ZERO),
		_balloon(102, 1, Vector2.ZERO)])
	_check(run.field.effective_weights() == PackedFloat32Array([6, 1, 0, 0, 0]),
		"Spawn weights follow base weights; locked kinds stay zero")
	_check(run.weights == [6.0, 0.0, 0.0, 0.0, 0.0], "Effective weights do not mutate reward weights")
	var gold_draws := 0
	for draw in 4000:
		run.field.active.assign([
			_balloon(100, 0, Vector2.ZERO), _balloon(101, 0, Vector2.ZERO),
			_balloon(102, 1, Vector2.ZERO)])
		var spawned := run.field._new_balloon(0, 320.0)
		gold_draws += int(spawned.kind == 1)
	_check(gold_draws > 470 and gold_draws < 680,
		"Spawn probabilities follow base 6:1 weights (about one gold in seven)")
	# 特殊球場上上限：達上限種類權重歸零
	run.field.base_weights = PackedFloat32Array([6, 1, 1, 0, 0])
	run.field.kind_caps.assign([99, 1, 2, 1, 1])
	run.field.active.assign([_balloon(100, 1, Vector2.ZERO), _balloon(101, 2, Vector2.ZERO)])
	_check(run.field.effective_weights() == PackedFloat32Array([6, 0, 1, 0, 0]),
		"Kind at field cap gets zero spawn weight")
	# 相同亂數狀態、不同補位前的球池：確保補位當下抽選，沒有預抽種類。
	for kind in [1, 3]:
		run.field.active.clear()
		run.field.base_weights = PackedFloat32Array([0, 0, 0, 0, 0])
		run.field.base_weights[kind] = 1
		run.field.refill[0] = Vector2(320.0, 0.005)
		run.field.tick(0.01)
		_check(run.field.active.size() == 1 and run.field.active[0].kind == kind,
			"Refill uses current weights")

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
			# 瞄準預測收益最高的一列（預填滿場後單目標瞄準不足以代表正常瞄準）
			var y := 365.0
			var best := -1.0
			for cand in targets:
				var cy: float = cand.pos.y - cand.speed * (cand.pos.x - run.origin().x - Rules.ARROW_LENGTH) / Rules.SPEED
				if cy < 170.0 or cy > 570.0:
					continue
				var value := 0.0
				for b in targets:
					var by: float = b.pos.y - b.speed * (b.pos.x - run.origin().x - Rules.ARROW_LENGTH) / Rules.SPEED
					if absf(by - cy) <= b.radius:
						value += Rules.BALLOON_POINTS[b.kind]
				if value > best:
					best = value
					y = cy
			_shoot(run, y)
		if run.phase == Run.Phase.WON and run.rune_score == 0:
			print("Build campaign, seed ", seed_number, " scores ", run.results)
			return
	_check(false, "Build campaign did not win")

func _test_twelve_levels() -> void:
	_check(Rules.GOALS.size() == 12 and Rules.CAPS.size() == 12, "Twelve complete level definitions")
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
	_check(run.slot_runes.count(-1) == 6, "No rune equipment in the demo campaign")
	run.start(7)
	_check(run.level == 0 and run.results.is_empty() and run.slot_runes.count(-1) == 6 and run.owned.is_empty(), "Restart after twelve-level victory resets progression")

func _test_card_pool() -> void:
	_check(Cards.CARDS.size() == 29, "Pool has 29 cards (3 balloon + 18 ability + 8 neutral)")
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	# 前提鎖：未投資時能力卡不進池；投資爆破後爆破能力進池、其他流派不進
	var pool := Cards.eligible([0, 0, 0], {})
	_check(pool.all(func(c: Dictionary) -> bool: return c.rarity in ["balloon", "neutral"]),
		"No ability cards before any investment")
	pool = Cards.eligible([1, 0, 0], {})
	_check(pool.any(func(c: Dictionary) -> bool: return c.id == "jump_blast")
		and not pool.any(func(c: Dictionary) -> bool: return c.id == "mark_chain"),
		"Ability cards unlock only for invested archetype")
	# 保底組成：至少 1 張已投資流派＋至少 1 張其他來源（大量抽樣）
	for trial in 300:
		var offers := Cards.draw_offers(rng, [2, 0, 0], {}, 5, false)
		_check(offers.size() == 3, "Always three offers")
		var archs := offers.map(func(id: String) -> int: return Cards.by_id(id).arch)
		_check(archs.has(0), "Guaranteed invested archetype card")
		_check(archs.any(func(a: int) -> bool: return a != 0),
			"Guaranteed other-source card")
		if failures > 0:
			break
	# 風勢額外三選一保證稀有
	for trial in 100:
		var offers := Cards.draw_offers(rng, [1, 1, 0], {}, 6, true)
		_check(offers.any(func(id: String) -> bool:
			return Cards.by_id(id).rarity == "rare"), "Wind reward guarantees a rare")
		if failures > 0:
			break
	# 氣球卡遞減與上限 5 次
	var run := Run.new()
	run.start(3)
	for i in 6:
		run.apply_card("balloon_blast")
	_check(run.picks[0] == 5 and is_equal_approx(run.weights[2], 2.8),
		"Balloon picks cap at 5 with diminishing weights")
	# 金球袋與代價卡權重
	run.apply_card("gold_bag")
	_check(is_equal_approx(run.weights[1], 1.0), "Gold bag adds low gold weight")
	# 上限：初始 2＋氣球卡 5 次 = 7；不穩定火藥再 +3；球場豐盈三流派各 +1
	_check(run.kind_caps()[2] == 7, "Balloon picks raise kind cap by 1 each")
	run.apply_card("unstable")
	_check(run.kind_caps()[2] == 10, "Unstable raises blast cap by 3")
	_check(Cards.desc_of(Cards.by_id("balloon_blast"), run.kind_caps(), run.owned).contains("上限 +1"),
		"Cap increase is explicit in card text")
	# 中立卡數值
	run.apply_card("quiver_up")
	run.apply_card("field_bloom")
	_check(run.arrow_count() == 6 and run.kind_caps()[2] == 11 and run.kind_caps()[3] == 3,
		"Quiver and field bloom neutrals")
	# 重抽
	run.start(5)
	run.apply_card("reroll")
	_clear_level(run)
	_check(run.rerolls_left == 1 and run.reroll() and run.rerolls_left == 0
		and not run.reroll() and run.offers.size() == 3, "Reroll once per reward")

func _setup_run(cards: Array, kinds_weights: Array) -> Run:
	var run := Run.new()
	run.start(11)
	run.debug_set_build([1, 1, 1], cards, kinds_weights)
	return run

func _test_abilities() -> void:
	# 跳爆：範圍減半＋隨機引爆 2 顆
	var run := _setup_run(["jump_blast"], [6, 0, 1, 0, 0])
	run.field.active.assign([
		_balloon(1, 2, Vector2(400, 365)), _balloon(2, 0, Vector2(520, 300)),
		_balloon(3, 0, Vector2(900, 300)), _balloon(4, 0, Vector2(950, 430)),
		_balloon(5, 0, Vector2(1000, 365))])
	_shoot(run)
	_check(run.field.active.size() == 2, "Jump blast: small radius plus 2 random detonations")
	# 火區：爆炸後火區燒破進入的球給 0.5
	run = _setup_run(["fire_zone"], [6, 0, 1, 0, 0])
	run.field.active.assign([_balloon(1, 2, Vector2(400, 365))])
	run.fire()
	for frame in 200:
		run.tick(1.0 / 60.0)
		if not run.fire_zones.is_empty():
			break
	_check(run.fire_zones.size() == 1, "Fire zone created on explosion")
	run.field.active.append(_balloon(9, 0, Vector2(430, 365)))
	var before := run.live_score()
	run.tick(1.0 / 60.0)
	_check(run.live_score() == before + 7, "Fire zone burns for 0.7 points")
	# 火區在箭結算後燒破達標也要過關（防軟鎖）
	run = _setup_run(["fire_zone"], [6, 0, 1, 0, 0])
	run.score = Rules.GOALS[0] - 7
	run.quiver.fill(-1)
	run.fire_zones.append({"pos": Vector2(400, 365), "ttl": 3.0, "shot": Shot.new(-1, Vector2.ZERO)})
	run.field.active.assign([_balloon(9, 0, Vector2(430, 365))])
	run.tick(1.0 / 60.0)
	_check(run.phase == Run.Phase.REWARD, "Fire zone reaching goal after arrows settle clears level")
	run = _setup_run(["fire_zone"], [6, 0, 1, 0, 0])
	run.field.active.assign([_balloon(1, 2, Vector2(400, 365))])
	run.fire()
	for frame in 200:
		run.tick(1.0 / 60.0)
		if not run.fire_zones.is_empty():
			break
	run.field.active.append(_balloon(9, 0, Vector2(430, 365)))
	for frame in 600:
		run.tick(1.0 / 60.0)
		if run.shots.is_empty():
			break
	# 磁吸引爆：範圍外最近 2 顆被吸進中心不破
	run = _setup_run(["magnet_blast"], [6, 0, 1, 0, 0])
	var far_a := _balloon(2, 0, Vector2(700, 250))
	var far_b := _balloon(3, 0, Vector2(760, 480))
	run.field.active.assign([_balloon(1, 2, Vector2(400, 365)), far_a, far_b])
	_shoot(run)
	_check(run.field.active.size() == 2 and far_a.pos.x < 600.0 and far_b.pos.x < 620.0,
		"Magnet pulls nearest 2 outside blast toward center")
	# 核爆：每關第一顆範圍 x2.2
	run = _setup_run(["nuclear"], [6, 0, 1, 0, 0])
	run.field.active.assign([
		_balloon(1, 2, Vector2(400, 365)), _balloon(2, 0, Vector2(750, 365)),
		_balloon(3, 2, Vector2(500, 200)), _balloon(4, 0, Vector2(800, 200))])
	_shoot(run, 365.0)
	_check(run.field.active.size() == 1 and run.nuclear_count == 1,
		"Nuclear first blast x2.2 radius, rest x1.15")
	# 不穩定火藥：爆裂球 0 分
	run = _setup_run(["unstable"], [6, 0, 1, 0, 0])
	run.field.active.assign([_balloon(1, 2, Vector2(400, 365)),
		_balloon(2, 0, Vector2(450, 365))])
	_shoot(run)
	_check(run.last_shot == 18, "Unstable: blast 8, victim 10")
	# 標記連鎖：射破標記連鎖另一顆標記
	run = _setup_run(["mark_chain"], [6, 0, 0, 1, 0])
	run.field.active.assign([_balloon(1, 3, Vector2(400, 365)),
		_balloon(2, 3, Vector2(900, 250)), _balloon(3, 3, Vector2(950, 480))])
	_shoot(run)
	_check(run.field.active.size() == 1 and run.last_shot == 15 + 8 + 5,
		"Mark chain pops one other marked balloon with bonus")
	# 餘標：下一箭前 2 顆吃 +0.3
	run = _setup_run(["residual_mark"], [6, 0, 0, 1, 0])
	run.field.active.assign([_balloon(1, 3, Vector2(400, 365)),
		_balloon(9, 0, Vector2(1000, 200))])
	_shoot(run)
	run.field.active.assign([_balloon(2, 0, Vector2(400, 365)),
		_balloon(3, 0, Vector2(500, 365)), _balloon(4, 0, Vector2(600, 365)),
		_balloon(9, 0, Vector2(1000, 200))])
	_shoot(run)
	_check(run.last_shot == 40, "Residual mark covers next arrow first 2")
	# 密度獎勵：同箭 6 顆每顆 +0.2
	run = _setup_run(["density_reward"], [6, 0, 0, 1, 0])
	var line: Array[Dictionary] = []
	for i in 6:
		line.append(_balloon(i + 1, 0, Vector2(360 + i * 110, 365)))
	run.field.active.assign(line)
	_shoot(run)
	_check(run.last_shot == 60 + 12, "Density reward at 6 hits")
	# 獵手節奏：2 秒內第二箭標記加成翻倍
	run = _setup_run(["hunter_rhythm"], [6, 0, 0, 1, 0])
	run.field.active.assign([_balloon(1, 0, Vector2(300, 571))])
	run.archer_y = 571.0
	run.fire()
	run.tick(1.0)
	run.archer_y = 365.0
	run.field.active.assign([_balloon(2, 3, Vector2(400, 365)),
		_balloon(3, 0, Vector2(520, 365))])
	_check(run.fire(), "Hunter second arrow fires within window")
	for frame in 600:
		run.tick(1.0 / 60.0)
		if run.shots.is_empty():
			break
	_check(run.last_shot == 15 + 10 + 10, "Hunter rhythm doubles mark bonus")
	# 乘法標記：後續每顆 x1.15 疊乘
	run = _setup_run(["mult_mark"], [6, 0, 0, 1, 0])
	run.field.active.assign([_balloon(1, 3, Vector2(360, 365)),
		_balloon(2, 0, Vector2(470, 365)), _balloon(3, 0, Vector2(580, 365)),
		_balloon(4, 0, Vector2(690, 365))])
	_shoot(run)
	# 15 + (10+3) + (10+7) + (10+13)
	_check(run.last_shot == 68, "Multiplicative mark compounds x1.32")
	# 專注獵手：標記 x2、普通 -0.3
	run = _setup_run(["focused_hunter"], [6, 0, 0, 1, 0])
	run.field.active.assign([_balloon(1, 3, Vector2(400, 365)),
		_balloon(2, 0, Vector2(520, 365))])
	_shoot(run)
	_check(run.last_shot == 30 + 8 + 5, "Focused hunter doubles marked, normal -0.2")
	# 巨箭變大：射破巨箭球判定變寬，只影響這一箭
	run = _setup_run([], [6, 0, 0, 0, 1])
	run.field.active.assign([_balloon(1, 4, Vector2(400, 365)),
		_balloon(2, 0, Vector2(700, 365 + 26 + 18))])
	run.fire()
	var saw_grow := false
	for frame in 600:
		run.tick(1.0 / 60.0)
		for shot in run.shots:
			saw_grow = saw_grow or shot.grow_level > 0
		if run.shots.is_empty():
			break
	_check(saw_grow and run.last_shot == 10 + 10, "Giant balloon grows arrow, widened hit connects")
	# 變大上限 2 次；連環變大上限 +2 且第二次起 +0.5
	run = _setup_run(["chain_grow"], [6, 0, 0, 0, 1])
	run.field.active.assign([_balloon(1, 4, Vector2(360, 365)), _balloon(2, 4, Vector2(520, 365)),
		_balloon(3, 4, Vector2(680, 365))])
	_shoot(run)
	_check(run.last_shot == 30 + 6, "Chain grow bonus from second grow")
	# 天穹巨箭：第一支箭射出即變大 2 次
	run = _setup_run(["sky_giant"], [6, 0, 0, 0, 1])
	run.fire()
	_check(run.shots[0].grow_level == 3, "Sky giant first arrow starts grown")
	for frame in 600:
		run.tick(1.0 / 60.0)
		if run.shots.is_empty():
			break
	# 沉重巨箭：巨箭上限 +1、箭速 -10%
	run = _setup_run(["heavy_giant"], [6, 0, 0, 0, 1])
	_check(run.kind_caps()[4] == 4, "Heavy giant raises giant cap by 1")
	run.fire()
	_check(is_equal_approx(run.shots[0].velocity.length(), Rules.SPEED * 0.9),
		"Heavy giant slows arrow")
	for frame in 900:
		run.tick(1.0 / 60.0)
		if run.shots.is_empty():
			break
	# 生成加權：最後 4 道巨箭權重 x0.2，前 12 道正常
	run = _setup_run([], [6, 0, 0, 0, 1])
	run.field.active.clear()
	var w_front: float = run.field.effective_weights(0)[4]
	var w_back: float = run.field.effective_weights(15)[4]
	_check(is_equal_approx(w_back, w_front * 0.2), "Giant spawn weighted down in last 4 lanes")
	# 連鎖獎勵：兩層連鎖 +0.4
	run = _setup_run(["chain_reward"], [6, 0, 1, 0, 0])
	run.field.active.assign([_balloon(1, 2, Vector2(360, 365)),
		_balloon(2, 2, Vector2(470, 365)), _balloon(3, 0, Vector2(580, 365))])
	_shoot(run)
	_check(run.last_shot == 26 + 10, "Chain reward per extra layer")
	# 穩手/慢球場/風勢護符/餘分結轉
	run = _setup_run(["steady_hand", "slow_field", "wind_charm", "carryover"],
		[6, 0, 0, 0, 0])
	run.fire()
	_check(run.shots[0].margin == 6.0, "Steady hand widens hit margin")
	for frame in 600:
		run.tick(1.0 / 60.0)
		if run.shots.is_empty():
			break
	_check(run.field.speed_factor == 0.9, "Slow field reduces balloon speed")
	run.score = Rules.GOALS[0] + 100
	run.goal_time = 10.0
	_check(is_equal_approx(run.current_wind_gain(), 12.0), "Wind charm +20% gain")
	run.quiver.fill(-1)
	run._finish_volley()
	_check(run.carry_pending == 30, "Carryover keeps 30% of excess")
	run.choose(0)
	_check(run.score == 30, "Carryover applies to next level")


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
