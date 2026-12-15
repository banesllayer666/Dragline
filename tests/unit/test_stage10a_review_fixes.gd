extends GutTest
## Regressions found by the part-lines review.

var garage: Node


func after_each():
	Session.career = null
	Session.save_path = Session.DEFAULT_SAVE
	Session.loaded_from_disk = true
	Session.reset_to_stock()
	if FileAccess.file_exists(Session.CAREER_SAVE):
		DirAccess.remove_absolute(Session.CAREER_SAVE)


func _open(career: bool) -> void:
	if career:
		Session.start_career("normal", 5)
		Session.career.money = 50000
		Session.career.tools.assign(Career.TOOLS.keys())
	else:
		Session.career = null
		Session.reset_to_stock()
	garage = add_child_autofree(load("res://src/garage/garage.tscn").instantiate())
	garage.scene_changer = func(_p): pass


func _pick(list: OptionButton, text: String) -> void:
	for i in list.item_count:
		if list.get_item_text(i).begins_with(text):
			list.select(i)
			list.item_selected.emit(i)
			return
	fail_test("no item " + text)


func _shop(kind: String) -> Control:
	for n in garage._shop_box.find_children("*", "BaseButton", true, false):
		if not n.is_queued_for_deletion() and n.get_meta("focus_key", "") == kind:
			return n
	return null


func test_picking_a_line_keeps_the_chosen_part():
	_open(false)
	garage.select_tab("parts")
	garage._slot_select.select(Part.SLOTS.find("tyres"))
	garage._refresh()
	for i in garage._part_list.item_count:
		if garage._part_list.get_item_metadata(i).id == "drag_radial":
			garage._part_list.select(i)
	_pick(garage._line_select, "Apex")
	garage._install_selected()
	assert_eq(Session.build.parts.tyres.id, "drag_radial")
	assert_eq(Session.build.line_of("tyres"), "apex")


func test_install_with_nothing_picked_says_so():
	_open(false)
	garage.select_tab("parts")
	garage._part_list.deselect_all()
	garage._install_selected()
	assert_eq(garage._reason.text, "Pick a part first")


func test_shop_line_picker_keeps_focus_and_buys_that_line():
	_open(true)
	garage.select_tab("shop")
	_pick(_shop("part"), "Drag radials")
	await wait_process_frames(2)  # the garage focuses its first tab a frame after opening
	_shop("line").grab_focus()
	_pick(_shop("line"), "Kessler")
	await wait_process_frames(2)
	assert_eq(get_viewport().gui_get_focus_owner(), _shop("line"))
	_shop("buy").pressed.emit()
	assert_eq(Session.career.inventory[-1].part, "drag_radial")
	assert_eq(Session.career.inventory[-1].get("line"), "kessler")
	await wait_process_frames(2)


func _line_on(slots: Array, line: String, parts := []) -> CarBuild:
	var b := CarBuild.stock(load(Session.MODEL_PATH))
	for id in parts:
		b.install(PartCatalog.get_part(id))
	for slot in slots:
		b.install(b.parts[slot], line)
	return b


func test_a_better_fuel_system_line_supports_more_power():
	var strong := ["stroker_58", "race_cam", "race_heads", "single_plane"]
	var std := CarBuild.peak_hp(_line_on([], "standard", strong).to_spec())
	assert_almost_eq(std, 380.0, 1.0, "held back by the stock fuel system")
	assert_almost_eq(CarBuild.peak_hp(_line_on(["fuel_system"], "apex", strong).to_spec()), std * 1.02, 1.0)
	assert_almost_eq(CarBuild.peak_hp(_line_on(["fuel_system"], "rusk", strong).to_spec()), std * 0.98, 1.0)


func test_every_engine_and_chassis_slot_counts_in_the_finished_car():
	var parts := ["t61_turbo", "race_fuel", "wheelie_bars"]
	var base := _line_on([], "standard", parts).to_spec()
	for slot in CarBuild.ENGINE_SLOTS:
		assert_almost_eq(_line_on([slot], "apex", parts).to_spec().torque_at(5000.0), base.torque_at(5000.0) * 1.01, 0.1, slot)
	for slot in ["clutch", "differential", "suspension_front", "suspension_rear", "wheelie_bars"]:
		assert_almost_eq(_line_on([slot], "apex", parts).to_spec().weight_transfer_mult, base.weight_transfer_mult * 1.01, 0.0005, slot)


## Same worn car, same dice: the unreliable line breaks more often.
func test_line_reliability_shows_after_runs():
	var broke := {}
	for line in ["kessler", "rusk"]:
		broke[line] = 0
		for s in 400:
			var b := _line_on(["ignition"], line)
			for slot in b.parts:
				b.wear[slot] = 70.0 if slot == "ignition" else 0.0
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			var id := FaultModel.after_run(b, DataLog.new(), rng)
			broke[line] += int(id != "" and FaultCatalog.get_fault(id).slot == "ignition")
	assert_gt(broke.rusk, broke.kessler * 2, str(broke))


func test_catalogue_row_fits_the_least_worn_one_you_own():
	_open(true)
	Session.career.inventory.append(Career.make_item("drag_radial", 80.0, "", "rusk"))
	Session.career.inventory.append(Career.make_item("drag_radial", 0.0, "", "kessler"))
	assert_eq(garage.install_part_id("drag_radial"), "")
	assert_eq(Session.build.line_of("tyres"), "kessler")


func test_summary_shows_the_real_nos_power():
	_open(false)
	Session.build.install(PartCatalog.get_part("nos_single"), "apex")
	var shown: float = Session.build.to_spec().nos_hp
	assert_true(garage.summary_lines().any(func(t): return t.contains("%d hp total" % roundi(shown))), str(garage.summary_lines()))
