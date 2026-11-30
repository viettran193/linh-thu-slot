extends RefCounted

const Relics = preload("res://relics.gd")
const TURN_INTERVAL := 0.65
const ROAR_INTERVAL := 5.0
const ENRAGE_MULTIPLIER := 1.5

const REGULAR_ENEMIES := ["Tiểu Yêu", "Hồ Ly", "Thạch Tinh"]
const ALLY_NAMES := ["Thanh Long", "Huyền Vũ", "Chu Tước", "Kỳ Lân"]
const BASE_HP := [24, 68, 30, 38]
const CORE_DAMAGE := [4, 7, 10, 20, 50]
const MAX_LEVEL := 10
const MAX_ALLIES := 6
const PROMOTION_LEVEL := 5
const LEVEL_HP := 4
const LEVEL_DAMAGE := 2
const SKILL_INTERVAL := 3
const SKILL_NAMES := ["Long Kích", "Huyền Giáp", "Phượng Hỏa", "Linh Vũ"]
const SKILL_HINTS := [
	"Đòn đánh gây thêm sát thương bằng công gốc.",
	"Giảm 50% sát thương từ đòn đánh kế tiếp lên bản thân; không chặn Gầm.",
	"Gấp đôi lượng thiêu đốt ở lượt sau, cộng dồn hiệu ứng với Ấn Hỏa.",
	"Hồi thêm máu bằng nửa công gốc cho mỗi linh thú còn sống.",
]
const PROMOTION_NAMES := [
	["Long Vương", "Lôi Long"], ["Huyền Quy", "Thạch Quy"],
	["Phượng Hoàng", "Hỏa Phụng"], ["Thánh Lân", "Ngọc Lân"],
]
const PROMOTION_HINTS := [
	["+50% công gốc, gấp đôi thưởng Long Kích.", "25% cơ hội lặp lại đòn đánh."],
	["Gấp đôi máu tối đa, Huyền Giáp chặn hai đòn.", "Phản lại 25% sát thương thực nhận."],
	["Hồi máu cho đồng đội ít máu nhất bằng nửa sát thương thiêu đốt thực gây.",
		"Thêm nửa công gốc vào thiêu đốt lượt sau."],
	["Gấp đôi lượng hồi thêm của Linh Vũ.", "Tạo khiên bằng nửa lượng máu thực hồi."],
]

enum { THANH_LONG, HUYEN_VU, CHU_TUOC, KY_LAN, RANDOM }

var wave: int = 1
var enemy_name: String
var enemy_hp: float
var enemy_max_hp: int
var enemy_damage: int
var allies: Array = []
var burn: int = 0
var is_boss := false
var enraged := false
var relics: Relics
var levels: Array[int] = [1, 1, 1, 1]
var fight_rng := RandomNumberGenerator.new()
var _next_id := 1
# Negative entries mark burn from Phượng Hoàng, independently of caster survival.
var _burn_sources := PackedInt64Array()
var _until_roar := ROAR_INTERVAL
var _until_attack := TURN_INTERVAL

var _spawned := false
var _outcome := "ongoing"


func _init(equipped: Relics = null) -> void:
	relics = equipped if equipped != null else Relics.new()
	start_wave()


func start_wave() -> void:
	is_boss = wave % 5 == 0
	enraged = false
	_until_roar = ROAR_INTERVAL
	_until_attack = TURN_INTERVAL
	enemy_name = "Niên Thú" if is_boss else REGULAR_ENEMIES[(wave - 1) % REGULAR_ENEMIES.size()]
	enemy_max_hp = roundi(100.0 * pow(1.5, wave - 1)) * (3 if is_boss else 1)
	enemy_hp = enemy_max_hp
	# Enemy damage grows more slowly than HP so later waves reward building a team.
	enemy_damage = 8 + 3 * (wave - 1) + (8 if is_boss else 0)
	burn = 0
	_burn_sources.clear()
	for ally in allies:
		ally.skill_turns = 0
		ally.shield_hits = 0
		ally.heal_shield = 0.0
	_spawned = not allies.is_empty()
	_outcome = "ongoing"


func summon(kind: int, line_count: int, rng: RandomNumberGenerator) -> void:
	if _outcome != "ongoing" or line_count < 1 or kind < THANH_LONG or kind > RANDOM:
		return
	if kind == RANDOM:
		kind = rng.randi_range(THANH_LONG, KY_LAN)
	_add_summon(kind, _line_damage(line_count), false)


