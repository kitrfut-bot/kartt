extends Node
## Short original mono cues, generated once and mixed through the game's Effects bus.

const RATE := 12000
const CRACK := preload("res://art/audio/grenade.wav")
static var _ring: AudioStreamWAV
static var _clink: AudioStreamWAV
static var _rumble: AudioStreamWAV

func _ready() -> void:
	if _rumble or SFX._silent:
		return
	_ring = _cue(&"ring", 1.65)
	_clink = _cue(&"clink", 0.28)
	_rumble = _cue(&"rumble", 1.92)

static func _cue(kind: StringName, length: float) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.mix_rate = RATE
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	bytes.resize(roundi(length * RATE) * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var rumble := 0.0
	for i in bytes.size() / 2:
		var t := i / float(RATE)
		var sample := 0.0
		match kind:
			&"ring":
				sample = sin(TAU * t * 2233.0) * smoothstep(0.03, 0.18, t) * exp(-t * 2.4)
			&"clink":
				sample = (sin(t * 8973.0) * 0.42 + sin(t * 16935.0) * 0.3
					+ rng.randf_range(-0.28, 0.28)) * exp(-t * 19.0)
			&"rumble":
				rumble = lerpf(rumble, rng.randf_range(-1.0, 1.0), 0.084)
				var phase := TAU * (49.0 * t + 4.6 * (1.0 - exp(-22.0 * t)))
				sample = tanh((sin(phase) + sin(phase * 1.97) * 0.45) * exp(-t * 5.0)
					+ rumble * 3.8 * exp(-t * 2.85))
		bytes.encode_s16(i * 2, roundi(sample * 32000.0))
	sound.data = bytes
	return sound

func _play(stream: AudioStream, db: float, pitch := 1.0) -> void:
	if SFX._silent:
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.bus = SFX.EFFECTS
	voice.volume_db = db
	voice.pitch_scale = pitch
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

func pin() -> void:
	_play(_clink, -9.0)

func bounce(distance: float) -> void:
	if distance < 20.0:
		_play(_clink, -12.0 - distance, 0.42)

func explode(distance: float) -> void:
	var far := smoothstep(0.0, 48.0, distance)
	_play(_rumble, -2.0 - distance * 0.42, 1.0 - 0.2 * far)
	_play(CRACK, -3.0 - distance * 0.83, 0.96 - far * 0.32)
	if distance < 10.0:
		_play(_ring, -22.0 - distance * 1.5)
