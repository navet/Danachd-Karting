class_name DriverProfile
extends RefCounted

const PALETTE := {
	"Pearl": Color("fff6e4"), "Orange": Color("ff6112"), "Navy": Color("0b2945"),
	"Sky": Color("36bcff"), "Scarlet": Color("ed263b"), "Mint": Color("38ddb0"),
	"Lime": Color("c3ef37"), "Violet": Color("8957eb"), "Black": Color("151921")
}
const LIMIT := 16
var driver_name := "HMT Racing"
var number := 42
var shell := "Pearl"
var stripe := "Orange"
var path := ""

func _init(file := "") -> void:
	path = file
	var config := ConfigFile.new()
	if path.is_empty() or not FileAccess.file_exists(path) or config.load(path) != OK:
		return
	var saved: Variant = config.get_value("driver", "name", driver_name)
	if saved is String and not saved.strip_edges().is_empty() and not saved.contains("\n"):
		driver_name = saved.strip_edges().left(LIMIT)
	saved = config.get_value("driver", "number", number)
	if saved is int and saved >= 1 and saved <= 99:
		number = saved
	for key in ["shell", "stripe"]:
		saved = config.get_value("driver", key, get(key))
		if saved is String and PALETTE.has(saved):
			set(key, saved)

func copy() -> DriverProfile:
	var draft := DriverProfile.new()
	draft.path = path
	draft.driver_name = driver_name
	draft.number = number
	draft.shell = shell
	draft.stripe = stripe
	return draft

func save() -> bool:
	if path.is_empty():
		return true
	var config := ConfigFile.new()
	config.set_value("driver", "name", driver_name)
	config.set_value("driver", "number", number)
	config.set_value("driver", "shell", shell)
	config.set_value("driver", "stripe", stripe)
	var temp := "%s.%d.tmp" % [path, OS.get_process_id()]
	if config.save(temp) == OK and DirAccess.rename_absolute(temp, path) == OK:
		return true
	if FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	return false
