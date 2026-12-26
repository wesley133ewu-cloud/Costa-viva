extends RefCounted
## The character's skills, 0 to 100, kept in the save data. They grow by doing things.

const NAMES := {"folego": "Fôlego", "forca": "Força", "direcao": "Direção", "respeito": "Respeito"}


static func level(data: Dictionary, key: String) -> float:
	return clampf(data.stats.get(key, 0.0), 0.0, 100.0)


static func train(data: Dictionary, key: String, amount: float) -> void:
	data.stats[key] = clampf(level(data, key) + amount, 0.0, 100.0)


## What a price costs after the discount that respect earns.
static func price(data: Dictionary, base: int) -> int:
	return int(round(base * (1.0 - 0.15 * level(data, "respeito") / 100.0)))


static func running(data: Dictionary) -> float:
	return 1.0 + 0.15 * level(data, "folego") / 100.0


static func damage_taken(data: Dictionary) -> float:
	return 1.0 - 0.35 * level(data, "forca") / 100.0


static func steering(data: Dictionary) -> float:
	return 1.0 + 0.12 * level(data, "direcao") / 100.0
