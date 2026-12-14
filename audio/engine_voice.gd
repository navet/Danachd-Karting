extends Node

# One combustion pulse per revolution. Match pitch across overlapping bands.
const LOOPS := [preload("res://audio/bambino/idle.wav"), preload("res://audio/bambino/drive.wav"),
	preload("res://audio/bambino/power.wav"), preload("res://audio/bambino/overrun.wav")]
const BASE_HZ := [38.0, 80.0, 146.0, 110.0]
var voices: Array[AudioStreamPlayer] = []
var frequency := 38.0
var load_amount := 0.0
var gain := 0.0
var variation := 1.0
var offset := 0.0

func _ready() -> void:
	set_process(DisplayServer.get_name() != "headless")
	var seed_value: int = str(get_parent().name).hash()
	offset = (seed_value%191)*0.01
	variation = 0.985 + (seed_value%31)*0.001
	for stream in LOOPS:
		var voice := AudioStreamPlayer.new()
		voice.stream = stream
		voice.volume_db = -80
		add_child(voice)
		voices.append(voice)

func reset() -> void:
	frequency = 38
	load_amount = 0
	gain = 0
	for voice in voices:
		voice.stop()

func update_tone(dt: float, speed_ratio: float, throttle: float, brake: float) -> Vector4:
	var gas := throttle*(1.0-brake)
	load_amount = lerpf(load_amount, gas, 1.0-exp(-dt*17))
	# Clutch slip allows the engine to pick up before road speed catches up.
	var coupled := 155.0*speed_ratio + 6.0*load_amount
	var target := maxf(coupled, 38.0 + (26.0 + 39.0*speed_ratio)*load_amount)
	frequency = lerpf(frequency, target, 1.0-exp(-dt*12))
	var rolling := smoothstep(42.0, 65.0, frequency)
	var high := smoothstep(95.0, 132.0, frequency)
	var coast := (1.0-load_amount)*smoothstep(55.0, 84.0, frequency)
	var pulling := rolling*(1.0-coast)*(0.58+0.42*load_amount)
	return Vector4((1-rolling)*0.55, pulling*(1-high), pulling*high, coast*0.62)

func _process(dt: float) -> void:
	var kart := get_parent() as PlayerKart
	var camera := get_viewport().get_camera_3d()
	var focus: PlayerKart = camera.get("target") if camera else null
	if not focus or not kart.visible or focus.engine_volume <= 0:
		if gain > 0:
			reset()
		return
	var nearby := 1.0
	if kart != focus:
		var distance := kart.position.distance_to(focus.position)
		nearby = 0.22*(1.0-smoothstep(2, 24, distance))
		if nearby == 0 and gain < 0.001:
			if gain > 0:
				reset()
			return
	var speed := kart.velocity.length()/kart.setup.top_speed_mps
	var mix := update_tone(dt, speed, kart.engine_throttle, kart.engine_brake)
	gain = lerpf(gain, nearby*focus.engine_volume*0.42, 1.0-exp(-dt*12))
	for i in voices.size():
		var voice := voices[i]
		voice.pitch_scale = clampf(frequency*variation/BASE_HZ[i], 0.45, 2.05)
		voice.volume_linear = gain*mix[i]
		if not voice.playing:
			voice.play(offset)
