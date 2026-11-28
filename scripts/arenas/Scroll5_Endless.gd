extends ArenaController

signal endless_seal_milestone

var _endless_wave_num: int = 0


func _ready() -> void:
	scroll_index = 4
	fog_density = 0.015
	player_spawn = Vector3(0.0, 0.0, 10.0)
	super._ready()


func _build_arena_geometry() -> void:
	_create_rect_boundaries(16.5, 16.5)
	var floor_mat := SumiBuilder.create_textured_ground_material(SumiTextures.get_flagstone_texture(), Vector2(8.0, 8.0))
	add_child(SumiBuilder.make_box(Vector3(38.0, 0.5, 38.0), floor_mat, Vector3(0.0, -0.25, 0.0)))

	for i in range(4):
		var ang := float(i) * PI * 0.5
		var t := SumiBuilder.build_torii_gate(1.35, i % 2 == 0)
		t.position = Vector3(sin(ang) * 15.0, 0.0, -cos(ang) * 15.0)
		t.rotation.y = -ang
		add_child(t)

	for corner in [Vector3(-12.5, 0.0, -12.5), Vector3(12.5, 0.0, -12.5), Vector3(-12.5, 0.0, 12.5), Vector3(12.5, 0.0, 12.5)]:
		var tree := SumiBuilder.build_cherry_tree(1.3)
		tree.position = corner
		add_child(tree)

	var sun := SumiBuilder.build_crimson_sun(26.0)
	sun.position = Vector3(0.0, 14.0, -54.0)
	add_child(sun)


func _configure_waves() -> void:
	_waves = [_generate_wave(1)]


func _generate_wave(wave_num: int) -> Array:
	var count := mini(3 + wave_num, 9)
	var pool := ["ashigaru", "archer"]
	if wave_num >= 2:
		pool.append("kitsune")
	if wave_num >= 3:
		pool.append("oni")

	var arr: Array = []
	for i in range(count):
		var ang := (float(i) / float(count)) * TAU + randf_range(-0.25, 0.25)
		var r := randf_range(7.0, 13.5)
		var pos := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var kind: String = pool[randi() % pool.size()]
		arr.append({"type": kind, "pos": pos})
	return arr


func _on_wave_started(wave_idx: int) -> void:
	_endless_wave_num += 1
	GameManager.record_endless_wave(_endless_wave_num)
	GameManager.callout_requested.emit("OLEADA %d" % _endless_wave_num, SumiBuilder.CRIMSON)


func _on_enemy_died(_enemy: EnemyBase) -> void:
	_alive_enemies = maxi(_alive_enemies - 1, 0)
	GameManager.wave_updated.emit(_endless_wave_num, _endless_wave_num, _alive_enemies)
	if _alive_enemies == 0 and not _cleared:
		_waves.append(_generate_wave(_endless_wave_num + 1))
		_current_wave += 1
		if _endless_wave_num % 3 == 0:
			AudioManager.play_sfx("seal_pick", 0.03)
			endless_seal_milestone.emit()
		else:
			_start_next_wave_delayed(1.2)


func resume_next_wave() -> void:
	_start_next_wave_delayed(0.8)
