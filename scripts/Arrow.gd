extends RigidBody3D
## Flecha física: voa em arco real (gravidade), gira para acompanhar a
## velocidade, e finca no primeiro obstáculo/alvo/inimigo que atingir.

## Tempo máximo de vida, mesmo sem acertar nada. Sem isso, uma flecha que
## erra tudo e cai fora do cenário fica pra sempre na cena (vazamento).
@export var max_lifetime: float = 20.0
## Depois de fincar, some em alguns segundos pra não acumular na cena.
@export var stuck_lifetime: float = 12.0
## Abaixo dessa altura a flecha caiu do mapa e é descartada na hora.
@export var kill_plane_y: float = -30.0

var _stuck := false
var _age: float = 0.0
var damage: int = 20
## Flechas extras do leque (e o 2º inimigo atravessado) não contam na precisão nem no combo.
var is_extra: bool = false
var pierce: int = 0
var burn_level: int = 0
var _already_hit: Array = []
var _last_tip: Vector3 = Vector3.INF

var hit_effect_scene: PackedScene = preload("res://scenes/entities/HitEffect.tscn")

@onready var tip_sensor: Area3D = $TipSensor
@onready var mesh_root: Node3D = $MeshRoot
@onready var trail: GPUParticles3D = $Trail

func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	body_entered.connect(_on_body_entered)
	tip_sensor.area_entered.connect(_on_tip_area_entered)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= max_lifetime:
		queue_free()
		return
	if _stuck:
		return
	if global_position.y < kill_plane_y:
		queue_free() # caiu fora do mundo
		return
	if linear_velocity.length() > 0.5:
		look_at(global_position + linear_velocity.normalized(), Vector3.UP if abs(linear_velocity.normalized().dot(Vector3.UP)) < 0.99 else Vector3.FORWARD)
	_sweep_tip()

## No tiro mais forte a flecha anda ~70 cm por quadro e podia pular por cima de
## uma cabeça sem encostar. Este raio confere o trecho entre um quadro e outro.
func _sweep_tip() -> void:
	var tip: Vector3 = tip_sensor.global_position
	if _last_tip != Vector3.INF:
		var query := PhysicsRayQueryParameters3D.create(_last_tip, tip, 24)
		query.collide_with_areas = true
		query.collide_with_bodies = false
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider is Area3D:
			_on_tip_area_entered(hit.collider)
	_last_tip = tip

func launch(from: Vector3, velocity: Vector3) -> void:
	global_position = from
	linear_velocity = velocity
	if trail:
		trail.emitting = true # o rastro nunca chegava a ligar antes
	if velocity.length() > 0.1:
		look_at(from + velocity.normalized(), Vector3.UP if abs(velocity.normalized().dot(Vector3.UP)) < 0.99 else Vector3.FORWARD)

func _on_body_entered(body: Node) -> void:
	if _stuck:
		return
	if body is RigidBody3D or body.is_in_group("arrow"):
		return
	Audio.play("impact_wood", -4.0, randf_range(0.9, 1.1))
	_stick_to(body)

func _on_tip_area_entered(area: Area3D) -> void:
	if _stuck:
		return
	if area.is_in_group("target_zone"):
		var target = area.get_parent()
		if target and target.has_method("register_hit"):
			target.register_hit(tip_sensor.global_position)
		Audio.play("impact_wood", -2.0, randf_range(0.95, 1.1))
		_spawn_hit_effect(tip_sensor.global_position)
		_stick_to(area)
	elif area.is_in_group("enemy_hitbox"):
		var enemy = area.get_parent()
		if enemy == null or enemy in _already_hit:
			return
		_already_hit.append(enemy)
		var is_headshot: bool = area.name == "Head"
		if enemy and enemy.has_method("take_damage"):
			if burn_level > 0 and enemy.has_method("burn"):
				enemy.burn(burn_level)
			enemy.take_damage(damage, is_headshot)
		if enemy.is_in_group("orb"):
			GameState.register_hit(15, "Esfera desfeita", not is_extra and _already_hit.size() == 1)
			_spawn_hit_effect(tip_sensor.global_position)
			return
		GameState.register_hit(50 if is_headshot else 20, "Cabeça!" if is_headshot else "Acerto", not is_extra and _already_hit.size() == 1)
		Audio.play("impact_flesh", -2.0, randf_range(0.9, 1.15))
		_spawn_hit_effect(tip_sensor.global_position)
		if pierce > 0:
			pierce -= 1
			return
		_stick_to(area)

func _spawn_hit_effect(at_position: Vector3) -> void:
	var fx := hit_effect_scene.instantiate()
	get_tree().current_scene.add_child(fx)
	fx.global_position = at_position

func _stick_to(body: Node) -> void:
	_stuck = true
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	set_collision_layer_value(3, false)
	set_collision_mask_value(1, false)
	tip_sensor.set_deferred("monitoring", false)
	if trail:
		trail.emitting = false
	# Gruda visualmente no objeto atingido, seguindo-o se ele se mover (alvo pendular, inimigo).
	# Reparentar precisa ser adiado: estamos dentro de um callback de física,
	# e mexer na árvore de nós agora seria inseguro.
	if body is Node3D and is_instance_valid(body):
		call_deferred("_reparent_to", body)
	# Some segundos depois some, pra não acumular infinitas flechas na cena.
	# process_always=false: o contador congela junto com o jogo na pausa.
	get_tree().create_timer(stuck_lifetime, false).timeout.connect(func():
		if is_instance_valid(self):
			queue_free()
	)

func _reparent_to(body: Node) -> void:
	if not is_instance_valid(self) or not is_instance_valid(body):
		return
	# Se o alvo está saindo da cena (inimigo que acabou de morrer), não vale
	# a pena grudar nele — seríamos apagados junto no meio da operação.
	if body.is_queued_for_deletion() or not body.is_inside_tree():
		return
	var xform := global_transform
	var parent := get_parent()
	if parent:
		parent.remove_child(self)
	body.add_child(self)
	global_transform = xform
