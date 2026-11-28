class_name SpiritOrb
extends Node3D

var _bob_time: float = 0.0
var _age: float = 0.0
var _visual: Node3D
var _collected: bool = false


func _ready() -> void:
	_visual = Node3D.new()
	add_child(_visual)

	var crimson_mat := SumiBuilder.create_unlit_crimson_material()
	var paper_mat := SumiBuilder.create_sumi_material(SumiBuilder.PAPER, SumiBuilder.PAPER_SHADOW, 0.15, 0.02, false, 0.85)
	_visual.add_child(SumiBuilder.make_sphere(0.18, crimson_mat))
	_visual.add_child(SumiBuilder.make_sphere(0.10, paper_mat, Vector3(0.0, 0.03, 0.0)))

	var halo := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.26
	torus.outer_radius = 0.31
	torus.rings = 16
	torus.ring_segments = 6
	halo.mesh = torus
	halo.material_override = crimson_mat
	_visual.add_child(halo)


func _process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	_bob_time += delta * 4.5
	_visual.position.y = 0.65 + sin(_bob_time) * 0.16
	_visual.rotate_y(delta * 3.2)

	if _age < 0.25:
		return

	var player := get_tree().get_first_node_in_group("player") as Player
	if not is_instance_valid(player):
		return

	var target_pos := player.global_position + Vector3(0.0, 0.7, 0.0)
	var to_player := target_pos - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	if dist <= 6.5:
		var pull_speed := lerpf(6.0, 19.0, clampf(1.0 - dist / 6.5, 0.0, 1.0))
		global_position += to_player.normalized() * pull_speed * delta

	if dist <= 1.05:
		_collect(player)


func _collect(player: Player) -> void:
	_collected = true
	player.heal(10.0)
	player.gain_spirit_ink(10.0)
	AudioManager.play_sfx("orb_pickup", 0.05, 0.0)
	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 0.65, 0.0), 8, true)
	FloatingText.spawn(get_parent(), global_position + Vector3(0.0, 1.2, 0.0), "+10 VIDA / TINTA", SumiBuilder.CRIMSON, 0.85)
	queue_free()
