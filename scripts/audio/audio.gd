extends Node
## Motor por RPM, pneus, batidas e sons gerados em código (sirene, água, chuva).

var engine: AudioStreamPlayer
var skid: AudioStreamPlayer
var crash: AudioStreamPlayer
var siren: AudioStreamPlayer
var water: AudioStreamPlayer
var rain: AudioStreamPlayer

func _ready() -> void:
	engine = _ogg("engine", true)
	skid = _ogg("skid", true)
	crash = _ogg("impact", false)
	siren = _make(func(t: float) -> float:
		return sin(TAU * (750.0 * t - 250.0 * sin(PI * t) / PI)), 2.0)
	var noise := RandomNumberGenerator.new()
	water = _make(func(_t: float) -> float: return noise.randf_range(-0.6, 0.6), 1.0)
	rain = _make(func(_t: float) -> float:
		return noise.randf_range(-0.25, 0.25) + (0.6 if noise.randf() < 0.004 else 0.0), 2.0)
	for p in [engine, skid, siren, water, rain]:
		p.volume_db = -80.0
		p.play()

func _ogg(file: String, loop: bool) -> AudioStreamPlayer:
	var stream: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % file)
	stream.loop = loop
	return _make(stream)

func _make(source, seconds := 0.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if source is Callable:
		var rate := 22050
		var bytes := PackedByteArray()
		bytes.resize(int(rate * seconds) * 2)
		for i in int(rate * seconds):
			bytes.encode_s16(i * 2, int(clampf(source.call(float(i) / rate), -1, 1) * 12000))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = rate
		wav.data = bytes
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(rate * seconds)
		player.stream = wav
	else:
		player.stream = source
	add_child(player)
	return player

func set_volume(level: int) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(level / 10.0))

func hit(strength: float) -> void:
	crash.volume_db = linear_to_db(strength)
	crash.play()

func update(car: VehicleBody3D, paused: bool, siren_on: bool, water_on: bool, raining: bool) -> void:
	var heavy: float = clampf(car.mass / 8000.0, 0.0, 1.0)
	engine.pitch_scale = maxf(0.2, 0.45 + car.rpm / 3800.0 - heavy * 0.3)
	engine.volume_db = -80.0 if paused else lerpf(-14.0, -4.0, car.throttle)
	skid.volume_db = -8.0 if car.skidding and not paused else -80.0
	siren.volume_db = -12.0 if siren_on and not paused else -80.0
	water.volume_db = -10.0 if water_on and not paused else -80.0
	rain.volume_db = -12.0 if raining and not paused else -80.0
