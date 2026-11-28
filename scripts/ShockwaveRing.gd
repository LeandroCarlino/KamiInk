class_name ShockwaveRing
extends Node3D

var from_player: bool = false
var max_radius: float = 8.5
var duration: float = 0.75
var damage: float = 22.0

var _elapsed: float = 0.0
var _current_radius: float = 0.6
var _ring_mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _hit_ids: Array[int] = []


func _ready() -> void:
	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.02
	torus.rings = 24
	torus.ring_segments = 6
	_ring_mesh.mesh = torus
	_ring_mesh.scale = Vector3(1.0, 0.25, 1.0)

	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = SumiBuilder.CRIMSON if from_player else SumiBuilder.INK_BLACK
	_ring_mesh.material_override = _mat
	add_child(_ring_mesh)


func setup(pos: Vector3, player_owned: bool, target_radius: float, expand_time: float, dmg: float) -> void:
	global_position = Vector3(pos.x, 0.14, pos.z)
	from_player = player_owned
	max_radius = target_radius
	duration = expand_time
	damage = dmg


func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / maxf(duration, 0.01), 0.0, 1.0)
	_current_radius = lerpf(0.7, max_radius, t)
	_ring_mesh.scale = Vector3(_current_radius, 0.24, _current_radius)
	_mat.albedo_color.a = clampf(1.0 - pow(t, 1.6), 0.0, 1.0)

	if from_player:
		for enemy_node in get_tree().get_nodes_in_group("enemies"):
			var enemy := enemy_node as Node3D
			if not is_instance_valid(enemy) or enemy.get_instance_id() in _hit_ids:
				continue
			var d := Vector2(enemy.global_position.x - global_position.x, enemy.global_position.z - global_position.z).length()
			if absf(d - _current_radius) <= 1.1 and enemy.has_method("take_damage"):
				_hit_ids.append(enemy.get_instance_id())
				var dir: Vector3 = (enemy.global_position - global_position).normalized()
				enemy.take_damage(damage, dir * 10.0, true)
	else:
		for player_node in get_tree().get_nodes_in_group("player"):
			var player := player_node as Node3D
			if not is_instance_valid(player) or player.get_instance_id() in _hit_ids:
				continue
			var d := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
			if absf(d - _current_radius) <= 0.85 and player.has_method("receive_hit"):
				_hit_ids.append(player.get_instance_id())
				player.receive_hit(damage, global_position, false, null)

	if t >= 1.0:
		queue_free()
