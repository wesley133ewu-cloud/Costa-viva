extends Node
## Parked cars and the enter/leave button.

const City := preload("res://scripts/world/city.gd")

var city
var traffic
var player
var controls


func _ready() -> void:
	# One car waiting by the spawn point, the others in the parking lot.
	traffic.add_parked(City.SPAWN + Vector3(3.2, -City.SPAWN.y, -5.0), 0.0, 0, 2)
	city.loaded.connect(func() -> void:
		for spot in city.parking_spots:
			traffic.add_parked(spot[0], spot[1], spot[2], spot[3]))
	controls.action_pressed.connect(toggle)


func nearest() -> Node3D:
	var found: Node3D = null
	var best := 1.6
	for car in traffic.idle + traffic.cars:
		var d: float = car.position.distance_to(player.position) - car.length() / 2
		if d < best and car.speed < 4.0:
			best = d
			found = car
	return found


func toggle() -> void:
	if player.vehicle:
		if absf(player.drive_speed) < 3.0:
			player.leave()
	else:
		var car := nearest()
		if car:
			traffic.claim(car)
			player.enter(car)
	controls.driving = player.vehicle != null


func _physics_process(_delta: float) -> void:
	if player.vehicle:
		controls.action = "SAIR" if absf(player.drive_speed) < 3.0 else ""
	else:
		controls.action = "ENTRAR" if nearest() else ""
