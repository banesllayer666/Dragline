class_name CarWins
extends RefCounted
## A car's wins: how many races it has won and what they did for its name (fame), which a buyer pays a little for.
## An easy win against a much slower car adds nothing to its name, an even race 1, a much quicker rival up to 2, and a
## pink slip twice that. What the name is worth grows more slowly with every win and never passes VALUE_CAP of what the car
## is worth without it (a wreck with a name is still a wreck), so beating the same weak car every night can't print money.
## A win with a handicap (a dial-in, a head start, the break) counts at most as an even race (HANDICAP_FAME), and a car
## that came from a friend brings its wins but not its name (Session.settle_friend_stake).

## The most its wins can add: this share of what the car is worth without them (Career.plain_value).
const VALUE_CAP := 0.15
## The most a win with a handicap does for a car's name.
const HANDICAP_FAME := 1.0
## The fame at which the bonus has reached 63 % of the cap (about a dozen even races).
const FAME_SCALE := 12.0
const MAX_WINS := 9999
const MAX_FAME := 500.0
## Rival power per tonne against yours: from this much weaker on, a win counts for nothing...
const EASY_RATIO := 0.75
## ...and from this much stronger on, double.
const HARD_RATIO := 1.3
const PINK_FACTOR := 2.0


## What one win does for a car's name. `mine` and `theirs`: power per tonne (Ghost.power_index) of the two cars.
static func fame_for(mine: float, theirs: float, pink := false) -> float:
	if not (mine > 0.0 and theirs > 0.0) or not is_finite(mine) or not is_finite(theirs):
		return 0.0
	var r := theirs / mine
	var f := clampf((r - EASY_RATIO) / (1.0 - EASY_RATIO), 0.0, 1.0) if r < 1.0 else 1.0 + clampf((r - 1.0) / (HARD_RATIO - 1.0), 0.0, 1.0)
	return f * (PINK_FACTOR if pink else 1.0)


## One more win on the car.
static func add(b: CarBuild, fame: float) -> void:
	b.wins = mini(MAX_WINS, b.wins + 1)
	b.fame = clampf(b.fame + (fame if is_finite(fame) else 0.0), 0.0, MAX_FAME)


## What its wins add to the car's value, in dollars (to tens).
static func bonus(b: CarBuild) -> int:
	if b == null or b.model == null or b.fame <= 0.0:
		return 0
	return bonus_on(b, Career.plain_value(b))


## The same, for a car worth `plain` without its wins.
static func bonus_on(b: CarBuild, plain: int) -> int:
	if b == null or b.fame <= 0.0 or plain <= 0:
		return 0
	return floori(plain * VALUE_CAP * (1.0 - exp(-b.fame / FAME_SCALE)) / 10.0) * 10


## Wins and fame from a saved or received car, with anything odd taken out.
static func parse(b: CarBuild, d: Dictionary) -> void:
	b.wins = 0
	b.fame = 0.0
	var w = d.get("wins")
	if (w is int or w is float) and is_finite(float(w)):
		b.wins = clampi(int(w), 0, MAX_WINS)
	var f = d.get("fame")
	if (f is int or f is float) and is_finite(float(f)):
		b.fame = clampf(float(f), 0.0, minf(MAX_FAME, b.wins * 2.0 * PINK_FACTOR))  # no win is worth more than that


## How the car's record reads ("12 wins: +$1,240 on its value"), or "" without wins.
static func text(b: CarBuild) -> String:
	if b == null or b.wins <= 0:
		return ""
	var plus := bonus(b)
	if plus > 0:
		if b.wins == 1:
			return "1 win: +%s on its value" % Career.fmt_money(plus)
		return "%d wins: +%s on its value" % [b.wins, Career.fmt_money(plus)]
	return "1 win, not against a car its equal" if b.wins == 1 else "%d wins, none against a car its equal" % b.wins
