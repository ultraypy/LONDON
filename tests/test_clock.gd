extends SceneTree

const Clock := preload("res://scripts/core/simulation_clock.gd")

func _init() -> void:
	var clock := Clock.new()
	var checks: Array[bool] = [clock.advance(20) == 0, clock.hour == 8]
	clock.speed = 3
	checks.append(clock.advance(0.125) == 0)
	checks.append(clock.hour == 9 and clock.fraction == 0.5)
	var copy := Clock.new()
	copy.restore(clock.snapshot())
	checks.append(copy.snapshot() == clock.snapshot() and copy.speed == 0)
	checks.append(Clock.valid(copy.snapshot()))
	copy.speed = 3
	checks.append(copy.advance(4) == 2)
	checks.append(not Clock.valid({"hour":24,"fraction":0.0}))
	print("Clock: ",checks.size()," checks, ",checks.count(false)," failed")
	quit(checks.count(false))
