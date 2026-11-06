extends RefCounted

const TOTALS := [24, 28, 32, 32, 32, 32]
const CAPS := [12, 14, 16, 16, 16, 16]
const GOALS := [30, 40, 50, 55, 60, 70]

const ARROWS := 5
const ARROW_RUNES_ENABLED := false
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
const BALLOON_POINTS := [10, 20, 10, 20]
const BALLOON_WEIGHTS := [6, 0, 0, 0]
const BALLOON_REPEAT_FACTOR := 0.5
const BALLOON_COLORS := [Color("#73c5bc"), Color("#f5c56c"), Color("#fa886f"), Color("#cbb0eb")]
const RUNE_NAMES := ["鍍金符文", "連鎖符文", "寬刃符文"]
const RUNE_TEXT := ["這支箭每射破一顆金球多 5 分", "這支箭射破至少兩顆球時多 10 分", "擦過氣球邊緣也能射破，較容易連中"]
const ARCHER_X := 118.0
const FIELD := Rect2(38, 128, 1204, 474)
const MARK_BONUS := 5
const GOLD_BONUS := 5
const CHAIN_BONUS := 10
const BALLOON_BLAST := 225.0
const WIDE_HIT_MARGIN := 10.0

static func balloon_visible(balloon: Dictionary) -> bool:
	var y: float = balloon.pos.y
	var radius: float = balloon.radius
	return y + radius > FIELD.position.y and y - radius < FIELD.end.y
