extends Node3D
## Braços do motorista na cabine: ombros atrás da câmera e mãos presas ao volante.

const Human := preload("res://scripts/people/human.gd")

var wheel_center := Vector3.ZERO     # no referencial do carro
var wheel_radius := 0.19
var _human: Node3D

func _ready() -> void:
	_human = Human.new()
	add_child(_human)
	_human.anim.stop()
	for mesh: MeshInstance3D in _human.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 0.0
		mesh.extra_cull_margin = 4.0
	var sk: Skeleton3D = _human.skeleton
	sk.reset_bone_poses()
	var head := sk.find_bone("Bip01 Head")
	sk.set_bone_pose_scale(head, Vector3.ONE * 0.001)

## Põe os ombros no lugar e gira as mãos junto com o volante.
func hold(eye: Vector3, steer: float) -> void:
	var sk: Skeleton3D = _human.skeleton
	var shoulder := sk.find_bone("Bip01 L UpperArm")
	var height := _human.to_local(sk.global_transform * sk.get_bone_global_rest(shoulder).origin).y
	_human.position = Vector3(eye.x, eye.y - 0.27 - height, eye.z - 0.1)
	for side in [["L", 1.0], ["R", -1.0]]:
		var angle: float = steer * side[1]
		var grip := Vector3(side[1] * cos(angle) * wheel_radius, sin(angle) * wheel_radius + wheel_radius * 0.25, 0)
		grip.y = sin(steer * side[1]) * wheel_radius + 0.03
		_reach(sk, side[0], wheel_center + grip, side[1])

## Cinemática inversa de dois ossos (braço e antebraço).
func _reach(sk: Skeleton3D, side: String, target: Vector3, sign_x: float) -> void:
	var upper := sk.find_bone("Bip01 %s UpperArm" % side)
	var fore := sk.find_bone("Bip01 %s Forearm" % side)
	var hand := sk.find_bone("Bip01 %s Hand" % side)
	if upper < 0 or fore < 0 or hand < 0:
		return
	for bone in [upper, fore, hand]:
		sk.reset_bone_pose(bone)
	var to_sk := sk.global_transform.affine_inverse() * (get_parent() as Node3D).global_transform
	var goal := to_sk * target
	var pole := to_sk.basis * Vector3(sign_x * 0.6, -1.0, -0.2)
	var a := sk.get_bone_global_pose(upper).origin
	var l1 := a.distance_to(sk.get_bone_global_pose(fore).origin)
	var l2 := sk.get_bone_global_pose(fore).origin.distance_to(sk.get_bone_global_pose(hand).origin)
	var line := goal - a
	var d := clampf(line.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.005)
	var dir := line.normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var elbow := a + dir * x + bend * sqrt(maxf(0.0, l1 * l1 - x * x))
	_aim(sk, upper, fore, elbow)
	_aim(sk, fore, hand, a + dir * d)

func _aim(sk: Skeleton3D, bone: int, child: int, target: Vector3) -> void:
	var pose := sk.get_bone_global_pose(bone)
	var from := (sk.get_bone_global_pose(child).origin - pose.origin).normalized()
	var to := (target - pose.origin).normalized()
	var turn := Quaternion(from, to)
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(bone, parent.inverse() * turn * pose.basis.get_rotation_quaternion())
