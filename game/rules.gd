extends RefCounted

const TOTALS := [24, 28, 32, 32, 32, 32]
const CAPS := [12, 14, 16, 16, 16, 16]
# 分數以十分之一分儲存、顯示時除以 10：普通球 1 分，門檻 12／14／16／16／17／18 分。
const SCORE_SCALE := 10
const GOALS := [120, 140, 160, 160, 170, 180]

const ARROWS := 5
const ARROW_RUNES_ENABLED := false
# 暫時關閉過關三選一，先校準基本箭；重新啟用時須同步提高 GOALS。
const BUILD_REWARDS_ENABLED := false
const SPEED := 180.0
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
const BALLOON_NAMES := ["普通球", "金球", "爆裂球", "標記球"]
const BALLOON_POINTS := [10, 20, 10, 15]
const BALLOON_WEIGHTS := [6, 0, 0, 0]
const BALLOON_WEIGHT_STEP := 1
# 1.0 = 出現率只看基礎權重；舊值 0.5 會讓特殊球自行趨近五成。
const BALLOON_REPEAT_FACTOR := 1.0
const BALLOON_COLORS := [Color("#73c5bc"), Color("#f5c56c"), Color("#fa886f"), Color("#cbb0eb")]
const RUNE_NAMES := ["鍍金符文", "連鎖符文", "寬刃符文"]
const RUNE_TEXT := ["這支箭每射破一顆金球多 0.5 分", "這支箭射破至少兩顆球時多 1 分", "擦過氣球邊緣也能射破，較容易連中"]
const ARCHER_X := 118.0
const FIELD := Rect2(38, 128, 1204, 474)
const MARK_BONUS := 3
const GOLD_BONUS := 5
const CHAIN_BONUS := 10
const BALLOON_BLAST := 190.0
const WIDE_HIT_MARGIN := 10.0

static func score_text(value: int) -> String:
	var whole := value / SCORE_SCALE
	var tenth := value % SCORE_SCALE
	return str(whole) if tenth == 0 else "%d.%d" % [whole, tenth]

static func balloon_visible(balloon: Dictionary) -> bool:
	var y: float = balloon.pos.y
	var radius: float = balloon.radius
	return y + radius > FIELD.position.y and y - radius < FIELD.end.y
