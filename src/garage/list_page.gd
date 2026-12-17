class_name ListPage
extends RefCounted
## The List up close (TheList): a board with everybody's photo, a region to a page. The one on top says something, the one who is
## next has the lamp and their terms on a slip of paper. Pressing a photo opens that driver's card.

const FACE := Vector2(34, 40)
const TILE := Vector2(91, 57)
const TOP_H := 70.0
const BIG_FACE := Vector2(44, 50)
const INK := PixelSkin.C_INK
const INK_DIM := Color("4c5262")
const INK_RED := Color("8c1c18")
const INK_GREEN := Color("1d6b34")

var region := ""
## driver id -> their photo, those you can press.
var photos := {}

var _garage: Node
var _box: VBoxContainer
var _looked_at := ""


func _init(garage: Node, box: VBoxContainer) -> void:
	_garage = garage
	_box = box


## Opens where you are, or where you were when you come back from somebody's card. Returns what the keyboard stands on.
func arrive(back: bool) -> String:
	var c := Session.career
	if c == null:
		return ""
	if not back or region == "":
		region = WorldState.HIDDEN if Session.underground else c.world.region
		_looked_at = TheList.next(c, region)
	return "photo " + _looked_at


## The next region on the wall, or the one before (-1).
func turn(by: int) -> void:
	var all := TheList.pages(Session.career)
	region = all[posmod(all.find(region) + by, all.size())]
	_garage._refresh()


## A driver's card, at the place where they would race you tonight.
func look_at(id: String) -> void:
	var c := Session.career
	var at := TheList.place_for(c, id, _garage.here(), Session.venue_id)
	if at != "":
		Session.venue_id = at
	_looked_at = id
	_garage._use_thing({"rival": id})


func refresh() -> void:
	Kit.clear(_box)
	photos.clear()
	var c := Session.career
	if c == null:
		return
	if not TheList.pages(c).has(region):
		region = c.world.region
	var all := TheList.people(c, region)
	var covered := TheList.covered(c, region)
	var head := Kit.row(_box, 4)
	Kit.button(head, "<", turn.bind(-1))
	var name := Kit.text(WorldData.region(region).display_name, PixelSkin.C_ACCENT, PixelSkin.HEAD, "strong")
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.custom_minimum_size.x = 110
	head.add_child(name)
	Kit.button(head, ">", turn.bind(1))
	var count := Kit.fill(Kit.text("Not open to you yet" if covered else "%d of %d crossed out" % [all.filter(func(p): return p.beaten).size(), all.size()], PixelSkin.C_DIM if covered else PixelSkin.C_TEXT))
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(count)
	var cork := PixelSkin.flat_box(ListBoard.CORK.darkened(0.45), 5)
	cork.border_color = ListBoard.WOOD.lightened(0.12)
	cork.set_border_width_all(2)
	var board := Kit.card(_box, "", 5, cork)
	var top := Kit.row(board, 5)
	var boss := TheList.boss(region)
	if boss != "":
		if covered:
			_cloth(top, Vector2(150, TOP_H))
		else:
			_photo(top, c, all[0], true)
		all = all.slice(1)
	_slip(top, c, covered)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	board.add_child(grid)
	for p in all:
		if covered:
			_cloth(grid, TILE)
		else:
			_photo(grid, c, p, false)
	if c.world.rank_of_player(region) > 0 and not covered:
		_you(grid, c)


# --- what hangs on it ---------------------------------------------------------------------------------------------

static func _paper(face: Color, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var b := PixelSkin.flat_box(face)
	if edge.a > 0.0:
		b.border_color = edge
		b.set_border_width_all(1)
	return b


## One driver: their face with their place, name and car, and what there is to say about them along the bottom.
func _photo(parent: Control, c: Career, p: Dictionary, big: bool) -> void:
	var who := AiProfile.get_profile(p.id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(190, TOP_H) if big else TILE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var face := PixelSkin.C_PAPER if p.next else (PixelSkin.C_PAPER.darkened(0.27) if p.beaten else PixelSkin.C_PAPER.darkened(0.17))
	var edge := ListBoard.LIT if p.next else Color.TRANSPARENT
	b.add_theme_stylebox_override("normal", _paper(face, edge))
	b.add_theme_stylebox_override("hover", _paper(face.lightened(0.3), edge))
	b.add_theme_stylebox_override("pressed", _paper(face.darkened(0.12), edge))
	b.set_meta("focus_key", "photo " + p.id)
	b.set_meta("photo", true)
	b.pressed.connect(look_at.bind(p.id))
	parent.add_child(b)
	photos[p.id] = b
	var col := _inside(b)
	var r := Kit.row(col, 4)
	_face(r, ArtLibrary.portrait(p.id), BIG_FACE if big else FACE, int(p.place), p.beaten)
	var words := Kit.column(r, 0)
	var name := Kit.wrapped(who.display_name, INK, PixelSkin.HEAD if big else PixelSkin.FONT_SIZE)
	name.add_theme_font_override("font", PixelSkin.font("strong"))
	var car := Kit.wrapped(CarCatalog.get_model(who.car_id()).display_name, INK_DIM, PixelSkin.SMALL)
	if big:
		var title := Kit.row(words, 4)
		title.add_child(Kit.picture(ListBoard.crown()))
		title.add_child(name)
		words.add_child(car)
		var said := Kit.wrapped("\"%s\"" % Lang.t(TheList.BOSSES[region]["after" if p.beaten else "before"]), INK)
		said.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # translated inside its quotes: whole, it could be taken for another line
		words.add_child(said)
		words.add_child(_status(c, p))
	else:
		words.add_child(name)
		words.add_child(car)
		col.add_child(_status(c, p))
	if p.next:
		var lamp := Kit.picture(ListBoard.lamp())
		b.add_child(lamp)
		lamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 2)


## The line at the bottom of a photo: since when they are crossed out, that they are next, or where they are at night.
static func _status(c: Career, p: Dictionary) -> Label:
	var out: Label
	if p.beaten:
		out = Kit.fill(Kit.text(TheList.crossed_text(c, p.id) if int(p.place) > 0 else "Beaten", INK_RED, PixelSkin.SMALL, "strong"))
	elif p.next:
		out = Kit.fill(Kit.text("Next", INK_GREEN, PixelSkin.FONT_SIZE, "strong"))
	else:
		var home := WorldData.venue(TheList.home(p.id))
		out = Kit.fill(Kit.text(home.display_name if int(p.place) > 0 else WorldData.region(home.region).display_name, INK_DIM, PixelSkin.SMALL))
	return out


## What is in a photo lies on it and leaves the pressing to it.
static func _inside(b: Control) -> VBoxContainer:
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 3 if side in ["left", "right"] else 2)
	b.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	pad.add_child(col)
	return col


