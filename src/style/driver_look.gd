class_name DriverLook
extends RefCounted
## The player as a driver: nickname and how they look (portrait and suit).

const SKINS: PackedStringArray = ["f2d0b0", "e0b090", "c89070", "a06a48", "7a4a30", "4e3020"]
const HAIR_STYLES: PackedStringArray = ["short", "long", "mohawk", "bald", "cap"]
const HAIR_COLOURS: PackedStringArray = ["141018", "5a3020", "c8a060", "f0e060", "a01818", "b8b8c0"]
const MAX_NICK := 16

var nickname := "You"
var skin := "e0b090"
var hair_style := "short"
var hair_color := "5a3020"
var helmet := "c8282d"
var suit := "2d6ac8"


## "" when `name` works as a nickname, else why not.
static func check_nickname(name: String) -> String:
	var n := name.strip_edges()
	if n.length() < 1 or n.length() > MAX_NICK:
		return "Nickname must be 1-%d characters" % MAX_NICK
	return ""


func to_dict() -> Dictionary:
	return {"nickname": nickname, "skin": skin, "hair_style": hair_style, "hair_color": hair_color,
		"helmet": helmet, "suit": suit}


static func from_dict(d) -> DriverLook:
	var l := DriverLook.new()
	if not (d is Dictionary):
		return l
	if d.get("nickname") is String and check_nickname(d.nickname) == "":
		l.nickname = d.nickname.strip_edges()
	if d.get("skin") is String and SKINS.has(d.skin):
		l.skin = d.skin
	if d.get("hair_style") is String and HAIR_STYLES.has(d.hair_style):
		l.hair_style = d.hair_style
	if d.get("hair_color") is String and HAIR_COLOURS.has(d.hair_color):
		l.hair_color = d.hair_color
	for f in ["helmet", "suit"]:
		if d.get(f) is String and Livery.PALETTE.has(d[f]):
			l.set(f, d[f])
	return l
