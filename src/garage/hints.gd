class_name Hints
extends PanelContainer
## A card with a few lines about where you are, the first time you come there. "Got it" and it doesn't come back.

## place, or "window" -> [title, text].
const ALL := {
	"garage": ["Your garage", "This is home. Click things to use them: the tool wall to tune, the bench to fit parts, the paint shelf for looks. The bar at the top shows the time, the hours of work you have left and your money."],
	"town": ["Town", "Every drive takes time, at least half an hour. The tag says how long. Plan your day: shops close at night, and races start at midnight."],
	"diner": ["The diner", "The notice board has paying jobs: the safest money there is. People here also race for you, work for you and sponsor you. Talk to them, they know things."],
	"speed_shop": ["The speed shop", "New and used parts on the left, tools on the right. A tool saves you days: look at how long a part takes with it and without."],
	"junkyard": ["The junkyard", "Cheap parts and cheap cars, as found. Half of them have something wrong. Check the wear before you pay."],
	"car_lot": ["Used cars", "Two cars a day. Pay for an inspection before you buy: $50 now or a gearbox later."],
	"dealership": ["The dealership", "New cars with full power and a warranty, at a quarter more. Turn them with the buttons below."],
	"office": ["The office", "The computer orders parts for tomorrow, 10% cheaper, and shows your statistics and the bank. Bills are paid on Sunday night: keep $500 for them."],
	"meet": ["The meet", "Everybody who races is here. A green edge on a name means you haven't beaten them yet. Click a car to race its owner, or look at tonight's events below."],
	"under": ["The Undermarket", "No rules, no papers. What you buy here is fast and doesn't last. One special race a night."],
	"parts": ["Fitting parts", "Choose a slot on the left, then a part. You see what it changes and how long it takes, with the tool and by hand."],
	"testdrive": ["Try it first", "The road by the old airfield is always free. Change one thing, drive, look at the slip: that is how you find what your car likes."],
	"tune": ["Tuning", "Settings cost nothing. Start with the launch revs: high enough to pull, low enough not to spin. Then measure on the dyno."],
	"dyno": ["The dyno", "The curve shows power at every engine speed. Shift a little after its highest point."],
	"service": ["Service", "Worn parts lose power and break. Repair the worst one first (cheaper than a new one, but it takes hours), and fix faults with a new part before you race."],
	"jobs": ["Customers", "Take a job, do it before its day, get paid. The hours come out of your day."],
	"race": ["Tonight's events", "A test pass is cheap and costs you nothing if you lose. Heads-up is one opponent. Brackets pay best and last longest."],
	"rival": ["Before you race them", "The odds say who people think will win. Friendly runs cost nothing; on the street you can put up money or your car."],
	"style": ["Style", "Drag the car to turn it. Under Inside you change what you see from the driver's seat."],
	"twist": ["Your car twisted", "More torque reached the ground than the body takes, so it lost grip. Under Fit parts, Chassis makes it stiffer, for some weight. Service welds a tired shell up again. Newer cars take more from the start."],
	"grudge": ["Grudge night", "No clocks here. Listen to what people say, then talk about money and the start. If they think you are slow, they give you more. If your car keeps winning, they want something for it."],
	"roadweek": ["Road Week", "The car has to get there, run a good time, and get to the next one. Read what stays behind, pack the boot, and leave it some strength for the last day."],
	"list": ["The List", "Everybody who races in this region, the strongest on top. The lamp shows who is next and what they ask. Press a photo to see more of them. After midnight you can race them from here too."],
	"lot": ["Next door", "Buy the lot, then build. A car stand sells your cars for what they are worth, not what a dealer pays. A parts shop sells spare parts, and its bench rebuilds worn ones. Buyers come in the mornings; ask less and they come sooner."],
	"career": ["Money", "Rent, light, wages and the bank are paid every Sunday night. If you can't pay, you lose things."],
}

## The same for one page of a window: "window/page" -> [title, text].
const PAGES := {
	"tune/advanced": ["Finer settings", "You can win everything without this page. Change one thing, make a pass, and look in the notebook beside the dyno whether it helped."],
	"breakdown": ["Something broke", "It happens to worn parts and to cars that are driven hard. Service shows what it was, what a repair costs, and what may break next. If you have no money, patch it up."],
	"dyno/notebook": ["Your notebook", "Every pass this car makes is written down here, with its settings. A change made it slower? Take the old settings back."],
}


static func words(id: String) -> Array:
	return ALL.get(id, PAGES.get(id, []))


static func due(id: String) -> bool:
	return Settings.hints and not words(id).is_empty() and not Settings.hints_seen.has(id)


static func show_over(parent: Node, id: String, bottom := false) -> Hints:
	var h := Hints.new()
	h.name = "Hint"
	h.set_meta("id", id)
	h.theme = PixelSkin.theme()
	h.z_index = 40
	h.custom_minimum_size = Vector2(250, 0)
	var skin := PixelSkin.flat_box(Color("141a2c"), 8)
	skin.border_color = PixelSkin.C_ACCENT
	skin.set_border_width_all(1)
	h.add_theme_stylebox_override("panel", skin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	h.add_child(col)
	col.add_child(Kit.text(words(id)[0], PixelSkin.C_ACCENT, PixelSkin.HEAD, "strong"))
	var t := Kit.wrapped(words(id)[1])
	t.custom_minimum_size.x = 234
	col.add_child(t)
	var r := Kit.row(col)
	var ok := Kit.button(r, "Got it", h.got_it, true)
	Kit.button(r, "No more hints", func():
		Settings.hints = false
		h.got_it())
	parent.add_child(h)
	h._settle.call_deferred(bottom)
	ok.grab_focus.call_deferred()
	return h


func _settle(bottom: bool) -> void:
	reset_size()
	position = Vector2(roundf((480.0 - size.x) / 2.0), 246.0 - size.y if bottom else 30.0)
	var to := position.y
	position.y = to + (14.0 if bottom else -14.0)
	modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(self, "position:y", to, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_property(self, "modulate:a", 1.0, 0.12)


func got_it() -> void:
	var id: String = get_meta("id")
	if not Settings.hints_seen.has(id):
		Settings.hints_seen.append(id)
	Settings.save()
	queue_free()
