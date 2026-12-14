class_name RunInput
extends RefCounted
## One physics tick of player input.

var throttle: float = 0.0  ## 0..1 (analog trigger or 0/1 from keyboard)
var transbrake: bool = false
var shift_up: bool = false  ## pressed this tick
var shift_down: bool = false  ## pressed this tick
var nos: bool = false


static func make(p_throttle: float, p_transbrake: bool, p_shift_up := false,
		p_shift_down := false, p_nos := false) -> RunInput:
	var i := RunInput.new()
	i.throttle = p_throttle
	i.transbrake = p_transbrake
	i.shift_up = p_shift_up
	i.shift_down = p_shift_down
	i.nos = p_nos
	return i
