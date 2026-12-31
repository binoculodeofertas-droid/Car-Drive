extends Node3D
## Pessoa animada (avatares Microsoft Rocketbox, licença MIT).

const CIVILIANS := ["Male_Adult_01", "Female_Adult_01", "Male_Adult_08", "Female_Adult_04", "Business_Male_01", "Female_Adult_07"]
const HERO := "Male_Adult_05"

var model := HERO
var skeleton: Skeleton3D
var anim: AnimationPlayer
var _playing := ""

static var _materials := {}
static var _libraries := {}

func _ready() -> void:
	var body: Node = load("res://assets/people/%s/%s.fbx" % [model, model]).instantiate()
	add_child(body)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, _material(mesh.mesh.surface_get_material(i).resource_name))
		mesh.visibility_range_end = 110.0
	for old in body.find_children("*", "AnimationPlayer", true, false):
		old.free()
	anim = AnimationPlayer.new()
	body.add_child(anim)
	anim.add_animation_library("", _library("f" if model.begins_with("Female") else "m"))
	play("idle")

func play(name: String, speed := 1.0) -> void:
	anim.speed_scale = speed
	if _playing != name:
		_playing = name
		anim.play(name, 0.25)

func _material(name: String) -> StandardMaterial3D:
	var key := model + "/" + name
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		var base := "res://assets/people/%s/%s_" % [model, name]
		if ResourceLoader.exists(base + "color.png"):
			# Cabelo e cílios usam recorte por transparência.
			mat.albedo_texture = load(base + "color.png")
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		else:
			mat.albedo_texture = load(base + "color.jpg")
		if ResourceLoader.exists(base + "normal.jpg"):
			mat.normal_enabled = true
			mat.normal_texture = load(base + "normal.jpg")
		mat.roughness = 0.85
		_materials[key] = mat
	return _materials[key]

## Junta parado, andando e correndo, sem o deslocamento da raiz.
static func _library(sex: String) -> AnimationLibrary:
	if not _libraries.has(sex):
		var library := AnimationLibrary.new()
		var files := {"idle": sex + "_idle_neutral_01", "walk": sex + "_walk_neutral_01", "run": "m_run_neutral_01"}
		for name in files:
			var scene: Node = load("res://assets/people/anim/%s.fbx" % files[name]).instantiate()
			var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
			var clip: Animation = player.get_animation(player.get_animation_list()[0]).duplicate()
			for t in range(clip.get_track_count() - 1, -1, -1):
				var path := str(clip.track_get_path(t))
				if not path.begins_with("Skeleton3D:") or path.ends_with("Footsteps"):
					clip.remove_track(t)
				elif clip.track_get_type(t) == Animation.TYPE_POSITION_3D and (path.ends_with(":Bip01") or path.ends_with("Bip01 Pelvis")):
					# Mantém o sobe e desce, tira o avanço: quem anda é o código.
					var first: Vector3 = clip.track_get_key_value(t, 0)
					for k in clip.track_get_key_count(t):
						var v: Vector3 = clip.track_get_key_value(t, k)
						if path.ends_with(":Bip01"):
							v.x = first.x
							v.z = first.z
						clip.track_set_key_value(t, k, v)
			clip.loop_mode = Animation.LOOP_LINEAR
			library.add_animation(name, clip)
			scene.free()
		_libraries[sex] = library
	return _libraries[sex]
