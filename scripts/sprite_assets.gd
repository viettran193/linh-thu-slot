extends RefCounted

# Presentation-only mapping for the source asset pack.
const PIXEL_FILES := {
	"thanh_long": "symbols_pixel/thanh-long.png",
	"huyen_vu": "symbols_pixel/huyen-vu.png",
	"chu_tuoc": "symbols_pixel/chu-tuoc.png",
	"ky_lan": "symbols_pixel/ky-lan.png",
	"linh_chau": "symbols_pixel/linh-chau.png",
	"tieu_yeu": "monsters_pixel/tieu-yeu.png",
	"ho_ly": "monsters_pixel/ho-ly.png",
	"thach_tinh": "monsters_pixel/thach-tinh.png",
	"nien_thu": "monsters_pixel/nien-thu.png",
	"an_hoa": "relics_pixel/an-hoa.png",
	"tran_do": "relics_pixel/tran-do.png",
	"linh_dan": "relics_pixel/linh-dan.png",
}
const FALLBACK := {
	"thanh_long": "🐉", "huyen_vu": "🐢", "chu_tuoc": "🔥", "ky_lan": "🦄", "linh_chau": "🔮",
	"tieu_yeu": "👺", "ho_ly": "🦊", "thach_tinh": "🪨", "nien_thu": "👹",
	"an_hoa": "🔥", "tran_do": "🌀", "linh_dan": "💊",
}
# Fusions that still use the original source pack.
const PACK_FILES := {
	"giao_long_vuong": "chibi_armored_jade-and-blue_se.png",
	"hoa_long_phung": "chibi_blazing_crimson_and_gold.png",
	"huyen_hoa_quy": "chibi_obsidian_black_tortoise.png",
	"thai_co_than_thu": "majestic_chibi_golden_celestia.png",
}
const IDS := {
	"dragon": "thanh_long", "turtle": "huyen_vu", "phoenix": "chu_tuoc",
	"qilin": "ky_lan", "orb": "linh_chau", "thanh_long": "long_lan", "niet_ban_phung": "phung_lan",
}
const FLIPPED := ["tieu_yeu"]
const FLYING := ["thanh_long", "chu_tuoc", "hoa_long_phung", "giao_long_vuong", "thai_co_than_thu", "linh_chau", "long_lan", "phung_lan"]
const VISUAL_SCALE := {"long_lan": 1.25, "phung_lan": 1.25}
# Heights of the opaque regions, excluding transparent padding in the exact PNGs.
const ENEMY_HEIGHT := {"tieu_yeu": 116, "ho_ly": 89, "thach_tinh": 104, "nien_thu": 138}
const FOOT_PADDING := 4
static var cache: Dictionary = {}

static func asset_id(kind: String) -> String:
	return IDS.get(kind, kind)

static func fallback_icon(id: String, font: Font) -> String:
	var glyph: String = FALLBACK.get(id, "")
	return glyph if not glyph.is_empty() and font.has_char(glyph.unicode_at(0)) else ""

static func texture(id: String) -> Texture2D:
	if not cache.has(id):
		var path := "res://assets/sprites/%s.png" % id
		if PIXEL_FILES.has(id):
			path = "res://assets/sprites/" + PIXEL_FILES[id]
		elif not ResourceLoader.exists(path, "Texture2D") and PACK_FILES.has(id):
			path = "res://assets/sprites/%s/%s" % [id, PACK_FILES[id]]
		cache[id] = (load(path) as Texture2D) if ResourceLoader.exists(path, "Texture2D") else null
	return cache[id]
