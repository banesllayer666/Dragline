class_name NetBot
extends RefCounted
## Scripted human for online tests: creeps in, holds the transbrake, releases `react_s` after
## green, drives like BotDriver. `stage := false` makes an AFK racer who never moves.

var react_s := 0.05
var stage := true
var _driver := BotDriver.new()


func input_for(run: DragRun) -> RunInput:
	if not stage:
		return RunInput.make(0.0, false)
	match run.phase:
		DragRun.Phase.STAGING:
			return RunInput.make(1.0, false)
		DragRun.Phase.STAGED, DragRun.Phase.TREE:
			var hold := run.tree == null or run.time_s < run.tree.green_time_s() + react_s
			return RunInput.make(1.0, hold)
		DragRun.Phase.RUNNING:
			return _driver.input_for(run.car)
	return RunInput.make(0.0, false)
