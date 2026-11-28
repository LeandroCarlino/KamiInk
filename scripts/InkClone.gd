class_name InkClone
extends Node3D

var _timer: float = 0.45
var _exploded: bool = false
var _body_mesh: Node3D


func _ready() -> void:
	_build_silhouette()
	SumiBuilder.spawn_ink_splatter(get_parent(), global_position, 1.0, false)


func _build_silhouette() -> void:
	_body_mesh = Node3D.new()
	add_child(_body_mesh)
	var mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.35, 0.05, true, 0.25)
	mat.set_shader_parameter("flash_color", SumiBuilder.CRIMSON)
	_body_mesh.add_child(SumiBuilder.make_cylinder(0.24, 0.36, 1.15, 8, mat, Vector3(0.0, 0.65, 0.0)))
	_body_mesh.add_child(SumiBuilder.make_cylinder(0.04, 0.64, 0.32, 10, mat, Vector3(0.0, 1.58, 0.0)))


func _process(delta: float) -> void:
	if _exploded:
		return
	_timer -= delta
	var pulse := clampf(1.0 - (_timer / 0.45), 0.0, 1.0)
	_body_mesh.scale = Vector3.ONE * (1.0 + pulse * 0.35)
	if _timer <= 0.0:
		_detonate()


func _detonate() -> void:
	_exploded = true
	AudioManager.play_sfx("enemy_hit", 0.08, -1.0)
	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 0.7, 0.0), 22, true)
	SumiBuilder.spawn_ink_splatter(get_parent(), global_position, 2.2, true)

	for enemy_node in get_tree().get_nodes_in_group("enemies"):
		var enemy := enemy_node as Node3D
		if not is_instance_valid(enemy):
			continue
		var dist: float = global_position.distance_to(enemy.global_position)
		if dist <= 3.5 and enemy.has_method("take_damage"):
			var kb: Vector3 = (enemy.global_position - global_position).normalized() * 8.0
			enemy.take_damage(45.0, kb, true)

	queue_free()
