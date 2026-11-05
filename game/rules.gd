extends RefCounted

const TOTALS := [12, 14, 16]
const CAPS := [4, 5, 6]
const GOALS := [30, 55, 80]
const ARROWS := 5
const SPEED := 520.0
const MOVE_SPEED := 340.0
const BALLOON_NAMES := ["普通球", "金球", "爆裂球", "標記球"]
const BALLOON_POINTS := [10, 20, 10, 20]
const BALLOON_WEIGHTS := [6, 0, 0, 0]
const BALLOON_COLORS := [Color("#73c5bc"), Color("#f5c56c"), Color("#fa886f"), Color("#cbb0eb")]
const RUNE_NAMES := ["鍍金符文", "連鎖符文", "穿透符文"]
const RUNE_TEXT := ["這支箭每射破一顆金球多 5 分", "這支箭射破至少兩顆球時多 10 分", "這支箭可穿透，最多射破三顆球"]
const ARCHER_X := 118.0
const FIELD := Rect2(38, 128, 1204, 474)
const MARK_BONUS := 5
const GOLD_BONUS := 5
const CHAIN_BONUS := 10
const BALLOON_BLAST := 225.0
const PIERCE_HITS := 3
