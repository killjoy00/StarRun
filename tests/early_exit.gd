extends "res://tests/balance_matrix.gd"
## Deliberate loss stress test only. Fork the actual flight at 15, 45, 90s,
## inject lethal damage and settle the copy. Abandon in the UI pays zero.
func _run() -> void:
	var failures := 0
	for item in Catalog.SHIPS:
		for difficulty in Catalog.DIFFICULTIES:
			var seed := 810000+2001*7919
			var sim := Sim.new(seed,{},item.id,"rookie",difficulty)
			sim.enable_expedition_rules()
			for seconds in [15,45,90]:
				while sim.tick < seconds*60 and not sim.ended:
					if not sim.cards.is_empty(): _pick_upgrade(sim)
					sim.step()
				var fork := Sim.new()
				if not fork.restore(sim.snapshot()): failures += 1
				fork._hit(1e6,"heavy","boss")
				var p := {"cores":0,"hangar":Catalog.defaults(),"ships_owned":[item.id],"pilots_owned":["rookie"]}
				var paid := Progress.settle(p,fork)
				if not fork.ended or p.cores != paid.earned or Progress.settle(p,fork).earned != 0: failures += 1
				print("EXIT ",JSON.stringify({"seed":seed,"ship":item.id,"difficulty":difficulty,"at":seconds,"seconds":fork.time,"natural":sim.ended,"kills":fork.kills,"earned":paid.earned}))
	print("EXIT_FAILURES ",failures)
	quit(int(failures>0))
