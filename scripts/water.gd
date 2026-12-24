extends RefCounted
## Where the water is, for swimming and for cars that fall in.

const City := preload("res://scripts/city.gd")
const Countryside := preload("res://scripts/countryside.gd")


## Height of the water surface over this point, -INF on dry land.
static func surface(x: float, z: float) -> float:
	if z > City.EDGE + 40.0 and x > Countryside.EAST and x < City.EDGE + City.SIDE:
		return -0.02
	if x >= Countryside.EAST or z < Countryside.NORTH or z > Countryside.SOUTH:
		return -INF
	if ((Vector2(x, z) - Countryside.LAKE) / Countryside.LAKE_SIZE).length() < 1.08:
		return -Countryside.WATER_DROP
	if absf(x - Countryside.river_x(z)) < 14.0:
		return Countryside.water_level(z)
	return -INF


## True on the steep stretch of the river, where the current wins.
static func falling(x: float, z: float) -> bool:
	return x < Countryside.EAST and absf(x - Countryside.river_x(z)) < 14.0 \
		and Countryside.water_level(z - 2.0) - Countryside.water_level(z + 2.0) > 1.0
