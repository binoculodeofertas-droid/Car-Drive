extends Node

signal state_changed(playing: bool)

var player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var generator: AudioStreamGenerator
var playing := false
var phase := 0.0
var beat := 0.0

func _ready() -> void:
	generator = AudioStreamGenerator.new()
	generator.mix_rate = 22050
	generator.buffer_length = 0.25
	player = AudioStreamPlayer.new()
	player.stream = generator
	player.volume_db = -9.0
	add_child(player)

func set_playing(value: bool) -> void:
	playing = value
	if playing:
		player.play()
		playback = player.get_stream_playback() as AudioStreamGeneratorPlayback
	else:
		player.stop()
	state_changed.emit(playing)

func toggle() -> void:
	set_playing(not playing)

func _process(_delta: float) -> void:
	if not playing or playback == null:
		return
	var frames := playback.get_frames_available()
	for i in frames:
		phase += 1.0 / generator.mix_rate
		beat += 1.0 / generator.mix_rate
		if beat >= 0.5:
			beat -= 0.5
		var kick := exp(-beat * 18.0) * sin(TAU * 65.0 * phase) * 0.14
		var bass_note: float = [55.0, 55.0, 73.42, 65.41][int(floor(phase * 2.0)) % 4]
		var bass := sin(TAU * bass_note * phase) * 0.055
		var lead := sin(TAU * bass_note * 4.0 * phase) * 0.012
		playback.push_frame(Vector2(kick + bass + lead, kick + bass + lead))
