extends SceneTree

const Battle = preload("res://scripts/battle_manager.gd")
const Bot = preload("res://tools/balance_bot.gd")
const NAMES := ["Roll", "Interest+EXP", "Wild"]
const Data = preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := maxi(1,int(args[0])) if args.size() > 0 else 500
	var errors := 0
	print("Bot | W7% | W14% | W21% | ending Gold | ending Lv | fusion% | ending HP | stalls | reel errors")
	for style in 3:
		if args.size() > 1 and int(args[1]) != style:
			continue
		var clears := [0,0,0]
		var gold := 0
		var levels := 0
		var hp := 0.0
		var fusions := 0
		var stalls := 0
		var reels := 0
		var milestones := {6:[],7:[]}
		for seed_value in range(1,runs+1):
			var game := Battle.new()
			game.restart(seed_value)
			var fused := false
			var retry := false
			var last_level := 1
			for step in 20000:
				match game.phase:
					Battle.Phase.PREP:
						Bot.prepare(game,style,retry)
						if game.phase == Battle.Phase.SPINNING:
							if game.grid.size() != 9: reels += 1
							for symbol in game.grid:
								if symbol not in game.spin_pool and (symbol != Data.WILD_SYMBOL or not game.last_spin_wild_level):
									reels += 1
					Battle.Phase.RELIC_REWARD: Bot.choose_reward(game,style)
					Battle.Phase.VICTORY, Battle.Phase.DEFEAT: break
					Battle.Phase.BATTLE: game.advance(0.08)
					_: game.advance(1)
				if game.level != last_level:
					for milestone in milestones:
						if last_level < milestone and game.level >= milestone:
							milestones[milestone].append(game.wave)
					last_level = game.level
				for event in game.take_events():
					match event.type:
						"retry": retry = true
						"wave": retry = false
						"fusion": fused = true
						"relic_reward", "victory":
							if game.wave % 7 == 0:
								clears[floori(game.wave/7.0)-1] += 1
			if game.phase not in [Battle.Phase.DEFEAT,Battle.Phase.VICTORY]:
				stalls += 1
			gold += game.gold
			levels += game.level
			hp += game.player_hp
			fusions += int(fused)
		print("%s | %.1f | %.1f | %.1f | %.1f | %.2f | %.1f | %.1f | %d | %d" % [
			NAMES[style],clears[0]*100.0/runs,clears[1]*100.0/runs,clears[2]*100.0/runs,float(gold)/runs,float(levels)/runs,fusions*100.0/runs,hp/runs,stalls,reels])
		for milestone in milestones:
			var reached: Array = milestones[milestone]
			if not reached.is_empty():
				reached.sort()
				print("  Lv %d: median wave %d (%d/%d runs reached)" % [milestone,reached[floori(reached.size()/2.0)],reached.size(),runs])
		errors += stalls + reels
	quit(int(errors > 0))
