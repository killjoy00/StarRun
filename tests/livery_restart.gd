extends SceneTree
## Called once per fresh process by tools/test_livery_restart.sh.
const Main = preload("res://scripts/main.gd")
const Sim = preload("res://scripts/simulation.gd")
const Progress = preload("res://scripts/meta_progress.gd")
const Styles = preload("res://scripts/liveries.gd")

var failures := 0
func check(ok: bool) -> void:
	if not ok:
		failures += 1
		push_error("Restart verification failed")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var path := OS.get_environment("XDG_DATA_HOME")
	if not path.get_file().begins_with("tmp.") or not OS.get_user_data_dir().begins_with(path+"/"):
		push_error("Requires isolated data directory")
		quit(1)
		return
	var phase := OS.get_cmdline_user_args()[0]
	var game := Main.new()
	if phase == "earn":
		check(game.services.write_atomic(game.Services.PROFILE,{"cores":400,"remove_ads":true,"ships_owned":Styles.ITEMS.keys()}))
	root.add_child(game)
	game.set_process(false)
	game._loadout_tab("Style")
	check(game.profile.remove_ads and game.profile.ships_owned.size()==7)
	for id in Styles.ITEMS:
		var sim := Sim.new(321+Styles.ITEMS.keys().find(id),{},id)
		sim.ended = true
		sim.stage_clears = 1
		if phase == "earn":
			check(not Styles.toggle(game.profile,id))
			var award := Progress.settle(game.profile,sim)
			check(award.has("livery"))
		else:
			var key: String = Styles.ITEMS[id][0]
			check(game.profile.livery_awards[key].receipt=="flight:%d"%sim.seed_value)
			check(Styles.equipped(game.profile,id)==(phase!="restore"))
			if id=="lancer":
				var cores: int = game.profile.cores
				check(not Progress.settle(game.profile,sim).has("livery") and game.profile.cores==cores)
		if phase!="verify":
			game._style_toggle(id)
			check(Styles.equipped(game.profile,id)==(phase!="stock"))
	check(game.profile.livery_awards.size()==7)
	if failures == 0:
		print("RESTART_OK ",phase)
	game.queue_free()
	await process_frame
	quit(int(failures>0))
