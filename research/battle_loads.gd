extends SceneTree

## What the rule in `battle_loads.gd` gives for the pictures of measured
## battles, for research/battle_loads.py:
##
##   godot --headless --path app --script ../research/battle_loads.gd --
##       OUTPUT.jsonl ATTACKER,DEFENDER,WINNER,STRIKE_STEPS,REPLY_STEPS ...
##
## Steps are counted from the launch and from the counterattack on, with dots
## between them. FM_IMPORT_CACHE names the player's own imported files.
const Loads := preload("res://controls/battle_loads.gd")


func _init() -> void:
	var cache := OS.get_environment("FM_IMPORT_CACHE")
	FMMonsterRig.open_archive(cache)
	var jobs := OS.get_cmdline_user_args()
	var file := FileAccess.open(jobs[0],FileAccess.WRITE)
	var arena := FMMonsterArena.new()
	for job in jobs.slice(1):
		var part := job.split(",")
		var ids := [int(part[0]),int(part[1])]
		if not arena.prepare(cache,ids) or not arena.prepare_live(int(part[2])) or not arena.finale.composed:
			print("Not prepared: ",job)
			continue
		var finish: Object = arena.finale
		for reply in [false,true]:
			if part[3+int(reply)].is_empty() or (reply and finish.meta[3]<0):
				continue
			var values := {}
			for word in part[3+int(reply)].split("."):
				var step := int(word)
				var tick: int = finish.passes.bsearch(finish.passes[finish.meta[3] if reply else 0]+step)
				if tick<finish.passes.size():
					values[step] = snappedf(finish.drawn(arena.rigs,reply,tick,Loads.new()),0.1)
			file.store_line(JSON.stringify({"a":ids[0],"d":ids[1],"reply":reply,"drawn":values}))
			file.flush()
	file.close()
	quit()