func summon_batch(kinds: PackedInt32Array, line_count: int, rng: RandomNumberGenerator) -> int:
	if _outcome == "defeat" or line_count < 1:
		return 0
	var resolved := PackedInt32Array()
	var counts := [0, 0, 0, 0]
	for kind in kinds:
		if kind < THANH_LONG or kind > RANDOM:
			continue
		var actual := rng.randi_range(THANH_LONG, KY_LAN) if kind == RANDOM else kind
		resolved.append(actual)
		counts[actual] += 1
	var line_damage := _line_damage(line_count)
	var fused := 0
	var seen := [0, 0, 0, 0]
	for kind in resolved:
		var index: int = seen[kind]
		seen[kind] += 1
		var grouped: bool = index < counts[kind] - counts[kind] % 3
		if not grouped or index % 3 == 0:
			_add_summon(kind, line_damage, grouped)
			if grouped:
				fused += 1
	return fused


static func _line_damage(line_count: int) -> int:
	return CORE_DAMAGE[mini(line_count, CORE_DAMAGE.size()) - 1]


func _add_summon(kind: int, line_damage: int, fused: bool) -> void:
	if allies.size() == MAX_ALLIES:
		var weakest := 0
		for i in range(1, allies.size()):
			var candidate: Dictionary = allies[i]
			var current: Dictionary = allies[weakest]
			if candidate.level < current.level or (candidate.level == current.level and candidate.hp < current.hp):
				weakest = i
		allies.remove_at(weakest)
	allies.append(_make_ally(kind, line_damage, 2 if fused else 1, 100 if fused else 0,
		2 if fused else 0, 0))
	_spawned = true


static func xp_requirement(level: int) -> int:
	return 100 * level


static func max_health(kind: int, line_damage: int, kind_level: int, level: int, imprint: int, promotion: int) -> int:
	var health: int = BASE_HP[kind] + line_damage + (kind_level + level - 2) * LEVEL_HP
	if kind == HUYEN_VU:
		health += 2 * imprint
		if promotion == 1:
			health *= 2
	return health


func _make_ally(kind: int, line_damage: int, level: int, xp: int, imprint: int, promotion: int) -> Dictionary:
	var ally := {
		"id": _next_id, "kind": kind, "line_damage": line_damage, "level": level,
		"xp": xp, "imprint": imprint, "promotion": promotion, "hp": 0,
		"max_hp": 0, "core_damage": 0, "skill_turns": 0, "shield_hits": 0, "heal_shield": 0.0,
	}
	_next_id += 1
	_refresh_stats(ally)
	return ally


func _refresh_stats(ally: Dictionary) -> void:
	var kind: int = ally.kind
	var maximum := max_health(kind, ally.line_damage, levels[kind], ally.level, ally.imprint, ally.promotion)
	ally.hp += maximum - ally.max_hp
	ally.max_hp = maximum
	var power: int = ally.line_damage + (levels[kind] + ally.level - 2) * LEVEL_DAMAGE
	if kind == THANH_LONG:
		power += ally.imprint
		if ally.promotion == 1:
			power += (power + 1) >> 1
	ally.core_damage = power


func _index_of(id: int) -> int:
	for i in allies.size():
		if allies[i].id == id:
			return i
	return -1


func can_absorb(source_id: int, target_id: int) -> bool:
	var source := _index_of(source_id)
	var target := _index_of(target_id)
	return source >= 0 and target >= 0 and source != target and allies[source].kind == allies[target].kind


func absorb(source_id: int, target_id: int) -> bool:
	if not can_absorb(source_id, target_id):
		return false
	var target: Dictionary = allies[_index_of(target_id)]
	allies.remove_at(_index_of(source_id))
	target.imprint += 1
	target.xp += 100
	while target.level < MAX_LEVEL and target.xp >= xp_requirement(target.level):
		target.xp -= xp_requirement(target.level)
		target.level += 1
	if target.level == MAX_LEVEL:
		target.xp = 0
	_refresh_stats(target)
	return true


func pending_promotion() -> Dictionary:
	for ally in allies:
		if ally.level >= PROMOTION_LEVEL and ally.promotion == 0:
			return ally
	return {}


