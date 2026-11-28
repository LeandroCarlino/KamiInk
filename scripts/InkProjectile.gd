class_name InkProjectile
extends Area3D

var velocity: Vector3 = Vector3.ZERO
var damage: float = 18.0
var from_player: bool = false
var parryable: bool = true
var curve_rate: float = 0.0
var lifetime: float = 3.8
var is_crescent: bool = false

var _age: float = 0.0
var _visual: Node3D
var _hit_targets: Array[int] = []


func _ready() -> void:
	add_to_group("ink_projectiles")
	collision_layer = 8 # Layer 4: Projectiles
	collision_mask = 1 | 2 | 4 # World, Player, Enemies
	monitoring = true
	monitorable = true

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.85 if is_crescent else 0.42
	col.shape = sphere
	add_child(col)

	_build_visual()
	body_entered.connect(_on_body_entered)


func setup(
		pos: Vector3,
		dir: Vector3,
		speed: float,
		dmg: float,
		player_owned: bool,
		can_parry: bool = true,
		crescent: bool = false,
		curve_speed: float = 0.0
) -> void:
	global_position = pos
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat.length_squared() < 0.001:
		flat = Vector3.FORWARD
	velocity = flat * speed
	damage = dmg
	from_player = player_owned
	parryable = can_parry
	is_crescent = crescent
	curve_rate = curve_speed


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material()
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.2, 0.04, false, 0.3)

	if is_crescent:
		var arc := SumiBuilder.make_box(Vector3(1.9, 0.16, 0.48), crimson_mat, Vector3.ZERO, Vector3(0.0, 0.0, 6.0))
		_visual.add_child(arc)
		var core := SumiBuilder.make_box(Vector3(1.5, 0.22, 0.26), black_mat, Vector3(0.0, 0.02, 0.08))
		_visual.add_child(core)
	else:
		var tip := SumiBuilder.make_box(Vector3(0.16, 0.16, 1.05), crimson_mat)
		_visual.add_child(tip)
		var tail := SumiBuilder.make_box(Vector3(0.10, 0.10, 0.65), black_mat, Vector3(0.0, 0.0, 0.45))
		_visual.add_child(tail)

	if velocity.length_squared() > 0.01:
		_visual.rotation.y = atan2(-velocity.x, -velocity.z)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return

	if absf(curve_rate) > 0.001:
		velocity = velocity.rotated(Vector3.UP, curve_rate * delta)

	global_position += velocity * delta
	if _visual and velocity.length_squared() > 0.01:
		_visual.rotation.y = atan2(-velocity.x, -velocity.z)


func reflect(new_dir: Vector3) -> void:
	from_player = true
	parryable = false
	var speed := maxf(velocity.length() * 1.45, 22.0)
	var flat := Vector3(new_dir.x, 0.0, new_dir.z).normalized()
	if flat.length_squared() < 0.001:
		flat = -velocity.normalized()
	velocity = flat * speed
	damage *= 2.2
	_age = 0.0
	_hit_targets.clear()
	SumiBuilder.spawn_ink_burst(get_parent(), global_position, 10, true)


func _on_body_entered(body: Node3D) -> void:
	if not is_instance_valid(body):
		return
	var bid := body.get_instance_id()
	if bid in _hit_targets:
		return

	if from_player:
		if body.is_in_group("enemies") and body.has_method("take_damage"):
			_hit_targets.append(bid)
			body.take_damage(damage, velocity.normalized() * 6.5, true)
			SumiBuilder.spawn_ink_burst(get_parent(), global_position, 10, true)
			if not is_crescent:
				queue_free()
		elif body.is_in_group("destructible") and body.has_method("slice_cut"):
			body.slice_cut(velocity.normalized())
	else:
		if body.is_in_group("player") and body.has_method("receive_hit"):
			_hit_targets.append(bid)
			var blocked: bool = body.receive_hit(damage, global_position, parryable, self)
			if not blocked:
				SumiBuilder.spawn_ink_burst(get_parent(), global_position, 8, true)
				queue_free()
			return
	if body is StaticBody3D and not body.is_in_group("destructible"):
		SumiBuilder.spawn_ink_burst(get_parent(), global_position, 6, false)
		queue_free()
