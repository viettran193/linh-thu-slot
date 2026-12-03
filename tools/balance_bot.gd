extends RefCounted

const Battle = preload("res://scripts/battle_manager.gd")
const Data = preload("res://scripts/game_data.gd")
const Unit = preload("res://scripts/unit.gd")

static func strength(u: Unit) -> float:
	return u.atk * sqrt(u.max_hp) + (90.0 if u.kind == "qilin" else 0.0)

static func arrange(game: Battle, style: int) -> void:
	# Merge bench duplicates first. Preserve a fighting body on the board.
	for pass_index in 9:
		var changed := false
		for a in game.bench.duplicate():
			for b in game.roster():
				var action := game.drop_action(a.slot, b.slot)
				if action == "merge" or action == "fuse":
					game.drop(a.slot, b.slot)
					changed = true
					break
			if changed:
				break
		if not changed:
			break
	for a in game.bench.duplicate():
		var open := game.free_board_slot(a.kind)
		if open >= 0:
			game.drop(a.slot, open)
		elif style > 0:
			var weakest := game.units[0]
			for ally in game.units:
				if strength(ally) < strength(weakest):
					weakest = ally
			if strength(a) > strength(weakest) and game.drop_action(a.slot, weakest.slot) == "swap":
				game.drop(a.slot, weakest.slot)
	if style > 0:
		# Put durable units ahead of damage dealers; preserve fragile supports.
		for rank in (Data.BOARD_SIZE if game.wave >= 2 else 0):
			var slot := Data.TARGET_RANK_BY_SLOT.find(rank)
			var tank: Unit = null
			for ally in game.units:
				if Data.TARGET_RANK_BY_SLOT[ally.slot] < rank:
					continue
				if tank == null or ally.max_hp / ally.atk > tank.max_hp / tank.atk:
					tank = ally
			if tank != null and game.drop_action(tank.slot, slot) in ["move", "swap"]:
				game.drop(tank.slot, slot)
		for a in game.bench.duplicate():
			if game.units.size() == game.board_capacity() and (game.bench.size() >= 2 or game.gold < Data.SPIN_COST):
				game.sell(a.slot)
		for a in game.units:
			for b in game.units:
				if game.drop_action(a.slot, b.slot) == "fuse":
					game.drop(a.slot, b.slot)
					return

static func prepare(game: Battle, style: int, retry := false) -> void:
	arrange(game, style)
	if style == 2:
		game.select_wild_level(5 if game.player_hp > 115 else 3)
	var reserve := 0
	if not game.can_deploy() and game.player_hp <= game.wild_hp_cost():
		game.select_wild_level(0)
	if style > 0 and game.wave >= 3 and game.units.size() >= 2 and not retry:
		reserve = mini(50, 5 * (game.wave - 2))
	if style > 0 and game.level < 7 and game.units.size() >= 2 and game.wave >= 3 and game.experience + Data.BUY_EXP >= Data.LEVEL_EXP[game.level] and game.gold >= reserve + 20:
		game.buy_exp()
	elif game.can_spin() and (game.gold >= reserve + Data.SPIN_COST or not game.can_deploy()):
		game.request_spin()
	elif game.can_deploy():
		game.request_deploy()
	else:
		game.select_wild_level(0)

static func choose_reward(game: Battle, style: int) -> void:
	var order := [Data.TRAN_DO, Data.LINH_DAN, Data.NGOC_CONG, Data.AN_HOA, Data.CAM_LO]
	if style == 2:
		order = [Data.CAM_LO, Data.TRAN_DO, Data.LINH_DAN, Data.NGOC_CONG, Data.AN_HOA]
	for id in order:
		if id in game.available_relics():
			game.choose_relic(id)
			return
