extends RefCounted

const Relics = preload("res://relics.gd")
const Combat = preload("res://combat.gd")
const VERSION := 2
const DEFAULT_PATH := "user://savegame.json"
const MAX_JSON_INT := 9007199254740991
const MAX_IMPRINT := 2147483647
const MAX_BYTES := 32768

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


func has_save() -> bool:
	return FileAccess.file_exists(_path)


func save(progress: Dictionary) -> bool:
	var temporary := _path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return _warn("Không mở được file tạm: %s" % error_string(FileAccess.get_open_error()))
	var written := file.store_string(JSON.stringify(progress))
	file.close()
	if not written:
		DirAccess.remove_absolute(temporary)
		return _warn("Không ghi được tiến trình.")
	# Close schedules Godot Web's user:// sync; rename completes before the next frame.
	var result := DirAccess.rename_absolute(temporary, _path)
	if result != OK:
		DirAccess.remove_absolute(temporary)
		return _warn("Không thay được file lưu: %s" % error_string(result))
	return true


func load() -> Dictionary:
	if not has_save():
		return {}
	var file := FileAccess.open(_path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		_warn("Không đọc được file lưu hoặc file quá lớn.")
		return {}
	var json := JSON.new()
	var error := json.parse(file.get_as_text())
	if error != OK:
		_warn("JSON lỗi ở dòng %d: %s" % [json.get_error_line(), json.get_error_message()])
		return {}
	if not _valid(json.data):
		_warn("Sai phiên bản, thiếu trường hoặc giá trị không hợp lệ.")
		return {}
	var progress: Dictionary = json.data
	if progress.version == 1:
		progress.version = VERSION
		progress.roster = []
	return progress


func clear_save() -> bool:
	if not has_save():
		return true
	var result := DirAccess.remove_absolute(_path)
	return result == OK or _warn("Không xóa được file lưu: %s" % error_string(result))


func _valid(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key in ["version", "wave", "coins", "total_spins", "loss_streak", "total_wins"]:
		if not _whole(data.get(key)):
			return false
	if (data.version != 1 and data.version != VERSION) or data.wave < 1 or data.total_wins > data.total_spins or data.loss_streak > data.total_spins:
		return false
	# Combat stores doubled HP in a signed integer for its rage threshold.
	if 600.0 * pow(1.5, data.wave - 1) >= pow(2.0, 63):
		return false
	var debt: Variant = data.get("luck_debt")
	if not (debt is int or debt is float) or not is_finite(debt) or absf(debt) > 3.0:
		return false
	var owned: Variant = data.get("relics")
	var pending: Variant = data.get("pending_relic_pick")
	if not owned is Array or Relics.ids(owned).size() != owned.size() or not pending is bool:
		return false
	var remaining: int = Relics.ITEMS.size() - owned.size()
	if pending and (int(data.wave) % 5 != 0 or remaining == 0):
		return false
	# Earlier v1 records can omit the options and still restore the pending pick.
	if data.has("pending_relic_options"):
		var options: Variant = data.pending_relic_options
		if not options is Array or options.size() != (mini(2, remaining) if pending else 0):
			return false
		if Relics.ids(options).size() != options.size():
			return false
		for option in options:
			if option in owned:
				return false
	# Legacy v1 saves have level-one allies and no open upgrade screen.
	if data.has("ally_levels"):
		var levels: Variant = data.ally_levels
		if not levels is Array or levels.size() != Combat.ALLY_NAMES.size():
			return false
		for level in levels:
			if not _whole(level) or level < 1 or level > Combat.MAX_LEVEL:
				return false
	if data.has("pending_upgrades"):
		if not data.pending_upgrades is bool:
			return false
		if data.pending_upgrades and (data.wave < 2 or pending):
			return false
	if data.version == VERSION and not _valid_roster(data.get("roster"), data.get("ally_levels", [])):
		return false
	return true


func _valid_roster(roster: Variant, levels: Array) -> bool:
	if not roster is Array or roster.size() > Combat.MAX_ALLIES:
		return false
	for unit in roster:
		if not unit is Dictionary:
			return false
		for key in ["kind", "level", "xp", "imprint", "promotion", "line_damage"]:
			if not _whole(unit.get(key)):
				return false
		if unit.kind >= Combat.ALLY_NAMES.size() or unit.level < 1 or unit.level > Combat.MAX_LEVEL:
			return false
		if unit.imprint > MAX_IMPRINT or int(unit.line_damage) not in Combat.CORE_DAMAGE:
			return false
		if unit.promotion > 2 or (unit.promotion != 0 and unit.level < Combat.PROMOTION_LEVEL):
			return false
		if unit.xp >= Combat.xp_requirement(int(unit.level)) or (unit.level == Combat.MAX_LEVEL and unit.xp != 0):
			return false
		var hp: Variant = unit.get("hp")
		if not (hp is int or hp is float) or not is_finite(hp) or hp <= 0:
			return false
		var kind := int(unit.kind)
		var kind_level := 1 if levels.is_empty() else int(levels[kind])
		if hp > Combat.max_health(kind, int(unit.line_damage), kind_level, int(unit.level),
				int(unit.imprint), int(unit.promotion)):
			return false
	return true


func _whole(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value <= MAX_JSON_INT and floorf(value) == value


func _warn(message: String) -> bool:
	push_warning("savegame.json: " + message)
	return false
