extends GutTest
## Whole careers played by Campaign for each kind of player: how many days to the finals, and how often they win.
## Slow (minutes): only when RG_CAMPAIGN is set, e.g. RG_CAMPAIGN=new,decent,good,perfect and RG_SEEDS=1,2 (RG_HELP=off: without
## the catch-up, as on Hardcore or switched off).


func test_days_to_the_finals():
	var kinds := OS.get_environment("RG_CAMPAIGN")
	if kinds == "":
		pass_test("set RG_CAMPAIGN to play whole careers")
		return
	Settings.rival_help = OS.get_environment("RG_HELP") != "off"
	var seeds := OS.get_environment("RG_SEEDS") if OS.get_environment("RG_SEEDS") != "" else "1,2"
	for kind in kinds.split(","):
		for s in seeds.split(","):
			var p := Campaign.new(kind, "normal", int(s))
			p.run(260)
			var line := "%s%s seed %s: %s on day %d, longest wait %d" % [kind, "" if Settings.rival_help else " (no help)", s, "WON" if p.c.world.won else "not won", p.c.day, p.longest_wait()]
			if p.has_method("report"):
				line += ", " + str(p.call("report"))
			gut.p(line)
			print("CAMPAIGN " + line)
	Settings.rival_help = true
	assert_true(true)