static func _face(parent: Control, tex: Texture2D, size: Vector2, place: int, beaten: bool) -> void:
	var frame := Control.new()
	frame.custom_minimum_size = size
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	parent.add_child(frame)
	var back := ColorRect.new()
	back.color = Color("7b8494") if not beaten else Color("5c6068")
	back.size = size
	frame.add_child(back)
	var pic := Kit.picture(tex, size)
	pic.size = size
	if beaten:
		pic.modulate = Color(0.62, 0.6, 0.6)
	frame.add_child(pic)
	if beaten:
		var x := TextureRect.new()
		x.texture = ListBoard.cross(int(size.x), int(size.y))
		x.size = size
		frame.add_child(x)
	if place > 0:
		var tag := ColorRect.new()
		tag.color = INK
		tag.size = Vector2(10, 10)
		frame.add_child(tag)
		var n := Kit.strong(str(place), PixelSkin.C_ACCENT)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		frame.add_child(n)
		n.size = Vector2(10, 0)  # as high as the figure is
		n.position.y = roundf((10.0 - n.size.y) / 2.0)


## You are on the ladder too.
func _you(parent: Control, c: Career) -> void:
	var p := Panel.new()
	p.custom_minimum_size = TILE
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _paper(Color("c9d6e4")))
	p.set_meta("photo", true)
	parent.add_child(p)
	var r := Kit.row(_inside(p), 4)
	_face(r, People.your_face(Session.driver_look), FACE, c.world.rank_of_player(region), false)
	var words := Kit.column(r, 0)
	var you := Kit.text("You", INK, PixelSkin.FONT_SIZE, "strong")
	words.add_child(you)
	words.add_child(Kit.wrapped("number %d of %d" % [c.world.rank_of_player(region), c.world.ladder(region).size()], INK_DIM, PixelSkin.SMALL))


static func _cloth(parent: Control, size: Vector2) -> void:
	var t := TextureRect.new()
	t.texture = ListBoard.cloth(int(size.x), int(size.y))
	t.custom_minimum_size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)


## The paper beside the one on top: who is next and what they ask, or what has to happen first.
func _slip(parent: Control, c: Career, covered: bool) -> void:
	var up := TheList.next(c, region)
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size.y = TOP_H
	var paper := _paper(PixelSkin.C_PAPER if up != "" else PixelSkin.C_PAPER.darkened(0.17), ListBoard.LIT if up != "" else Color.TRANSPARENT)
	paper.set_content_margin_all(4)
	p.add_theme_stylebox_override("panel", paper)
	p.set_meta("photo", true)
	parent.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	p.add_child(col)
	var title := ""
	var lines: Array[String] = []
	if covered:
		var before: String = WorldState.ORDER[WorldState.ORDER.find(region) - 1]
		title = "Who waits there?"
		lines = [TheList.BOSSES[region].hint, "Beat everyone in %s first." % WorldData.region(before).display_name + (" %d to go." % c.world.left_in(before).size() if not TheList.covered(c, before) else "")]
	elif up != "":
		title = "%s is next" % AiProfile.get_profile(up).display_name
		lines = [TheList.wants(c, up, _garage.here(), Session.venue_id), TheList.speed(c, up, _garage.rival_hp(AiProfile.get_profile(up)))]
	elif region == "finals":
		title = "Number 1" if c.world.won else "One night, one bracket"
		lines = ["You beat the best of every region." if c.world.won else "Win the bracket here and you are number 1 everywhere."]
	else:
		title = "Everybody here is crossed out"
		var after := WorldState.ORDER.find(region) + 1
		if region != WorldState.HIDDEN and after < WorldState.ORDER.size() and c.world.is_unlocked(WorldState.ORDER[after]):
			lines = ["%s is open: take the highway from town." % WorldData.region(WorldState.ORDER[after]).display_name]
	col.add_child(Kit.wrapped(title, INK, PixelSkin.HEAD))
	col.get_child(0).add_theme_font_override("font", PixelSkin.font("strong"))
	for l in lines:
		col.add_child(Kit.wrapped(l, INK))
