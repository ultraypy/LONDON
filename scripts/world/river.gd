extends RefCounted

# Prototype reach in ground coordinates. Both placement and rendering use these banks.
static func bank(x: float) -> float:
	return 282.0 + 40.0 * sin(x / 225.0 + 0.4) + 15.0 * sin(x / 93.0) \
		+ 5.0 * cos(x / 29.0) + 2.0 * sin(x / 9.0)

static func south_bank(x: float) -> float:
	return bank(x) + 396.0 + 31.0 * sin(x / 209.0 - 0.9) + 12.0 * cos(x / 62.0)

static func wet(point: Vector2) -> bool:
	return point.y >= bank(point.x) and point.y <= south_bank(point.x)
