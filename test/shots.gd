extends SceneTree
## Renders reference screenshots and prints render statistics.

var main: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(40)
	main.config.set_value("quality", 2)
	await _shot("1_rua_dia", Vector3(16.2, 0.2, 40), 0.15, -0.12, 1)
	await _shot("2_personagem", Vector3(16.2, 0.2, 40), PI - 0.4, -0.05, 1)
	await _shot("3_centro", Vector3(24, 0.1, -30), 0.0, 0.12, 1)
	await _shot("4_parque", Vector3(-48, 0.2, 18), 0.0, -0.2, 1)
	await _shot("5_orla", Vector3(-10, 0.2, 131), -1.2, -0.1, 2)
	await _shot("6_noite", Vector3(16.2, 0.2, 40), 0.15, -0.08, 3)
	await _shot("7_estacionamento", Vector3(48, 0.2, -33), 0.1, -0.3, 1)
	main.config.set_value("quality", 1)
	await _shot("8_media", Vector3(16.2, 0.2, 40), 0.15, -0.12, 1)
	main.controls.menu_requested.emit()
	await _shot("9_menu", Vector3(16.2, 0.2, 40), 0.15, -0.12, 1)
	quit()


func _shot(file: String, at: Vector3, yaw: float, pitch: float, time_mode: int) -> void:
	main.config.set_value("time_mode", time_mode)
	main.player.position = at
	main.player.velocity = Vector3.ZERO
	main.player.model.rotation.y = 0.0
	main.camera_rig.yaw = yaw
	main.camera_rig.pitch = pitch
	main.camera_rig.position = at + Vector3.UP * 1.55
	main.city.cull(at)
	await _frames(50)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/shots/%s.jpg" % file, 0.85)
	print("%s draw_calls=%d primitives=%d" % [file, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _frames(count: int) -> void:
	for n in count:
		await process_frame
