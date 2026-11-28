class_name DestructibleBamboo
extends StaticBody3D

var _cut: bool = false
var _lower_half: Node3D
var _upper_half: Node3D
var _col: CollisionShape3D


func _ready() -> void:
	add_to_group("destructible")
	collision_layer = 1 | 16 # World + Destructible
	collision_mask = 0

	_col = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.22
	cyl.height = 4.6
	_col.shape = cyl
	_col.position = Vector3(0.0, 2.3, 0.0)
	add_child(_col)

	var mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_CHARCOAL, SumiBuilder.INK_BLACK, 0.28, 0.14, false, 0.0, true, 0.018)
	var leaf_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.22, 0.08, false, 0.1)

	# Segmented lower culm with swollen bamboo nodes
	_lower_half = Node3D.new()
	var lower_prof := PackedVector2Array([
		Vector2(0.16, 0.0), Vector2(0.14, 0.65), Vector2(0.175, 0.70), Vector2(0.135, 0.75),
		Vector2(0.135, 1.32)
	])
	_lower_half.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(lower_prof, 10), mat))
	add_child(_lower_half)

	# Segmented upper culm + angled bamboo leaf tufts
	_upper_half = Node3D.new()
	_upper_half.position = Vector3(0.0, 1.32, 0.0)
	var upper_prof := PackedVector2Array([
		Vector2(0.135, 0.0), Vector2(0.16, 0.05), Vector2(0.128, 0.10),
		Vector2(0.125, 1.05), Vector2(0.15, 1.10), Vector2(0.115, 1.15),
		Vector2(0.11, 2.15), Vector2(0.135, 2.20), Vector2(0.095, 2.25),
		Vector2(0.075, 3.25)
	])
	_upper_half.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(upper_prof, 10), mat))

	var leaf_mesh := MeshSculptor.build_foliage_cluster(24, Vector3(0.55, 0.12, 0.18))
	_upper_half.add_child(SumiBuilder.make_mesh(leaf_mesh, leaf_mat, Vector3(0.32, 1.95, 0.0), Vector3(0.0, 15.0, -24.0)))
	_upper_half.add_child(SumiBuilder.make_mesh(leaf_mesh, leaf_mat, Vector3(-0.30, 2.55, 0.12), Vector3(10.0, -30.0, 22.0)))
	add_child(_upper_half)


func slice_cut(slash_dir: Vector3) -> void:
	if _cut:
		return
	_cut = true
	_col.set_deferred("disabled", true)
	AudioManager.play_sfx("bamboo_cut", 0.08, -2.0)
	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 1.35, 0.0), 10, false)

	var fall_dir := Vector3(slash_dir.x, 0.0, slash_dir.z).normalized()
	if fall_dir.length_squared() < 0.01:
		fall_dir = Vector3.RIGHT
	var fall_axis := fall_dir.cross(Vector3.UP).normalized()
	var target_rot := Quaternion(fall_axis, deg_to_rad(88.0)).get_euler()

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_upper_half, "rotation", target_rot, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_upper_half, "position", _upper_half.position + fall_dir * 1.45 + Vector3(0.0, -1.25, 0.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_interval(1.8)
	tw.tween_property(_upper_half, "scale", Vector3.ZERO, 0.35)
	tw.tween_callback(func():
		if is_instance_valid(_upper_half):
			_upper_half.queue_free()
	)
