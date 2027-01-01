extends Node

var master_volume := 0.8
var effects_volume := 0.8

func _ready() -> void:
	_apply_volumes()

func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_volumes()

func set_effects_volume(value: float) -> void:
	effects_volume = clampf(value, 0.0, 1.0)

func _apply_volumes() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))

func play_ui_click() -> void:
	_play_tone(620.0, 0.045)

func play_mission_complete() -> void:
	_play_tone(880.0, 0.12)

func _play_tone(frequency: float, duration: float) -> void:
	if effects_volume <= 0.001 or master_volume <= 0.001:
		return
	var player := AudioStreamPlayer.new()
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 22050.0
	generator.buffer_length = maxf(duration + 0.05, 0.1)
	player.stream = generator
	player.volume_linear = effects_volume
	add_child(player)
	player.play()
	var playback := player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		player.queue_free()
		return
	for i in range(int(22050.0 * duration)):
		var sample := sin(TAU * frequency * float(i) / 22050.0) * 0.12
		playback.push_frame(Vector2(sample, sample))
	await get_tree().create_timer(duration + 0.1).timeout
	if is_instance_valid(player):
		player.queue_free()
