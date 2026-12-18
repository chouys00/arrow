extends RefCounted

const TOTALS := [48, 56, 64, 64, 64, 64, 64, 64, 64, 64, 64, 64]
const CAPS := [12, 14, 16, 16, 16, 16, 16, 16, 16, 16, 16, 16]
# 分數以十分之一分儲存、顯示時除以 10：普通球 1 分，12 關門檻依每箭期望值 × 約 2.7～2.9 箭校準（含風勢額外三選一）。
const SCORE_SCALE := 10
const GOALS := [120, 160, 210, 220, 230, 250, 260, 270, 290, 310, 320, 330]

const ARROWS := 5
const ARROW_RUNES_ENABLED := false
# 過關三選一已啟用；門檻依基本箭期望值 × build 倍率 × 約 3.2 箭校準。
const BUILD_REWARDS_ENABLED := true
const SPEED := 240.0
const ARROW_LENGTH := 69.0
const ARROW_TAIL := Vector2(-ARROW_LENGTH, 0.0)
const ARROW_SHAFT_WIDTH := 2.5
const ARROW_HEAD_UP := Vector2(-10.0, -4.0)
const ARROW_HEAD_DOWN := Vector2(-10.0, 4.0)
const ARROW_FEATHER_UP := ARROW_TAIL + Vector2(0.0, -4.0)
const ARROW_FEATHER_DOWN := ARROW_TAIL + Vector2(0.0, 4.0)
const ARROW_FEATHER_END := ARROW_TAIL + Vector2(12.0, 0.0)
const ARROW_FEATHER_WIDTH := 2.0
const FIRE_INTERVAL := 1.0
const BALLOON_GROUPS := 4
const MOVE_SPEED := 340.0
const BALLOON_NAMES := ["普通球", "金球", "爆裂球", "標記球", "巨箭球"]
const BALLOON_POINTS := [10, 20, 8, 15, 10]
const BALLOON_WEIGHTS := [6.0, 0.0, 0.0, 0.0, 0.0]
const BALLOON_WEIGHT_STEP := 1
# 1.0 = 出現率只看基礎權重；舊值 0.5 會讓特殊球自行趨近五成。
const BALLOON_REPEAT_FACTOR := 1.0
const BALLOON_COLORS := [Color("#73c5bc"), Color("#f5c56c"), Color("#fa886f"), Color("#cbb0eb"), Color("#35c4e8")]
const RUNE_NAMES := ["鍍金符文", "連鎖符文", "寬刃符文"]
const RUNE_TEXT := ["這支箭每射破一顆金球多 0.5 分", "這支箭射破至少兩顆球時多 1 分", "擦過氣球邊緣也能射破，較容易連中"]
const ARCHER_X := 118.0
const FIELD := Rect2(38, 128, 1204, 474)
const MARK_BONUS := 5
const GOLD_BONUS := 5
const CHAIN_BONUS := 10
const BALLOON_BLAST := 118.0
# 種類速度個性（px/s）：金球慢、標記快。
const BALLOON_SPEEDS := [[48.0, 72.0], [40.0, 56.0], [52.0, 68.0], [64.0, 84.0], [48.0, 64.0]]
# 巨箭：射破巨箭球，當下這一箭立刻變大（判定寬度增加），只影響這一箭，每箭上限 2 次
const GROW_MARGIN := 16.0
const GROW_CAP := 2
const GUST_PER_LEVEL := 1
const GUST_CAP := 2
# 風勢累積條：計時停在達標瞬間（箭照常飛完結算），依「基準時間 - 達標用時」增加，滿 100 額外送一次三選一並歸零。
# 只量時間不量氣球：射破多少、build 多強都不影響風勢。
const WIND_PAR_TIME := 14.0
const WIND_GAIN_PER_SECOND := 2.5
const WIND_GAIN_CAP := 25.0
const WIND_FULL := 100.0

static func wind_gain(clear_time: float) -> float:
	return clampf((WIND_PAR_TIME - clear_time) * WIND_GAIN_PER_SECOND, 0.0, WIND_GAIN_CAP)
const WIDE_HIT_MARGIN := 10.0

static func score_text(value: int) -> String:
	var whole := value / SCORE_SCALE
	var tenth := value % SCORE_SCALE
	return str(whole) if tenth == 0 else "%d.%d" % [whole, tenth]

static func balloon_visible(balloon: Dictionary) -> bool:
	var y: float = balloon.pos.y
	var radius: float = balloon.radius
	return y + radius > FIELD.position.y and y - radius < FIELD.end.y
