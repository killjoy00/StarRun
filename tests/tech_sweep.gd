extends "res://tests/careers.gd"
## 1,000 matched pairs by default, split by pair index for concurrent workers.
## Only natural offers, real saves and settlement. No forced drops or clears.
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var shard := int(args[0]) if args.size() else 0
	var workers := int(args[1]) if args.size()>1 else 1
	var pairs := int(args[2]) if args.size()>2 else 1000
	if workers<1 or shard<0 or shard>=workers or pairs<=shard:
		quit(2)
		return
	for idx in range(shard,pairs,workers):
		var ship: String = Catalog.SHIPS[idx%Catalog.SHIPS.size()].id
		var share: int = [0,8,32,100][idx%4]
		var policy: String = STRATEGIES[idx%3]
		var route: String = ["repair","bounty","overclock"][(idx/3)%3]
		for style in ["ordinary","adaptive"]:
			var p := _profile()
			p.hangar = Catalog.share_hangar(share)
			var row := _flight(p,731000+idx,ship,"normal",policy,style,route,"")
			row.merge({"share":share,"style":style,"route":route})
			for field in ["offers","picks","fusion","engines","destinations","lab","evolutions","unlocked"]:
				row.erase(field)
			print("ROW ",JSON.stringify(row))
			if row.status not in ["dead","won"]:
				quit(1)
				return
	quit(0)
