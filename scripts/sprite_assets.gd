extends RefCounted

# Presentation-only mapping for the source asset pack.
const PACK_FILES := {
	"an_hoa": "glowing_red_jade_talisman_seal.png",
	"chu_tuoc": "chibi_vermilion_red_phoenix_bi.png",
	"giao_long_vuong": "chibi_armored_jade-and-blue_se.png",
	"ho_ly": "chibi_white_spirit_fox_demon_w.png",
	"hoa_long_phung": "chibi_blazing_crimson_and_gold.png",
	"huyen_hoa_quy": "chibi_obsidian_black_tortoise.png",
	"huyen_vu": "chibi_black_tortoise_with_glow.png",
	"ky_lan": "chibi_white_and_gold_qilin_myt.png",
	"linh_chau": "glowing_purple_mystical_spirit.png",
	"linh_dan": "glowing_golden-green_elixir_pi.png",
	"nien_thu": "fierce_crimson_red_Nian_beast.png",
	"thach_tinh": "chibi_heavy_mossy_stone_golem.png",
	"thai_co_than_thu": "majestic_chibi_golden_celestia.png",
	"thanh_long": "chibi_emerald_green_azure_drag.png",
	"tieu_yeu": "chibi_dark_grey_shadow_imp_dem.png",
	"tran_do": "ancient_red_and_gold_rolled_pa.png",
}
const IDS := {
	"dragon": "thanh_long", "turtle": "huyen_vu", "phoenix": "chu_tuoc",
	"qilin": "ky_lan", "orb": "linh_chau", "thanh_long": "long_lan", "niet_ban_phung": "phung_lan",
}
const ZODIAC_IDS := {"dragon": "ty_ran", "turtle": "suu_trau", "phoenix": "dau_ga", "qilin": "mui_de"}
const FLIPPED := ["thanh_long", "huyen_vu", "ky_lan", "nien_thu"]
const FLYING := ["thanh_long", "chu_tuoc", "hoa_long_phung", "giao_long_vuong", "thai_co_than_thu", "linh_chau", "long_lan", "phung_lan"]
const VISUAL_SCALE := {"long_lan": 1.25, "phung_lan": 1.25}
const ENEMY_IDS := ["tieu_yeu", "ho_ly", "thach_tinh", "nien_thu"]
static var cache: Dictionary = {}

static func asset_id(kind: String) -> String:
	return IDS.get(kind, kind)

static func texture(id: String) -> Texture2D:
	if not cache.has(id):
		var canonical := "res://assets/sprites/%s.png" % id
		var art: Texture2D = null
		if ResourceLoader.exists(canonical, "Texture2D"):
			art = load(canonical) as Texture2D
		elif PACK_FILES.has(id):
			var packed := "res://assets/sprites/%s/%s" % [id, PACK_FILES[id]]
			if ResourceLoader.exists(packed, "Texture2D"):
				art = load(packed) as Texture2D
		cache[id] = art
	return cache[id]
