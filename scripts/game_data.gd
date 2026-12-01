extends RefCounted

# Gameplay data only. The renderer maps identity to geometry separately.
const SYMBOLS := ["dragon", "turtle", "phoenix", "qilin", "orb"]
const WILD_SYMBOL := "orb"
const WILD_RATE := 0.02
const BEAST_KEYS := ["dragon", "turtle", "phoenix", "qilin"]
const SYMBOL_WEIGHTS := {
	"dragon": 0.25,
	"turtle": 0.25,
	"phoenix": 0.25,
	"qilin": 0.23,
	"orb": 0.02,
}
const LUCK_DEBT_LOSS := 0.2274
const LUCK_DEBT_WIN := 0.7726
const LUCK_DEBT_LIMIT := 3.0
const PITY_MIN_WAVE := 4
const PITY_NO_WIN_WAVES := 3
const BEASTS := {
	"dragon": {"name": "Thanh Long", "hp": 40.0, "atk": 25.0},
	"turtle": {"name": "Huyền Vũ", "hp": 120.0, "atk": 10.0},
	"phoenix": {"name": "Chu Tước", "hp": 50.0, "atk": 15.0},
	"qilin": {"name": "Kỳ Lân", "hp": 60.0, "atk": 10.0},
}
const WAVES := [
	{"name": "Tiểu Yêu", "hp": 100.0, "atk": 8.0},
	{"name": "Hồ Ly", "hp": 260.0, "atk": 20.0},
	{"name": "Thạch Tinh", "hp": 650.0, "atk": 40.0},
	{"name": "Niên Thú", "hp": 1400.0, "atk": 65.0},
]
const PLAYER_HP := 160.0
const ATTACK_INTERVAL := 0.8
# Fixed model positions; the view may lunge without moving these targets.
const FORMATION := [Vector2(290, 288), Vector2(290, 452), Vector2(290, 616), Vector2(100, 370), Vector2(100, 534)]
const ENEMY_POSITION := Vector2(560, 430)
const SPINS_PER_PREP := 3
const WIPE_COST := 50.0
const TIER_FACTORS := [1.0, 1.8, 3.2]
const SPIN_SECONDS := 0.65
const HIGHLIGHT_SECONDS := 0.5
const TRANSITION_SECONDS := 0.9
