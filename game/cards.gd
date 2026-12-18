extends RefCounted
## 混合卡池：氣球卡（可重複、上限 5 次、遞減）＋能力卡（綁流派、前提鎖、每張一次）
## ＋中立卡 8 張。設計見 docs/CARD_POOL_DESIGN.md；target 為設計強度係數。

const ARCH_NAMES := ["爆破", "標記", "巨箭"]
const ARCH_KINDS := [2, 3, 4] # 流派對應氣球種類
const ARCH_COLORS := [Color("#fa886f"), Color("#cbb0eb"), Color("#35c4e8")]
const NEUTRAL_COLOR := Color("#f5c56c")
const RARITY_NAMES := {
	"balloon": "氣球", "normal": "普通", "synergy": "連動",
	"rare": "稀有", "cost": "代價", "neutral": "中立",
}
const MAX_BALLOON_PICKS := 5
# 氣球卡每次選取增加的生成權重（普通球權重 6，首選佔比約 1/7 ≈ 14%，之後遞減）
const BALLOON_WEIGHT_STEPS := [1.0, 0.7, 0.5, 0.35, 0.25]

const CARDS := [
	# --- 氣球卡 ---
	{"id": "balloon_blast", "name": "爆裂球", "arch": 0, "rarity": "balloon", "target": 1.18,
		"desc": "爆裂球出現率提高、場上上限 +1（目前 %d→%d）；每顆 8 分，射破時炸開半徑 118px 內的氣球"},
	{"id": "balloon_mark", "name": "標記球", "arch": 1, "rarity": "balloon", "target": 1.18,
		"desc": "標記球出現率提高、場上上限 +1（目前 %d→%d）；每顆 15 分，同一箭後續破球多 5 分"},
	{"id": "balloon_wind", "name": "巨箭球", "arch": 2, "rarity": "balloon", "target": 1.18,
		"desc": "巨箭球出現率提高、場上上限 +1（目前 %d→%d）；每顆 10 分，射破時這一箭立刻變大（判定變寬）"},
	# --- 爆破流 ---
	{"id": "jump_blast", "name": "跳爆", "arch": 0, "rarity": "normal", "target": 1.08,
		"desc": "爆炸範圍縮小（118→95px），爆炸時隨機再引爆場上 2 顆球"},
	{"id": "fire_zone", "name": "火區", "arch": 0, "rarity": "normal", "target": 1.07,
		"desc": "爆炸留下半徑 120px 火區 3 秒，燒破的球給 7 分"},
	{"id": "magnet_blast", "name": "磁吸引爆", "arch": 0, "rarity": "synergy", "target": 1.04,
		"desc": "爆炸時把範圍外最近 2 顆球吸進中心，鋪下一爆"},
	{"id": "chain_reward", "name": "連鎖獎勵", "arch": 0, "rarity": "synergy", "target": 1.04,
		"desc": "同一次連鎖每多一層，整箭多 10 分"},
	{"id": "nuclear", "name": "核爆", "arch": 0, "rarity": "rare", "target": 1.17,
		"desc": "每關第一顆爆裂球爆炸範圍 ×2.2，其餘 ×1.15"},
	{"id": "unstable", "name": "不穩定火藥", "arch": 0, "rarity": "cost", "target": 1.06,
		"desc": "爆裂球出現率 ×3、場上上限 +3（目前 %d→%d）"},
	# --- 標記流 ---
	{"id": "mark_chain", "name": "標記連鎖", "arch": 1, "rarity": "normal", "target": 1.08,
		"desc": "標記球被射破時，連鎖命中場上另一顆標記球（每箭 1 次）"},
	{"id": "residual_mark", "name": "餘標", "arch": 1, "rarity": "normal", "target": 1.07,
		"desc": "標記加成跨箭保留：下一箭前 2 顆也多 5 分"},
	{"id": "density_reward", "name": "密度獎勵", "arch": 1, "rarity": "synergy", "target": 1.03,
		"desc": "同一箭破 6 顆以上時，每顆額外多 2 分"},
	{"id": "hunter_rhythm", "name": "獵手節奏", "arch": 1, "rarity": "synergy", "target": 1.04,
		"desc": "2 秒內連射第二箭，該箭標記加成翻倍（+10）"},
	{"id": "mult_mark", "name": "乘法標記", "arch": 1, "rarity": "rare", "target": 1.16,
		"desc": "標記後續加成改為每顆 ×1.32 疊乘（取代 +5）"},
	{"id": "focused_hunter", "name": "專注獵手", "arch": 1, "rarity": "cost", "target": 1.09,
		"desc": "標記球分數 ×2，但普通球少 2 分（最低 5）"},
	# --- 巨箭流（引擎：判定寬度成長，變大只影響當下這一箭） ---
	{"id": "giant_blade", "name": "巨刃", "arch": 2, "rarity": "normal", "target": 1.08,
		"desc": "箭變大時判定寬度額外 +25%"},
	{"id": "grow_shock", "name": "變大震盪", "arch": 2, "rarity": "normal", "target": 1.07,
		"desc": "箭變大瞬間震破周圍 110px 內的球（每顆 7 分）"},
	{"id": "giant_reward", "name": "巨箭獎勵", "arch": 2, "rarity": "synergy", "target": 1.04,
		"desc": "變大後的箭每破一顆球多 1 分"},
	{"id": "chain_grow", "name": "連環變大", "arch": 2, "rarity": "synergy", "target": 1.04,
		"desc": "每箭變大上限 +1 次，第二次起每次變大多 3 分"},
	{"id": "sky_giant", "name": "天穹巨箭", "arch": 2, "rarity": "rare", "target": 1.17,
		"desc": "每關第一支箭一射出就變大 3 次，變大次數不限"},
	{"id": "heavy_giant", "name": "沉重巨箭", "arch": 2, "rarity": "cost", "target": 1.10,
		"desc": "巨箭球出現率 ×1.5、場上上限 +1（目前 %d→%d）、變大判定 +8px，但箭速 -10%"},
	# --- 中立卡 ---
	{"id": "quiver_up", "name": "箭袋擴充", "arch": -1, "rarity": "neutral", "target": 1.06,
		"desc": "每關箭數 +1（5→6）"},
	{"id": "field_bloom", "name": "球場豐盈", "arch": -1, "rarity": "neutral", "target": 1.04,
		"desc": "爆裂球、標記球、巨箭球出現率提高、場上上限各 +1"},
	{"id": "reroll", "name": "重抽", "arch": -1, "rarity": "neutral", "target": 1.04,
		"desc": "每次三選一可重抽一次"},
	{"id": "gold_bag", "name": "金球袋", "arch": -1, "rarity": "neutral", "target": 1.05,
		"desc": "金球以低出現率加入球池（每顆 30 分，場上上限 2 顆）"},
	{"id": "wind_charm", "name": "風勢護符", "arch": -1, "rarity": "neutral", "target": 1.05,
		"desc": "風勢累積速度 +20%"},
	{"id": "steady_hand", "name": "穩手", "arch": -1, "rarity": "neutral", "target": 1.05,
		"desc": "箭判定寬度 +6px"},
	{"id": "slow_field", "name": "慢球場", "arch": -1, "rarity": "neutral", "target": 1.04,
		"desc": "全場氣球上升速度 -10%"},
	{"id": "carryover", "name": "餘分結轉", "arch": -1, "rarity": "neutral", "target": 1.06,
		"desc": "過關超出門檻分數的 30% 結轉下一關"},
]

