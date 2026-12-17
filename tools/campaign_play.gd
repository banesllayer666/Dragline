extends RefCounted
## Plays careers and prints a table: days to number one, money and what came from where.
##   tools/campaign.ps1 decent,good,greedy 1,2,3 normal 400 [keep=<folder>] [without=bets,loans] [log]
## `keep`: a folder where the times and tunes found stay for the next time (they take most of the time). Breakdowns, the police, the
## places one by one and challenges are on, as in the game; the morning's events are off, as nobody answers them.

var _keep := ""


func run(args: PackedStringArray) -> void:
	var words := Array(args).filter(func(a): return not a.contains("=") and a != "log")
	var opts := {}
	for a in args:
		if a.contains("="):
			opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_keep = opts.get("keep", "")
	DayEvents.enabled = false
	Challenges.enabled = true
	_load()
	var kinds: PackedStringArray = (words[0] if words.size() > 0 else "decent").split(",")
	var seeds: PackedStringArray = (words[1] if words.size() > 1 else "1").split(",")
	var difficulty: String = words[2] if words.size() > 2 else "normal"
	var days := int(words[3]) if words.size() > 3 else 250
	for kind in kinds:
		var all := []
		for s in seeds:
			var from := Time.get_ticks_msec()
			var p: Campaign = GreedyCampaign.new(kind.trim_prefix("greedy_") if kind != "greedy" else "decent", difficulty, int(s)) if kind.begins_with("greedy") else Campaign.new(kind, difficulty, int(s))
			p.my_et = _passes
			p.diary = "log" in args
			for w in str(opts.get("without", "")).split(",", false):
				p.ways[w] = false
			if opts.has("hurry") and p is GreedyCampaign:
				p.hurry = float(opts.hurry)
			p.run(days)
			all.append(p)
			print("%s %s: %s on day %d (longest wait %d), money %d, owes %d, car %s %.2f s, reputation %d, %d runs [%d s]" % [kind, s, "won" if p.c.world.won else ("OVER" if p.c.over else "NOT DONE"), p.c.day, p.longest_wait(),
				p.c.money, p.c.loan, p.build.model.id, p.best_et(), p.c.reputation, p.runs_raced, (Time.get_ticks_msec() - from) / 1000])
			print("   books %s" % [p.books])
			print("   nights %s" % [p.by_kind])
			if "log" in args:
				for e in p.log:
					print("     %s" % [e])
			_save()
		_table(kind, all)


func _table(kind: String, all: Array) -> void:
	var sums := {}
	var nights := {}
	var days := 0.0
	for p in all:
		days += p.c.day / float(all.size())
		for k in p.books:
			sums[k] = float(sums.get(k, 0.0)) + p.books[k] / float(all.size())
		for k in p.by_kind:
			var t: Array = nights.get(k, [0.0, 0.0, 0.0])
			for i in 3:
				t[i] += p.by_kind[k][i] / float(all.size())
			nights[k] = t
	print("== %s: %.0f days on average of %s" % [kind, days, all.map(func(p): return p.c.day if p.c.world.won else -p.c.day)])
	for k in sums:
		print("   %-24s %8d" % [k, sums[k]])
	for k in nights:
		print("   %-28s %5.1f nights, %3d%% won, %7d in all, %6d a night" % [k, nights[k][0], roundi(100.0 * nights[k][1] / nights[k][0]), nights[k][2], nights[k][2] / nights[k][0]])


var _passes := {}


func _load() -> void:
	Campaign.tunes = {}
	if _keep == "" or not FileAccess.file_exists(_keep + "/campaign_known.json"):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(_keep + "/campaign_known.json"))
	if not (d is Dictionary):
		return
	Campaign.tunes = d.tunes
	Campaign._rivals = d.rivals
	GreedyCampaign._showroom = d.showroom
	_passes = d.passes


func _save() -> void:
	if _keep == "":
		return
	DirAccess.make_dir_recursive_absolute(_keep)
	var f := FileAccess.open(_keep + "/campaign_known.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"tunes": Campaign.tunes, "rivals": Campaign._rivals, "showroom": GreedyCampaign._showroom, "passes": _passes}))
