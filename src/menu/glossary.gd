class_name Glossary
extends Control
## How everything works, with a picture of it (art/glossary/<id>.png): a list of subjects on the left, the page on the right.
## Opens from the main menu and from the menu over the game.

signal closed

## [id, title, [paragraphs]]; a paragraph starting with "* " is a point of a list.
const PAGES: Array = [
	["day", "A day and a night", ["You have a garage, one car and very little money. By day you work on cars, by night you race them.",
		"* From eight in the morning the clock runs with everything you do: work on a car, drive across town, wait.", "* A normal day has 10 hours of work in it. Staff give you more.",
		"* Every drive from one place to another takes at least 30 minutes. The junkyard is furthest, 45.", "* Races start at midnight, never before. After them you end the day and sleep.", "The goal: beat everybody in a place to open the next one, all the way to the Grand Finals."]],
	["start", "The start", ["Most races are won in the first two seconds.",
		"* Burnout: hold THROTTLE and TRANSBRAKE together before you line up, until the tyres are in the green. See Tyre temperature.", "* Roll up with THROTTLE until both white lamps are lit. Now you are staged.",
		"* Hold TRANSBRAKE and give full THROTTLE: the engine pulls, the car stays.", "* Let go of TRANSBRAKE on green. Before green is a red light, and a red light loses.",
			"* Two keys at once are hard to hold? Under Settings, Races, the transbrake can take one press to hold and the next to let go.",
		"On a full tree three amber lamps light one by one, half a second apart. On a pro tree all three light together. Then green comes after a wait that changes every time, so you can't count it: watch for it. On the street somebody drops a flag, and you never know when."]],
	["tyres", "Tyre temperature", ["Rubber has a temperature it likes. The thermometer beside the starting lights shows it in green.", "* Too cold: up to 6% of the grip is missing.", "* In the green: the best they can do.", "* Too hot: they turn greasy, and every degree makes it worse. Badly overheated tyres are far worse than cold ones.",
		"* Street tyres are ready after a second. Drag radials need more, slicks the most, and their green zone is narrower.", "* The hotter the track, the shorter the burnout. On a cold night it takes much longer.", "They cool down while you wait, so a little over is fine if your rival takes their time. Roll up, stage and go."]],
	["shifting", "Gears and revs", ["Shift up when the red lamp lights. Within 250 revs of it counts as a perfect shift.", "* Too early: the engine falls out of its power.", "* Too late: it runs into the limiter and stops pulling.",
		"* While you shift no power reaches the wheels, so a better gearbox is worth tenths.", "* Perfect shifts in a row are counted on the screen and kept in the notebook. Nobody pays for them.", "* The lamp is only as good as where you set it. If another moment would have been quicker, the slip says which.",
		"You can set the lamp yourself under Tune. The engine you hear turns exactly as fast as the dial says: after a while your ears shift for you."]],
	["nitrous", "Nitrous", ["A bottle that gives a lot of power for a few seconds. Hold the key with the throttle fully open.", "* It only works above about 3,000 revs.", "* In first gear it often just spins the tyres: save it for second or third.",
		"* Up to three shots can be set under Tune, each from its own gear.", "* It wears the engine. More than the block can take breaks it."]],
	["timeslip", "The timeslip", ["The paper after a run says where you won or lost time.", "* R/T: how long after green you moved. 0.000 is perfect, below zero is a red light.", "* 18 m: your launch. A tenth here is almost two at the end.",
		"* 201 m and 402 m: the time to half way and to the line, from the moment you moved.", "* km/h: your speed at the line. It shows power. A good speed with a bad time means a bad launch.", "Your reaction doesn't count in the ET, but it does decide who gets there first."]],
	["parts", "Parts and brands", ["Every car is built of parts: engine, gearbox, suspension, tyres and more. Parts are made for one family of engines.",
		"* Rusk: cheap, slower, wears fast.", "* Standard: as listed.", "* Endura: as quick, and lasts much longer.", "* Apex: quicker, wears faster.", "* Kessler Pro: quicker and lasts, at twice the price.",
		"New parts come from the speed shop or, 10% cheaper, from the computer by tomorrow. Used ones cost about half. The junkyard is cheapest, and half of what lies there has a fault."]],
	["chassis", "What the body takes", ["Torque that reaches the ground tries to twist the car. When it is more than the body takes, one front wheel lifts, the rear tyres stand crooked, and grip is gone: up to 40% of it.", "* Grip and torque twist together. Slicks on a soft body can be slower than lesser tyres.",
		"* Frame connectors: cheap and light, a quarter stiffer.", "* Seam welding: adds almost no weight and takes days.", "* Roll bar and roll cage: much stiffer, and heavy. In a car that doesn't need them they only make you slower.", "* Tube chassis: takes anything, costs as much as a car.",
		"* Stripped insides, fibreglass and carbon save weight and make the body weaker.", "* A body that twists often gets tired. Service welds it up.", "Old and open cars take the least, modern and super cars by far the most. Sometimes the answer isn't another part, it is another car."]],
	["strip", "What a strip asks for", ["A legal strip looks at every car before it lets it run.", "* Quicker than 11.49 seconds: it wants a roll bar.", "* Quicker than 9.99 seconds: a roll cage or a tube chassis.", "* Modern cars, track cars and supercars are safe enough as they are down to 9.99.",
		"* Parts and cars from the black market are sent home.", "On the street nobody asks."]],
	["behind", "Behind the engine", ["Clutch, gearbox and differential carry everything the engine makes, and the tyres decide how hard it hits them. Tyres that spin save the gearbox. Tyres that grip break it.", "* Factory gearboxes and differentials are made for about half as much again as the factory's torque. Past that they wear up to six times as fast. Nitrous counts too.",
		"* Sport ones take two and a half times the torque, race ones four times.", "* A clutch that is too weak slips, and most of the extra power is lost.", "* Engine parts and blowers sit in the nose. They take weight off the rear wheels, where most cars need it.", "Before the next big turbo, ask what has to carry it."]],
	["automatic", "Automatic gearboxes", ["An automatic has no clutch. A torque converter, two fans facing each other in oil, joins the engine to the gearbox.", "* At the start the engine can only reach the stall speed. Then the brake lets go, and there are no launch revs to get wrong.",
		"* While the converter slips, it multiplies the engine's torque. That helps heavy cars and engines that are weak low down.", "* Set the stall speed near the revs where your engine pulls hardest. Lower, and it bogs down. Higher, and the tyres spin and power turns into heat.", "* It never stops slipping a little, so some power is always lost. You still shift yourself.",
		"* The two-speed race box wants an engine that revs high.", "Every run comes out nearly the same, which is what a bracket race asks for. A good driver with a race gearbox is quicker."]],
	["turning", "Light wheels and electronics", ["Wheels and shafts have to be moved forward and spun up as well, so a kilo saved there counts twice. You feel it all the way down the strip, but it is hundredths, not tenths.",
		"* With less to turn, the tyres break loose sooner. Set the launch again after fitting them, or a good start can turn into a bad one.", "* Strong shafts and axles save the gearbox and the differential. They make nothing quicker.", "* Boost and ignition by gear: take some away in first, where the tyres can't hold it, and keep everything for third. It only helps a car with more power than first gear can use, and most of all on the street.",
		"* Traction control takes power out when the tyres spin and gives it back a little late. It saves a bad start and costs a perfect one a little.", "Legal strips don't allow traction control. The street doesn't ask."]],
	["tools", "Fitting a part takes time", ["Every part says how long it takes to fit with its tool and by hand.", "* With the right tool: an hour or a few.", "* By hand: three times as long, and never less than 10 hours: a whole day's work.",
		"* Car lift: gearbox, differential, suspension. Engine hoist: the engine block. Welder: parts that are welded in.", "* Taking a part off takes half as long.", "What doesn't fit in today goes on tomorrow morning. If you change one part a week, do it by hand; if you change more, buy the tool."]],
	["tune", "Tuning", ["A setting is worth as much as a part, and it costs nothing.", "* Launch revs: too low and the engine bogs down, too high and the tyres spin.", "* Final drive: a higher number pulls harder and runs out of revs sooner. Cross the line near the top of your last gear.",
		"* Air and fuel, ignition: every engine has its own best point. The dyno finds it.", "* Shocks: softer moves weight to the driven wheels, which helps rear-wheel drive.", "* Boost and nitrous: more is faster until something breaks."]],
	["dyno", "The dyno", ["It measures your engine: power and torque at every speed.", "* Look for where power is highest. Shift a little after it.", "* Change one setting, measure again, keep what helps.", "* The dyno says what the engine makes. Only a test drive says what reaches the road: the button is in your garage, for 402, 805 or 1609 metres.", "Power depends on the weather too: cold, dry air makes more."]],
	["fuel", "Fuel and knocking", ["When an engine is pushed too hard the fuel burns by itself, before the spark. That is knocking. It takes power, wears the engine quickly, and in the end it breaks a piston.", "* High boost brings it on, most of all the last fifth of what a turbo can give.", "* So do a lean mixture, a spark that comes too early, a hot night and a hot engine.", "* Less boost, a little more fuel, an intercooler or better fuel keep it away.",
		"* Pump petrol: free, and fine for most cars.", "* Race fuel: takes high boost, costs the most for every run.", "* E85: cheap and takes more still, but a third more of it has to flow. With a small fuel system you lose power.", "* Methanol: never knocks and gives the most power. It needs double the fuel system and wears it out.", "If you can't pay for the fuel you run on pump petrol. Then take some boost out."]],
	["heat", "Engine heat", ["An engine is at its best between 80 and 95°C. Every run heats it, a strong engine more than a factory one, and a hot one loses power and knocks sooner.", "* A single race always starts with a good engine. Heat only counts in a bracket or when you race somebody two or three times.", "* Between rounds, open the pit stop: race at once, let it cool, or put ice on it.", "* The others only wait so long, and it is the same time for the whole night. Keep it for the round that counts.",
		"* A large radiator takes in less heat, electric fans cool quicker, an ice box can be filled with ice.", "* Too cold is slower too.", "If you only race once a night, all this is just weight."]],
	["plugs", "Reading the plugs", ["After a run the spark plugs show how the engine burnt its fuel. You find them in the pit stop and under Service. They only know about the last run.", "* Colour of the white part: black is too much fuel, light brown is right, white is too little. White can also mean that the fuel system is too small.", "* The dark mark on the strap: at its end the spark comes late, half way is right, down by the thread it comes too early.",
		"* A shine like glass: close to knocking.", "* Black specks: it knocks. Less boost or better fuel.", "* Specks of metal: a piston is breaking up. Don't race it, look under Service.", "They show the direction, not the number. Change one thing, run, look again."]],
	["exhaust", "The exhaust", ["An engine has to breathe out. Open pipes give power and save weight, and everybody hears them.", "* Sport exhaust: a little of everything, and cheap.", "* Long-tube headers and a titanium system: more power, higher up the revs.", "* Side pipes and open zoomies: light, cheap for what they give, and very loud.",
		"* From the seat you hear less of it than the people at the fence. When you close the throttle, open pipes crackle.", "* On the street noise brings the police: open pipes make up to half as much heat again. At a strip nobody minds."]],
	["suspension", "Suspension", ["When the car leaves, its weight goes back onto the rear tyres. The springs decide how hard it arrives and how long it stays. You set them under Tune, on the Advanced page.",
		"* Front rebound: soft throws the weight back at once, stiff lets it come gently.", "* Rear rebound: stiff keeps the weight on the tyres longer, soft lets them follow the road.", "* A prepared strip and sticky tyres take a hard hit: soft in front, stiff behind.", "* On the street and in the wet the tyres give way under a hard hit: stiff in front, soft behind.",
		"* With front-wheel drive, keep the nose down: stiff in front, soft behind, everywhere.", "* Wheelie bar height: set high, the rear tyres carry all the weight. If the nose still flies up, set it lower.", "5 is the middle, and never bad."]],
	["notebook", "The notebook", ["Every pass that gets to the line is written down, with the night, the settings, the times and what went wrong. You find it beside the dyno.",
		"* Change one thing at a time. Then you know what helped.", "* Compare nights that are alike: cold air makes power, a cold track takes grip.", "* Look at the time over the first 18 metres. That is where a new setting shows.", "* Use this tune puts the settings of an old pass back in the car.",
		"The last 60 passes are kept, and your best time always. The notebook belongs to the car: sell the car and it goes along."]],
	["wear", "Wear and faults", ["Parts wear with every run. Up to 20% you notice nothing, after that they lose performance and break more often.", "* Worn tyres lose grip, a worn clutch slips, a tired engine loses up to a tenth of its power.",
		"* Faults start hidden. A misfire, a cut-out or a nitrous system that does nothing tells you which part to look at.", "* Diagnose and repair under Service. A renewed part is like new for less than a new one.", "* Old cars wear faster: everything past 40,000 km counts."]],
	["mishaps", "When something breaks", ["Cars break down on the strip, yours and your rivals'. It is hardly ever bad luck: worn parts, cheap parts, too much power and bad settings bring it on. After a run the slip tells you what sounds wrong, and Service shows what may break next.",
		"* A tyre bursts: take your foot off and roll over the line. Keep it down and the car comes round. Worn and overheated tyres do it.", "* The engine lets go: the race is over. Knocking, the rev limiter and a worn block do it.",
		"* Stuck in gear: no more shifts. Finish in the gear you have.", "* The turbo fails: the boost is gone, the engine goes on. Full boost all the time does it.", "* A fouled plug: one cylinder is missing. Too much fuel does it, and cleaning is cheap.",
		"* It won't start: hold THROTTLE until the engine catches. Your rival waits a moment.", "* The clutch slips: the revs run away. Shift up early and it holds again.", "* An axle snaps: sticky tyres on factory axles. Better shafts and axles hold.",
		"* An animal on the road: take your foot off until it is gone. On a strip the start waits for it.", "A ruined engine can be patched up with used pieces for very little money. Under Settings, Races, you choose how often things break."]],
	["engines", "Engines", ["No two kinds of engine sound or pull the same.", "* Inline four: small, light, happy at high revs.", "* Inline five and six: smooth, and strong with a turbo.", "* V6: short and wide, a rough growl.", "* Flat four and flat six: low in the car. The four rumbles, the six howls.",
		"* V8: torque from low down, and the uneven beat everyone knows. A flat-plane V8 screams instead.", "* V10 and V12: made for revs.", "* Rotary: no pistons, a hard buzz.", "* Electric: all its torque at once, and no gears."]],
	["cars", "Buying and selling cars", ["* Used cars: two a day, with some kilometres and sometimes a fault. An inspection is $50 and half an hour.", "* Junkyard: the cheapest and the most tired.", "* Dealership: new, full power, wears a fifth slower at first, two weeks of warranty, a quarter dearer.",
		"* You get about 60% back when you sell. Parts you fitted are worth more sold apart.", "* Your garage has room for two. The speed shop sells two more places.", "* Every car's sheet says how much torque its body takes. An old car with a huge engine spends its money on steel; a newer one takes it as it is.", "Kilometres matter: an old car is worth less, wears faster and never makes quite all its power."]],
	["money", "Money", ["Every Sunday night the bills are paid: $350 rent, $60 for light and water, wages, and a tenth of what you owe the bank.", "* Jobs on the diner's notice board pay for work on other people's cars. Bring them back in time.", "* Sponsors pay for every win with their sticker on the car, and leave when you keep losing.",
		"* The bank lends up to $8,000 at 2% a week.", "* Hire drivers to race your car, and staff for more hours.", "If you can't pay and have nothing left to sell, it's over. In Hardcore there is no second chance."]],
	["rivals", "Rivals and the road up", ["Every place has its own crowd. Beat all of them and the next place opens; beat the whole region and the next town opens.", "* A green edge on a name means: still to beat.", "* They stand by their cars at the meet. Click one to see what they drive, and what they might be good at.",
		"* Their cars are built to race like yours. The same one is quicker on a warm, dry night.", "* Win and you take the prize and what they put in. Lose and you pay your share. Every card says both sums before you race.", "* Heads-up is one against one. In a bracket you race until you lose. Wide is everybody at once."]],
	["street", "Street races", ["On the street there is no grip like on a strip, and nobody sells tickets.", "* You can put more money on yourself anywhere, or your car: pink slips. The loser goes home on foot.", "* The odds say who people think will win. Long odds pay more.",
		"* Every race there brings heat. The more heat, the more likely the police come: pay the fine, or run. Caught running costs double and your car is held for two days.", "* Heat cools off by itself when you stay away."]],
	["lanes", "Left or right", ["No two lanes are the same, and they change every night. It is only hundredths, but many races are won by less.",
		"* Dark rubber at the start means that many cars have left theirs there: more grip. A pale lane has less.", "* Some lanes have a bump. Where it is, you lose a little push, and you feel it.", "* Before a race against one other car the card says what people have seen, and what your own last run was like in that lane.",
		"* Call somebody out and they choose first. After that the quicker one of the last round does. On the street a coin decides.", "* Let them choose, and they'll think better of you.", "Alone you are always on the right. In races of eight, in dial-in brackets and with friends all lanes are equal."]],
	["grudge", "Grudge night", ["Every Thursday one street leaves the clocks at home. You see who is first and by how many cars, and that's all: no slip, no times, not even in your notebook. The way in is at the meet.",
		"* Nobody has numbers for the cars. What people say is true about two times in three.", "* You settle the money and the start with the other driver, in at most three offers. They say yes, want something else, or walk away.",
		"* A head start: one car stands some metres ahead of the line.", "* The break: one may leave when they like, and the other only when they see them move.", "* They judge your car by what it won around here. Winning makes the terms worse. Lost races and test runs tell them little.",
		"* Both put the same money in, or the cars. There is no entry and no prize.", "With a start in your favour a win doesn't count as beating them."]],
	["roadweek", "Road Week", ["Five days, five strips, one car. You can sign up in the diner, once every 28 days, from the second region on.",
		"* Every day starts with a drive of two to four hours. It wears the car: more in the heat, with a full boot, with a lot of power, and when you step on it.", "* The strip is open from noon to five. A pass takes an hour, so there are five at most. Only the best one counts.", "* In the evening you work with what is in the boot. There are no shops.",
		"* The average of the five best times decides, in your class: Street, Sport or Open, by power and weight. A day without a time is the end, with something for the days before it.", "* Before every drive you see how likely trouble is, and what it would be. Worn parts make it, fresh ones don't.", "* When one of the others stands beside the road you can stop. It costs time, and they owe you one. Who drives on gets no help later.",
		"Soft and careful gets there. Hard and quick wins, when it gets there."]],
	["under", "Under the town", ["They say there is a market where no strip's rules count. It is on no map.", "Win enough races on the street, and somebody will find you."]],
	["style", "Paint, body and inside", ["How your car looks is up to you, and it shows everywhere: on the strip, at the meet, from the driver's seat, and to your friends.", "* Drag the car on the style page to see it from every side.", "* Wings, scoops, wide bodies and ride height are real pieces on the car.",
		"* Inside: steering wheel, instruments, gear knob, colours, a cage, and something on the mirror.", "Looks don't make it faster. Parts do."]],
	["seat", "The driver's seat", ["Press the view key in a race to sit in the car.", "* The dials are your car's own, and so is everything else in there.", "* Move the mouse to the left or right edge of the picture to look round, or use the right stick.", "* Your hand goes to the lever when you shift. The mirror shows who is behind.",
		"Setting: Driver's seat, under Picture, starts every race from here."]],
	["friends", "Racing friends", ["Up to eight of you can race each other, at any hour, with the cars from your careers.", "* In the office: Race with friends. Connect, open a room, choose the race and start.", "* Empty places are filled with computer drivers.", "* You can race for money or pink slips. Both of you have to say yes.", "In the browser you are connected with your own name. In the game for Windows you need the address and the key from whoever runs the server."]],
	["words", "Words you will hear", ["* ET: elapsed time, from moving to the line.", "* Tree: the lamps at the start.", "* Transbrake: holds the car while the engine pulls.", "* Hook: when the tyres grip. Spin: when they don't.", "* Bog: when the revs fall too low at the start.",
		"* Heads-up: whoever crosses the line first wins.", "* Dial-in: you say your time beforehand, the slower car leaves first, and going quicker than you said loses.", "* Pink slip: the papers of a car. Racing for them means racing for the car.", "* Sleeper: quick, and doesn't look it.", "* Trap speed: your speed at the line."]],
]

