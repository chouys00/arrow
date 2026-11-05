extends RefCounted

const TOTALS := [12, 14, 16]
const CAPS := [4, 5, 6]
const GOALS := [30, 55, 80]
const ARROWS := 5
const SPEED := 1100.0
const MOVE_SPEED := 340.0
const BALLOON_NAMES := ["普通球", "金球", "爆裂球", "標記球"]
const BALLOON_POINTS := [10, 20, 10, 10]
const BALLOON_WEIGHTS := [6, 3, 2, 2]
const BALLOON_COLORS := [Color("#73c5bc"), Color("#f5c56c"), Color("#fa886f"), Color("#cbb0eb")]
const ARROW_NAMES := ["普通箭", "穿透箭", "爆裂箭"]
const RUNE_NAMES := ["鍍金符文", "連鎖符文"]
const RUNE_TEXT := ["每顆金球額外 +5 分", "單箭射破至少兩顆時 +10 分"]
const ARCHER_X := 118.0
const FIELD := Rect2(38, 128, 1204, 474)
const MARK_BONUS := 5
const GOLD_BONUS := 5
const CHAIN_BONUS := 10
const BALLOON_BLAST := 148.0
const ARROW_BLAST := 180.0
const PIERCE_HITS := 3
