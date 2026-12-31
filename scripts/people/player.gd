extends CharacterBody3D
## Personagem do jogador a pé.

const Human := preload("res://scripts/people/human.gd")

var heading := 0.0
var walk := 0.0      # -1 volta, 1 avança
var turn := 0.0
var running := false
var human: Node3D

func _ready() -> void:
	collision_mask = 1
	collision_layer = 2
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	human = Human.new()
	add_child(human)

func place(pos: Vector3, yaw: float) -> void:
	heading = yaw
	global_position = pos
	rotation.y = yaw
	velocity = Vector3.ZERO
	reset_physics_interpolation()

func _physics_process(delta: float) -> void:
	heading += turn * 2.6 * delta
	rotation.y = heading
	var speed := (5.2 if running else 1.9) * walk * (1.0 if walk > 0 else 0.6)
	var forward := Vector3(sin(heading), 0, cos(heading))
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - 12.0 * delta
	move_and_slide()
	if absf(walk) < 0.1:
		human.play("idle")
	elif running and walk > 0:
		human.play("run")
	else:
		human.play("walk", 1.3 if walk > 0 else -0.9)