func promote(id: int, branch: int) -> bool:
	var index := _index_of(id)
	if index < 0 or branch < 1 or branch > 2:
		return false
	var ally: Dictionary = allies[index]
	if ally.level < PROMOTION_LEVEL or ally.promotion != 0:
		return false
	ally.promotion = branch
	_refresh_stats(ally)
	return true


func upgrade_kind(kind: int) -> void:
	if kind < THANH_LONG or kind > KY_LAN or levels[kind] >= MAX_LEVEL:
		return
	levels[kind] += 1
	for ally in allies:
		if ally.kind == kind:
			_refresh_stats(ally)


func export_roster() -> Array:
	var data: Array = []
	for ally in allies:
		data.append({
			"kind": ally.kind, "line_damage": ally.line_damage, "level": ally.level,
			"xp": ally.xp, "imprint": ally.imprint, "promotion": ally.promotion, "hp": ally.hp,
		})
	return data


func restore_roster(data: Array) -> void:
	allies.clear()
	for entry in data:
		var ally := _make_ally(int(entry.kind), int(entry.line_damage), int(entry.level),
			int(entry.xp), int(entry.imprint), int(entry.promotion))
		ally.hp = entry.hp
		allies.append(ally)
	start_wave()


func attack_interval() -> float:
	return TURN_INTERVAL / ENRAGE_MULTIPLIER if enraged else TURN_INTERVAL


func attack_damage() -> float:
	return enemy_damage * ENRAGE_MULTIPLIER if enraged else float(enemy_damage)


# Boss clocks run independently of the allies' attack cadence and reel animation.
func advance_boss(delta: float) -> Dictionary:
	if not is_boss or _outcome != "ongoing":
		return {}
	_until_roar -= delta
	var roared := _until_roar <= 0.0
	var message := ""
	if roared:
		_until_roar += ROAR_INTERVAL
		var hit := allies.size()
		for index in range(hit - 1, -1, -1):
			var ally: Dictionary = allies[index]
			_damage_ally(ally, ally.max_hp * 0.1)
			if ally.hp == 0:
				allies.remove_at(index)
		message = "GẦM! %s" % ("Mỗi linh thú mất 10% máu tối đa." if hit > 0 else "Không có linh thú trên sân.")
	var attacked := false
	if enemy_hp > 0 and not allies.is_empty():
		_until_attack -= delta
		if _until_attack <= 0.0:
			_until_attack += attack_interval()
			message += _counterattack()
			attacked = true
	if not roared and not attacked:
		return {}
	var result := _result(_finish_turn(message))
	result["roared"] = roared
	result["attacked"] = attacked
	return result


func step() -> Dictionary:
	if _outcome != "ongoing":
		return _result("Trận đấu đã kết thúc.")
	if allies.is_empty():
		if _spawned:
			_outcome = "defeat"
			return _result("Thất bại! Không còn linh thú chiến đấu.")
		return _result("Đang chờ triệu hồi linh thú.")

	var burn_damage := minf(enemy_hp, burn)
	_heal_from_burn(burn_damage)
	burn = 0
	_burn_sources.clear()
	var attack := 0
	# Negative entries mark healing from Ngọc Lân.
	var healing := PackedInt64Array()
	var triggered := 0
	for ally in allies:
		if ally.hp <= 0:
			continue
		var core_damage: int = ally.core_damage
		var strike := core_damage
		var promotion: int = ally.promotion
		var kind: int = ally.kind
		ally.skill_turns += 1
		var trigger: bool = ally.skill_turns == SKILL_INTERVAL
		if trigger:
			ally.skill_turns = 0
			triggered |= 1 << kind
		match kind:
			THANH_LONG:
				strike += core_damage >> 1
				if trigger:
					strike += core_damage * (2 if promotion == 1 else 1)
				if promotion == 2 and fight_rng.randf() < 0.25:
					strike *= 2
			HUYEN_VU:
				if trigger:
					ally.shield_hits = 2 if promotion == 1 else 1
			CHU_TUOC:
				var ember := maxi(1, core_damage >> 2) + int(ally.imprint)
				var next_burn := relics.burn_damage(ember * (2 if trigger else 1)
					+ ((core_damage >> 1) if promotion == 2 else 0))
				burn += next_burn
				_burn_sources.append(-next_burn if promotion == 1 else next_burn)
			KY_LAN:
				var amount := 2 + (core_damage >> 2) + int(ally.imprint)
				if trigger:
					amount += (core_damage >> 1) * (2 if promotion == 1 else 1)
				healing.append(-amount if promotion == 2 else amount)
		attack += strike

	var damage := minf(enemy_hp, attack + burn_damage)
	enemy_hp -= damage
	var message := "Linh thú gây %d sát thương cho %s" % [damage, enemy_name]
	if burn_damage > 0:
		message += " (%d do thiêu đốt)" % burn_damage
	message += "."
	if triggered != 0:
		var skills := PackedStringArray()
		for kind in SKILL_NAMES.size():
			if (triggered & (1 << kind)) != 0:
				skills.append(SKILL_NAMES[kind])
		message += " Kỹ năng: %s." % ", ".join(skills)
	message = _check_enrage(message)
	var restored := 0.0
	for heal in healing:
		for ally in allies:
			var amount := _heal_ally(ally, absi(heal))
			if heal < 0:
				ally.heal_shield = maxf(ally.heal_shield, amount * 0.5)
			restored += amount
	if restored > 0:
		message += " Kỳ Lân hồi tổng cộng %s máu." % str(restored)
	if enemy_hp == 0:
		_outcome = "victory"
		return _result(message + " Chiến thắng!", triggered)

	if not is_boss:
		message += _counterattack()
	return _result(_finish_turn(message), triggered)


