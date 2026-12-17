class_name DriverLook
extends RefCounted
## The player as a driver: nickname, which of the eight painted drivers they are, and the colours of suit and helmet.

const MAX_NICK := 16

var nickname := "You"
## 1 .. People.FACES
var face := 1
var helmet := "c8282d"
var suit := "2d6ac8"


## "" when "name" works as a nickname, else why not.
static func check_nickname(name: String) -> String:
	var n := name.strip_edges()
	if n.length() < 1 or n.length() > MAX_NICK:
		return "Nickname must be 1-%d characters" % MAX_NICK
	return ""


func to_dict() -> Dictionary:
	return {"nickname": nickname, "face": face, "helmet": helmet, "suit": suit}


static func from_dict(d) -> DriverLook:
	var l := DriverLook.new()
	if not (d is Dictionary):
		return l
	if d.get("nickname") is String and check_nickname(d.nickname) == "":
		l.nickname = d.nickname.strip_edges()
	if d.get("face") is int or (d.get("face") is float and is_finite(d.face)):
		l.face = clampi(int(d.face), 1, People.FACES)
	for f in ["helmet", "suit"]:
		if d.get(f) is String and Livery.PALETTE.has(d[f]):
			l.set(f, d[f])
	return l