## 卡片說明（上限數字依目前 build 動態填入，明示不隱藏）。
## caps 為目前每種球場上上限；尚未擁有的上限加成卡顯示「目前 X→Y」。
static func desc_of(card: Dictionary, caps: Array, owned: Dictionary) -> String:
	var desc: String = card.desc
	if not desc.contains("%d"):
		return desc
	# 文案中的一般 %（如箭速 -10%）需跳脫，避免被 % 格式化誤判
	desc = desc.replace("%", "%%").replace("%%d", "%d")
	var kind: int = ARCH_KINDS[card.arch]
	var gain := 3 if card.id == "unstable" else 1
	if owned.has(card.id):
		return desc % [caps[kind] - gain, caps[kind]]
	return desc % [caps[kind], caps[kind] + gain]

static func by_id(id: String) -> Dictionary:
	for card in CARDS:
		if card.id == id:
			return card
	return {}

static func color_of(card: Dictionary) -> Color:
	return ARCH_COLORS[card.arch] if card.arch >= 0 else NEUTRAL_COLOR

static func eligible(picks: Array, owned: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for card in CARDS:
		match card.rarity:
			"balloon":
				if picks[card.arch] < MAX_BALLOON_PICKS:
					result.append(card)
			"neutral":
				if not owned.has(card.id):
					result.append(card)
			_: # 能力卡：前提鎖——選過該流派氣球卡才進池
				if picks[card.arch] >= 1 and not owned.has(card.id):
					result.append(card)
	return result

static func weight_of(card: Dictionary, picks: Array, level: int) -> float:
	var weight: float
	match card.rarity:
		"balloon": weight = 10.0
		"rare": weight = 4.0
		"neutral": weight = 2.0
		_: weight = 8.0
	if card.rarity in ["normal", "synergy", "rare", "cost"]:
		# 前期能力卡權重減半、後期加倍
		if level <= 3:
			weight *= 0.5
		elif level >= 8:
			weight *= 2.0
	# 權重傾斜：已投資流派 ×(1 + 0.5 × 該流派選取數)
	if card.arch >= 0 and picks[card.arch] > 0:
		weight *= 1.0 + 0.5 * picks[card.arch]
	return weight

## 抽三張：保底至少 1 張已投資流派＋至少 1 張其他來源；
## guarantee_rare（風勢額外三選一）時至少 1 張稀有。順序洗牌，保底位置不可預測。
static func draw_offers(rng: RandomNumberGenerator, picks: Array, owned: Dictionary,
		level: int, guarantee_rare: bool) -> Array[String]:
	var pool := eligible(picks, owned)
	var invested_archs: Array[int] = []
	for arch in 3:
		if picks[arch] > 0:
			invested_archs.append(arch)
	var chosen: Array[Dictionary] = []
	if guarantee_rare:
		var rares := pool.filter(func(c: Dictionary) -> bool: return c.rarity == "rare")
		if not rares.is_empty():
			chosen.append(_weighted_pick(rng, rares, picks, level))
	if chosen.is_empty() and not invested_archs.is_empty():
		var invested := pool.filter(func(c: Dictionary) -> bool:
			return c.arch in invested_archs)
		if not invested.is_empty():
			chosen.append(_weighted_pick(rng, invested, picks, level))
	if chosen.size() < 3:
		# 其他來源：非已投資流派的卡（含中立）
		var others := pool.filter(func(c: Dictionary) -> bool:
			return not chosen.has(c) and c.arch not in invested_archs)
		if not others.is_empty() and not invested_archs.is_empty():
			chosen.append(_weighted_pick(rng, others, picks, level))
	while chosen.size() < 3:
		var rest := pool.filter(func(c: Dictionary) -> bool: return not chosen.has(c))
		if rest.is_empty():
			break
		chosen.append(_weighted_pick(rng, rest, picks, level))
	# 洗牌（Fisher-Yates，用同一 rng 保持可重現）
	for i in range(chosen.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Dictionary = chosen[i]
		chosen[i] = chosen[j]
		chosen[j] = tmp
	var ids: Array[String] = []
	for card in chosen:
		ids.append(card.id)
	return ids

static func _weighted_pick(rng: RandomNumberGenerator, pool: Array,
		picks: Array, level: int) -> Dictionary:
	var total := 0.0
	for card in pool:
		total += weight_of(card, picks, level)
	var roll := rng.randf() * total
	for card in pool:
		roll -= weight_of(card, picks, level)
		if roll <= 0.0:
			return card
	return pool.back()
