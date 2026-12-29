extends Node3D
## Esfera de magia lançada pelo Feiticeiro e pelo Guardião. Voa em linha reta
## (dá pra desviar andando de lado), some na parede e pode ser derrubada a flechadas.

var direction: Vector3 = Vector3.FORWARD
var speed: float = 8.5
var damage: int = 10
var _age: float = 0.0
var _player: Node3D = null

func _ready() -> void:
	add_to_group("orb")
	_player = get_tree().get_first_node_in_group("player")
	var mesh := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.2
	ball.height = 0.4
	ball.radial_segments = 12
	ball.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 1.0, 0.75)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 1.0, 0.6)
	mat.emission_energy_multiplier = 3.0
	ball.material = mat
	mesh.mesh = ball
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)

	# Mesmo grupo/camada das hitboxes dos inimigos: a flecha acerta sem código extra.
	var area := Area3D.new()
	area.name = "OrbHitbox"
	area.collision_layer = 16
	area.collision_mask = 0
	area.add_to_group("enemy_hitbox")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.34
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age > 7.0 or GameState.is_game_over:
		queue_free()
		return
	var next: Vector3 = global_position + direction * speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next, 1)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		queue_free()
		return
	global_position = next
	scale = Vector3.ONE * (1.0 + sin(_age * 18.0) * 0.12)
	if is_instance_valid(_player):
		# distância até o corpo do jogador (uma coluna de 0,3 m a 1,7 m de altura)
		var body: Vector3 = _player.global_position
		body.y += clampf(global_position.y - body.y, 0.3, 1.7)
		if global_position.distance_to(body) < 0.55:
			GameState.take_damage(damage)
			queue_free()

## Chamado pela flecha.
func take_damage(_amount: int, _is_headshot: bool) -> void:
	Audio.play("orb", -4.0, 1.6)
	queue_free()
