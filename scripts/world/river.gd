extends RefCounted

# Prototype reach in ground coordinates. Both placement and rendering use these banks.
static func bank(x: float) -> float:
	return 282.0 + 40.0 * sin(x / 225.0 + 0.4) + 15.0 * sin(x / 93.0) \
		+ 5.0 * cos(x / 29.0) + 2.0 * sin(x / 9.0)

static func south_bank(x: float) -> float:
	return bank(x) + 396.0 + 31.0 * sin(x / 209.0 - 0.9) + 12.0 * cos(x / 62.0)

static func wet(point: Vector2) -> bool:
	# Round both limits to the same precision as a Vector2 ground point.
	var limits := Vector2(bank(point.x), south_bank(point.x))
	return point.y >= limits.x and point.y <= limits.y
