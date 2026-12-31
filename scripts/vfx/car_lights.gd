extends Node3D
## Faróis, luzes de freio e setas: brilhos aditivos presos ao carro.

var half_length := 2.3
var half_width := 0.72
var _tail: Array[MeshInstance3D] = []
var _head: Array[MeshInstance3D] = []
var _turn: Array[MeshInstance3D] = []

static var _cache := {}

static func glow(color: Color, size: float) -> MeshInstance3D:
	var key := "%s%f" % [color.to_html(), size]
	if not _cache.has(key):
		var gradient := Gradient.new()
		gradient.set_color(0, Color.WHITE)
		gradient.set_color(1, Color(1, 1, 1, 0))
		var dot := GradientTexture2D.new()
		dot.gradient = gradient
		dot.fill = GradientTexture2D.FILL_RADIAL
		dot.fill_from = Vector2(0.5, 0.5)
		dot.fill_to = Vector2(1.0, 0.5)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_color = color
		mat.albedo_texture = dot
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * size
		quad.material = mat
		_cache[key] = quad
	var node := MeshInstance3D.new()
	node.mesh = _cache[key]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _add(list: Array[MeshInstance3D], color: Color, size: float, pos: Vector3) -> void:
	var node := glow(color, size)
	node.position = pos
	node.visible = false
	add_child(node)
	list.append(node)

func _ready() -> void:
	for side in [1.0, -1.0]:
		_add(_tail, Color(1.0, 0.08, 0.04), 0.55, Vector3(side * half_width, 0.8, -half_length - 0.04))
		_add(_head, Color(1.0, 0.95, 0.8), 0.7, Vector3(side * half_width, 0.7, half_length + 0.04))
	# Ordem: esquerda (frente, trás), direita (frente, trás). +X é a esquerda.
	for side in [1.0, -1.0]:
		for end in [half_length, -half_length]:
			_add(_turn, Color(1.0, 0.6, 0.05), 0.45, Vector3(side * (half_width + 0.14), 0.75, end))

## turn: 1 esquerda, -1 direita, 0 nenhuma.
func show_state(braking: bool, night: bool, turn: int) -> void:
	for node in _tail:
		node.visible = braking or night
		node.scale = Vector3.ONE * (1.0 if braking else 0.55)
	for node in _head:
		node.visible = night
	var blink := (Time.get_ticks_msec() / 350) % 2 == 0
	for k in _turn.size():
		_turn[k].visible = blink and turn == (1 if k < 2 else -1)