var _list: ItemList
var _page: VBoxContainer
var _scroll: ScrollContainer
## Less than a pixel that the stick still owes.
var _turned := 0.0


func _init() -> void:
	theme = PixelSkin.theme()
	size = Vector2(480, 270)
	z_index = 70
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var back := ColorRect.new()
	back.color = Color(0.05, 0.055, 0.09, 0.97)
	back.size = size
	add_child(back)
	var head := Kit.text("Glossary", PixelSkin.C_ACCENT, PixelSkin.TITLE, "head")
	head.position = Vector2(10, 5)
	add_child(head)
	_list = ItemList.new()
	_list.position = Vector2(8, 26)
	_list.size = Vector2(134, 216)
	for p in PAGES:
		_list.add_item(p[1])
	_list.add_item("Thanks")
	_list.item_selected.connect(show_page)
	add_child(_list)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(150, 8)
	_scroll.size = Vector2(322, 254)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 4)
	_scroll.add_child(_page)
	var b := Kit.button(self, "Back", close)
	b.position = Vector2(8, 246)
	var how := Kit.dim("Left and right turn the page", PixelSkin.SMALL)
	how.position = Vector2(46, 249)
	add_child(how)
	_list.select(0)
	show_page(0)
	_list.grab_focus.call_deferred()


