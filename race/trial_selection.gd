extends RefCounted

const LAYOUTS := {"larkhall_track_a": "Track A", "larkhall_reverse": "Reverse"}
const CLASSES := {"bambino": "Bambino", "honda_cadet": "Honda Cadet"}
var layout_id := "larkhall_track_a"
var class_id := "bambino"
var original_record: String
var bambino_speed: float
var bambino_drive: float

func bind(race: Node3D) -> void:
	original_record = race.timing.record_path
	bambino_speed = race.kart.setup.top_speed_mps
	bambino_drive = race.kart.setup.drive_mps2

func record_file(layout: String, kart_class: String) -> String:
	# Keep the original PB and ghost in place. Honour isolated test paths too.
	if layout == "larkhall_track_a" and kart_class == "bambino":
		return original_record
	if original_record == "user://larkhall_track_a_pb.cfg":
		return "user://%s_%s_pb.cfg" % [layout, kart_class]
	return "%s.%s_%s.cfg" % [original_record, layout, kart_class]

func select(race: Node3D, layout: String, kart_class: String) -> bool:
	if not LAYOUTS.has(layout) or not CLASSES.has(kart_class):
		return false
	if layout == layout_id and kart_class == class_id:
		return true
	if race.timing.save_failed:
		return false
	layout_id = layout
	class_id = kart_class
	race.track.select_direction(layout_id == "larkhall_reverse")
	# Preview tune only. Share the live handling overrides until the dedicated
	# Cadet model and measured power delivery arrive in milestone 10.
	var cadet := class_id == "honda_cadet"
	race.kart.setup.top_speed_mps = 72.0 / 3.6 if cadet else bambino_speed
	race.kart.setup.drive_mps2 = 9.0 if cadet else bambino_drive
	race.timing.select_record(record_file(layout_id, class_id))
	race.get_node("Ghost").hide()
	return true

func layout_name() -> String:
	return LAYOUTS[layout_id]

func class_label() -> String:
	return CLASSES[class_id]