func _heal_from_burn(actual_burn: float) -> void:
	for source in _burn_sources:
		var amount := minf(actual_burn, absi(source))
		if amount <= 0:
			break
		actual_burn -= amount
		if source < 0:
			var weakest: Dictionary = {}
			for ally in allies:
				if ally.hp > 0 and (weakest.is_empty() or ally.hp < weakest.hp):
					weakest = ally
			if not weakest.is_empty():
				_heal_ally(weakest, amount * 0.5)


func _heal_ally(ally: Dictionary, healing: float) -> float:
	if ally.hp <= 0:
		return 0.0
	var amount := minf(healing, ally.max_hp - ally.hp)
	ally.hp += amount
	return amount


func _damage_ally(ally: Dictionary, incoming: float) -> float:
	var absorbed := minf(incoming, ally.heal_shield)
	ally.heal_shield -= absorbed
	var damage := minf(incoming - absorbed, ally.hp)
	ally.hp -= damage
	if ally.kind == HUYEN_VU and ally.promotion == 2:
		enemy_hp = maxf(0.0, enemy_hp - damage * 0.25)
	return damage


func _counterattack() -> String:
	var target_index := _counterattack_target()
	if target_index < 0:
		return ""
	var target: Dictionary = allies[target_index]
	var target_name: String = ALLY_NAMES[target.kind]
	var shielded: bool = target.shield_hits > 0
	if shielded:
		target.shield_hits -= 1
	var damage := _damage_ally(target, attack_damage() * (0.5 if shielded else 1.0))
	var message := " %s phản công %s, gây %s sát thương." % [enemy_name, target_name, str(damage)]
	if shielded:
		message += " Huyền Giáp giảm sát thương."
	if target.hp == 0:
		allies.remove_at(target_index)
		message += " %s gục ngã." % target_name
	return message


func _finish_turn(message: String) -> String:
	if enemy_hp <= 0:
		_outcome = "victory"
		return message + " Chiến thắng!"
	if _spawned and allies.is_empty():
		_outcome = "defeat"
		return message + " Thất bại!"
	return _check_enrage(message)


func _check_enrage(message: String) -> String:
	if is_boss and not enraged and enemy_hp * 2 < enemy_max_hp:
		enraged = true
		_until_attack /= ENRAGE_MULTIPLIER
		return message + " Niên Thú cuồng nộ!"
	return message


func _counterattack_target() -> int:
	var frontline := -1
	var first_live := -1
	for index in range(allies.size()):
		var ally: Dictionary = allies[index]
		if ally.hp <= 0:
			continue
		if ally.kind == HUYEN_VU:
			return index
		if first_live < 0:
			first_live = index
		if frontline < 0 and ally.kind != CHU_TUOC:
			frontline = index
	return frontline if frontline >= 0 else first_live


func _result(message: String, triggered_skills: int = 0) -> Dictionary:
	return {"outcome": _outcome, "message": message, "triggered_skills": triggered_skills}
