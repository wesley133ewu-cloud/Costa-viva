extends RefCounted
## The only place the balance changes. It lives in the save data, always a whole number.

const MAX := 99999999


static func earn(data: Dictionary, amount: int) -> void:
	data.money = float(clampi(int(data.money) + maxi(amount, 0), 0, MAX))


static func spend(data: Dictionary, amount: int) -> bool:
	if amount < 0 or amount > int(data.money):
		return false
	data.money = float(int(data.money) - amount)
	return true
