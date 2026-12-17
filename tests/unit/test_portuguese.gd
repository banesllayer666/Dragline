extends GutTest
## Portuguese: every screen of a career is walked through, and what is still English is counted (and listed in lab/missing.txt
## when that folder exists).

var missing := {}
var seen := 0
var _names := []


func after_all():
	TranslationServer.set_locale("en")
	Settings.language = ""
	Session.career = null
	Session.event = null
	Session.reset_to_stock()


func _read(n: Node, where: String) -> void:
	for p in ["text", "tooltip_text", "placeholder_text", "suffix"]:
		if p in n and n.get(p) is String and not (n is LineEdit and p == "text") and n.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED:
			_line(n.get(p), where)
	if n is OptionButton or n is ItemList:
		for i in n.item_count:
			_line(n.get_item_text(i), where)
	for c in n.get_children():
		_read(c, where)


func _line(s: String, where: String) -> void:
	if s.length() < 3 or not RegEx.create_from_string("[a-z]{3}").search(s):
		return
	seen += 1
	var pt := Lang.t(s)
	if _names.is_empty():
		for m in CarCatalog.all():
			_names.append(m.display_name)
		for r in WorldData.regions():
			_names.append(r.display_name)
			for v in WorldData.venues_in(r.id):
				_names.append(v.display_name)
			for p in AiProfile.for_region(r.id):
				_names.append(p.display_name)
		_names.append_array(Array(Livery.SPONSORS) + ["Rusk", "Endura", "Apex", "Kessler Pro", "Chassis", "Normal", "Menu", "Bronze", "Aero", "Drag", "Semi-slicks", "bar", "rpm", "km/h", "Teddy Vance", "Marisol"])
	if _names.any(func(n): return s.begins_with(n)) and pt == s:
		return  # names are names
	if pt == s or _english(pt):
		missing[s] = where + "   => " + pt


## Words that don't exist in Portuguese.
static func _english(s: String) -> bool:
	return RegEx.create_from_string("(?i)\\b(the|with|your|you|and|for|from|of|are|quicker|slower|faster|hours|days|needs|wants|free|new|used|left|before|after|than|it's|their|this)\\b").search(s) != null


func test_every_screen_in_portuguese():
	Settings.language = "pt_PT"
	Lang.apply()
	Session.start_career("normal", 5)
	var c := Session.career
	c.money = 90000
	c.world.unlocked.assign(WorldData.regions().map(func(r): return r.id))
	for id in ["t61_turbo", "race_cam", "et_slick", "six_speed"]:
		c.inventory.append(Career.make_item(id, 22.0, "", "standard", []))
	var g: Node = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	g.scene_changer = func(_p): pass
	for place in Places.ALL:
		g.go_to(place)
		await wait_process_frames(1)
		for t in g.place_view.things:
			_line(t.name, place)
			_line(t.get("hint", ""), place)
	for tab in g.TABS:
		g.open_window(tab)
		await wait_process_frames(1)
		_read(g, tab)
		if g._pages.has(tab):
			for s in g.sections(tab):
				g.show_section(tab, s)
				_read(g._panels[tab], "%s/%s" % [tab, s])
	for p in AiProfile.for_region("harlan").slice(0, 3):
		g.rival_id = p.id
		g.open_window("rival")
		_read(g._panels.rival, "rival")
	for id in DayEvents.ALL:
		for v in DayEvents.ALL[id].values():
			if v is String and v.length() > 8 and not v.begins_with("res:"):
				_line(v, "event " + id)
			elif v is Array:
				for q in v:
					for x in (q if q is Array else [q]):
						if x is String:
							_line(x, "event " + id)
	for p in PartCatalog.all():
		_line(p.display_name, "part")
		_line(PartText.effects(p), "part effects")
	for k in Talk.LINES:
		for l in Talk.LINES[k]:
			_line(l, "talk")
	for p in Glossary.PAGES:
		_line(p[1], "glossary")
		for l in p[2]:
			_line(l.trim_prefix("* "), "glossary")
	for s in Starters.ALL:
		_line(s.name, "starters")
		_line(s.text, "starters")
	for h in Hints.ALL.values() + Hints.PAGES.values():
		_line(h[0], "hints")
		_line(h[1], "hints")
	for s in Lesson.STEPS:
		_line(s[1], "lesson")
	if DirAccess.dir_exists_absolute("res://lab"):
		var f := FileAccess.open("res://lab/missing.txt", FileAccess.WRITE)
		for m in missing:
			f.store_line("%s\t%s" % [JSON.stringify(m), missing[m]])
		f.close()
	gut.p("%d lines, %d still English" % [seen, missing.size()])
	assert_gt(seen, 900)
	assert_lt(missing.size(), seen * 0.004, "nearly all of it is translated")
