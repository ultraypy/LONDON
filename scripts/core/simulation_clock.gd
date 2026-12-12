extends RefCounted

const HOURS_PER_SECOND := 4.0
var speed := 0
var hour := 8
var fraction := 0.0

func advance(seconds: float) -> int:
	if speed == 0 or seconds <= 0:
		return 0
	fraction += seconds * HOURS_PER_SECOND * speed
	var elapsed := floori(fraction)
	fraction -= elapsed
	hour += elapsed
	var days := floori(hour / 24.0)
	hour %= 24
	return days

func snapshot() -> Dictionary:
	return {"hour":hour,"fraction":fraction}

static func valid(data: Dictionary) -> bool:
	return data.get("hour") is int and data.hour >= 0 and data.hour < 24 and data.get("fraction") is float and data.fraction >= 0.0 and data.fraction < 1.0

func restore(data: Dictionary) -> void:
	hour = data.hour
	fraction = data.fraction
	speed = 0
