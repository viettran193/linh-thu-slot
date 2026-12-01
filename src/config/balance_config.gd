extends RefCounted

# Gameplay data only. The renderer maps identity to geometry separately.
const SYMBOLS := ["dragon", "turtle", "phoenix", "qilin", "orb"]
const WILD_SYMBOL := "orb"
const WILD_RATE := 0.02
const BEAST_KEYS := ["dragon", "turtle", "phoenix", "qilin"]
const ZODIAC_NAMES := {"dragon": "Tỵ", "turtle": "Sửu", "phoenix": "Dậu", "qilin": "Mùi"}
const PURE_FORM_IDS := {
	"dragon": "thanh_long_3",
	"turtle": "huyen_vu_3",
	"phoenix": "chu_tuoc_3",
	"qilin": "ky_lan_3",
}
const ANCIENT := "thai_co_than_thu"
const FORMS := {
	"giao_long_vuong": {"name": "Giao Long Vương", "mask": 3, "hp": 62.0, "atk": 17.0, "skill": "Đấu sĩ với máu và công cao."},
	"hoa_long_phung": {"name": "Hỏa Long Phụng", "mask": 5, "hp": 15.0, "atk": 20.0, "skill": "Đòn đánh nổ thêm 40% công và gây thiêu đốt."},
	"thanh_long": {"name": "Thánh Long", "mask": 9, "hp": 34.0, "atk": 11.0, "skill": "Hút 35% sát thương đòn đánh. Mỗi đòn tăng 10% công gốc cho đòn sau."},
	"huyen_hoa_quy": {"name": "Huyền Hỏa Quy", "mask": 6, "hp": 49.0, "atk": 9.0, "skill": "Phản 35% sát thương thực nhận và thiêu đốt kẻ tấn công."},
	"bat_tu_quy": {"name": "Bất Tử Quy", "mask": 10, "hp": 75.0, "atk": 4.0, "skill": "Mỗi đòn đánh hồi 20 HP và tạo khiên cho đồng đội còn sống."},
	"niet_ban_phung": {"name": "Niết Bàn Phụng", "mask": 12, "hp": 28.0, "atk": 12.0, "skill": "Tái sinh một lần mỗi trận với 55% HP và nổ sát thương lên mọi địch."},
	ANCIENT: {"name": "Thái Cổ Thần Thú", "mask": 15, "hp": 530.0, "atk": 185.0, "skill": "Sức mạnh của đủ bốn hệ. Mỗi đòn đánh hồi 30 HP cho cả đội."},
}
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
const WAVE_BASE := [
	{"name": "Tiểu Yêu", "sprite": "tieu_yeu", "hp": 55.0, "atk": 5.0, "affix": "", "tint": "ffffff", "scale": 1.0},
	{"name": "Tiểu Yêu Tinh Anh", "sprite": "tieu_yeu", "hp": 95.0, "atk": 8.0, "affix": "quick", "tint": "f6b4b4", "scale": 1.08},
	{"name": "Hồ Ly Trẻ", "sprite": "ho_ly", "hp": 140.0, "atk": 10.0, "affix": "", "tint": "e7fcff", "scale": 1.16},
	{"name": "Hồ Ly Đỏ", "sprite": "ho_ly", "hp": 185.0, "atk": 12.0, "affix": "quick", "tint": "f3ba98", "scale": 1.0},
	{"name": "Tiểu Yêu Cuồng", "sprite": "tieu_yeu", "hp": 220.0, "atk": 15.0, "affix": "frenzy", "tint": "d7a7fa", "scale": 1.08},
	{"name": "Hồ Vệ", "sprite": "ho_ly", "hp": 275.0, "atk": 18.0, "affix": "armor", "tint": "c1ebcf", "scale": 1.16},
	{"name": "Cửu Vĩ Hồ Ly", "sprite": "ho_ly", "hp": 350.0, "atk": 23.0, "affix": "burst", "tint": "ff9fbe", "scale": 1.65},
	{"name": "Hồ Ly Tinh Anh", "sprite": "ho_ly", "hp": 330.0, "atk": 22.0, "affix": "quick", "tint": "dfbcfc", "scale": 1.08},
	{"name": "Thạch Tinh", "sprite": "thach_tinh", "hp": 480.0, "atk": 25.0, "affix": "", "tint": "eee5d6", "scale": 1.16},
	{"name": "Thạch Tinh Giáp Đá", "sprite": "thach_tinh", "hp": 580.0, "atk": 29.0, "affix": "armor", "tint": "96dbb9", "scale": 1.0},
	{"name": "Hồ Ly Ngọc", "sprite": "ho_ly", "hp": 610.0, "atk": 31.0, "affix": "burst", "tint": "9af4dd", "scale": 1.08},
	{"name": "Thạch Vệ", "sprite": "thach_tinh", "hp": 820.0, "atk": 34.0, "affix": "armor", "tint": "d5c7ff", "scale": 1.16},
	{"name": "Thạch Tướng", "sprite": "thach_tinh", "hp": 980.0, "atk": 39.0, "affix": "frenzy", "tint": "ff9fa5", "scale": 1.0},
	{"name": "Thạch Tinh Vương", "sprite": "thach_tinh", "hp": 1350.0, "atk": 44.0, "affix": "ward", "tint": "a1ffc7", "scale": 1.65},
	{"name": "Tiểu Yêu Ma Hóa", "sprite": "tieu_yeu", "hp": 1150.0, "atk": 50.0, "affix": "quick", "tint": "cd96ed", "scale": 1.16},
	{"name": "Hồ Ly Hắc Ám", "sprite": "ho_ly", "hp": 1400.0, "atk": 55.0, "affix": "burst", "tint": "ba99dd", "scale": 1.0},
	{"name": "Thạch Tinh Tà Ngọc", "sprite": "thach_tinh", "hp": 1750.0, "atk": 62.0, "affix": "armor", "tint": "7be1b0", "scale": 1.08},
	{"name": "Niên Ảnh", "sprite": "nien_thu", "hp": 2000.0, "atk": 66.0, "affix": "cleave", "tint": "d19ab8", "scale": 1.16},
	{"name": "Huyết Hồ", "sprite": "ho_ly", "hp": 2200.0, "atk": 74.0, "affix": "frenzy", "tint": "ff8092", "scale": 1.0},
	{"name": "Thạch Ma", "sprite": "thach_tinh", "hp": 2600.0, "atk": 80.0, "affix": "ward", "tint": "ae83d7", "scale": 1.08},
	{"name": "Niên Thú", "sprite": "nien_thu", "hp": 3800.0, "atk": 90.0, "affix": "roar", "tint": "ffafa4", "scale": 2.15},
]
# Wave, HP multiplier and ATK multiplier at each chapter boundary.
const WAVE_ANCHORS := [
	[1, 1.0, 1.0], [7, 1.20, 1.14], [14, 2.10, 1.90], [21, 1.60, 1.38],
]
static var WAVES: Array[Dictionary] = _scale_waves()
const PLAYER_HP := 160.0
const BLESSING_GROWTH := 0.15
const FORMATION_MAIN := 1.5
const FORMATION_DIAGONAL := 1.3
const NHAN_COUNT := 2
const REPAIR_ODDS := [0.0, 0.0, 0.0, 0.0, 0.15, 0.30, 0.50, 0.75, 1.0]
const BURN_TICKS := 3
const PHOENIX_BURN := 4.0
const QILIN_HEAL := 15.0
const FIRE_DRAGON_HIT := 1.4
const FIRE_DRAGON_BURN := 0.35
const HOLY_DRAGON_GROWTH := 0.1
const HOLY_DRAGON_DRAIN := 0.35
const FIRE_TURTLE_REFLECT := 0.35
const FIRE_TURTLE_BURN := 0.30
const IMMORTAL_HEAL := 20.0
const IMMORTAL_SHIELD_MIN := 10.0
const IMMORTAL_SHIELD_ATK := 0.3
const ANCIENT_HEAL := 30.0
const REBIRTH_HP := 0.55
const REBIRTH_BLAST := 2.0
const ATTACK_INTERVAL := 0.8
const BOSS_ROAR_EVERY := 3
const BOSS_ROAR_CHARGE := 0.32
const BOSS_ROAR_FACTOR := 0.6
# Lower rank is targeted first. Screen coordinates belong to the view.
const TARGET_RANK_BY_SLOT := [1, 0, 2, 3, 4]
const START_GOLD := 30
const SPIN_COST := 10
const WAVE_GOLD := [18, 18, 20, 18, 18, 18, 24, 18, 18, 20, 20, 20, 20, 26, 20, 20, 20, 22, 22, 22, 30]
const CLEAN_WAVE_GOLD := 2
const BOARD_SIZE := 5
const BENCH_SIZE := 4
const COPIES_PER_TIER := 3
const SELL_GOLD := [3, 6, 12]
const FUSION_SELL := 18
const OVERFLOW_GOLD := 1
const LEVEL_EXP := [0, 6, 14, 26, 40, 62, 82]
const TWO_STAR_ODDS := [0, 10, 20, 30, 40, 48, 55]
const THREE_STAR_ODDS := [0, 0, 0, 0, 0, 5, 10]
const SLOT_LEVEL := [1, 1, 3, 1, 5]
const INTEREST_STEP := 10
const INTEREST_CAP := 5
const ARMOR_RATE := 0.15
const WARD_RATE := 0.05
const WARD_PERIOD := 4
const BURST_PERIOD := 3
const BURST_FACTOR := 1.6
const FAST_INTERVAL := 0.75
const ENRAGE_THRESHOLD := 0.4
const ENRAGE_FACTOR := 1.3
const JADE_FACTOR := 1.10
const BOSS_HEAL := 0.25
const CAM_LO_HEAL := 0.07
const BLESSING_GOLD := 1
const EXP_COST := 10
const BUY_EXP := 4
const SPIN_EXP := 1
const CLEAR_EXP := 2
const WILD_ODDS := [0.0, 0.01, 0.02, 0.03, 0.04, 0.05]
const WILD_HP := [0.0, 0.01, 0.02, 0.03, 0.04, 0.05]
const SHIELD_RATE := 0.15
const SHIELD_CAP := 35.0
const BURN_MULT := 1.25
const FUSION_HP_INHERIT := 0.72
const FUSION_ATK_INHERIT := 0.62
const MAX_WILD_LEVEL := 5
const WIPE_COST := 50.0
const TIER_FACTORS := [0.90, 1.8, 3.2]
const SPIN_SECONDS := 0.65
const HIGHLIGHT_SECONDS := 0.5
const TRANSITION_SECONDS := 0.9
const RELIC_REWARD_WAVES := [3, 7, 11, 14, 18]
const MAX_RELICS := 5
const TRAN_DO := "tran_do"
const AN_HOA := "an_hoa"
const LINH_DAN := "linh_dan"
const CAM_LO := "cam_lo"
const NGOC_CONG := "ngoc_cong"
const RELICS := {
	CAM_LO: {"name": "Cam Lộ Bình", "effect": "Hồi 7% HP tối đa của người chơi.", "timing": "Sau mỗi lần thắng màn khi đang sở hữu."},
	NGOC_CONG: {"name": "Ngọc Công", "effect": "Cả đội tăng 10% sát thương đòn đánh.", "timing": "Mỗi đòn đánh khi giao chiến."},
	TRAN_DO: {
		"name": "Trận Đồ",
		"effect": "Thêm 1 bản sao cho đường thắng đầu tiên mỗi màn. Nhân cho tổng cộng 3 bản sao.",
		"timing": "Đã dùng thì thử lại cùng màn không nạp lại.",
	},
	AN_HOA: {
		"name": "Ấn Hỏa",
		"effect": "+25% sát thương mỗi nhịp đốt của Chu Tước, Hỏa Long Phụng và Huyền Hỏa Quy.",
		"timing": "Kích hoạt mỗi khi áp dụng thiêu đốt trong giao chiến.",
	},
	LINH_DAN: {
		"name": "Linh Đan",
		"effect": "Mỗi linh thú nhận khiên bằng 15% HP tối đa, tối đa 35 điểm. Dùng khiên mạnh hơn nếu có Bất Tử Quy.",
		"timing": "Kích hoạt khi xuất trận, kể cả lúc thử lại.",
	},
}

static func _scale_waves() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var segment := 0
	for index in WAVE_BASE.size():
		var wave := index + 1
		if wave > WAVE_ANCHORS[segment + 1][0]:
			segment += 1
		var start: Array = WAVE_ANCHORS[segment]
		var end: Array = WAVE_ANCHORS[segment + 1]
		var progress := inverse_lerp(float(start[0]), float(end[0]), float(wave))
		var entry: Dictionary = WAVE_BASE[index].duplicate()
		entry.hp = roundf(entry.hp * start[1] * pow(end[1] / start[1], progress))
		entry.atk = roundf(entry.atk * start[2] * pow(end[2] / start[2], progress))
		result.append(entry)
	return result

static func unit_name(kind: String, stars: int = 3) -> String:
	if stars == 1 and ZODIAC_NAMES.has(kind):
		return ZODIAC_NAMES[kind]
	return BEASTS[kind].name if BEASTS.has(kind) else FORMS[kind].name

static func element_mask(kind: String) -> int:
	var index := BEAST_KEYS.find(kind)
	return (1 << index) if index >= 0 else int(FORMS[kind].mask)

static func fusion_name(mask: int) -> String:
	for form in FORMS:
		if FORMS[form].mask == mask:
			return form
	return ""