func show_page(i: int) -> void:
	Kit.clear(_page)
	_scroll.scroll_vertical = 0
	if i >= PAGES.size():
		_thanks()
		return
	var p: Array = PAGES[i]
	_page.add_child(Kit.text(p[1], PixelSkin.C_TEXT, PixelSkin.TITLE, "head"))
	var tex: Texture2D = ArtLibrary._cached("res://art/glossary/%s%s.jpg" % ["pt/" if Lang.now() == "pt_PT" else "", p[0]])
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(300, 300.0 * tex.get_height() / tex.get_width())
		_page.add_child(pic)
	for line in p[2]:
		if line.begins_with("* "):
			var r := Kit.row(_page, 5)
			var dot := Kit.text("•", PixelSkin.C_ACCENT)
			dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			r.add_child(dot)
			r.add_child(Kit.wrapped(line.substr(2)))
		else:
			_page.add_child(Kit.wrapped(line))


## Whose cars you hear, as their licence asks, and everybody else who gave something away.
func _thanks() -> void:
	_page.add_child(Kit.text("Thanks", PixelSkin.C_TEXT, PixelSkin.TITLE, "head"))
	_page.add_child(Kit.wrapped("The engines are real cars, recorded by these people and published under Creative Commons Attribution 3.0 (creativecommons.org/licenses/by/3.0). They were cut, evened out and looped for the game."))
	var list = JSON.parse_string(FileAccess.get_file_as_string("res://data/engine_credits.json"))
	for c in list if list is Array else []:
		var l := Kit.wrapped("%s: %s" % [c.car, c.by])
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_page.add_child(l)
	_page.add_child(Kit.wrapped("The other recordings are free for everybody (CC0):"))
	var others := Kit.wrapped("Ziph, bart, GGBotNet, looneybits, StarNinjas, eXpl0it3r, Wolfgang_, Kresiek, IgnasD, jasinski, isaiah658, Bashar3A, Independent.nu, GboxMikeFozzy, Spring Spring, Vinrax, Kenney", PixelSkin.C_DIM)
	others.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_page.add_child(others)


func close() -> void:
	closed.emit()
	queue_free()


## The list keeps up and down; left and right (or the page keys, or the right stick) move what is beside it.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	for a in [["ui_right", 60.0], ["ui_left", -60.0], ["ui_page_down", 200.0], ["ui_page_up", -200.0]]:
		if event.is_action_pressed(a[0], true):
			_scroll.scroll_vertical += roundi(a[1])
			get_viewport().set_input_as_handled()
			return


func _process(delta: float) -> void:
	var y := 0.0
	for pad in Input.get_connected_joypads():
		y += Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
	if absf(y) > 0.2:
		_turned += y * 260.0 * delta
		_scroll.scroll_vertical += int(_turned)
		_turned -= int(_turned)
