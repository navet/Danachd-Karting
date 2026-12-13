extends RefCounted

const LETTERS := " ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-.'"
var draft: DriverProfile
var editing := false
var cursor := 0
var original := ""
var message := ""
var rear_view := false
var replace_on_type := false

func open(profile: DriverProfile) -> void:
	draft = profile.copy()
	rear_view = false
	editing = false
	message = ""

func begin_name() -> void:
	original = draft.driver_name
	cursor = 0
	editing = true
	replace_on_type = true
	message = ""

func change(key: String, step: int) -> void:
	if key == "number":
		draft.number = posmod(draft.number-1+step, 99)+1
	else:
		var colours := DriverProfile.PALETTE.keys()
		draft.set(key, colours[posmod(colours.find(draft.get(key))+step, colours.size())])

func name_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	var value := draft.driver_name
	var key: Key = event.keycode if event is InputEventKey else KEY_NONE
	if event.is_action_pressed("ui_cancel"):
		draft.driver_name = original
		editing = false
		return
	if key in [KEY_ENTER, KEY_KP_ENTER] or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A):
		draft.driver_name = value.strip_edges() if not value.strip_edges().is_empty() else original
		editing = false
		return
	if event.is_action_pressed("ui_left", true):
		cursor = maxi(0, cursor-1)
	elif event.is_action_pressed("ui_right", true):
		cursor = mini(value.length(), cursor+1)
	elif event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		if cursor == DriverProfile.LIMIT:
			cursor -= 1
		var index := LETTERS.find(value.substr(cursor, 1)) if cursor < value.length() else 0
		var step := 1 if event.is_action_pressed("ui_up", true) else -1
		if cursor < value.length():
			value = value.erase(cursor, 1)
		value = value.insert(cursor, LETTERS[posmod(index+step, LETTERS.length())])
	elif key == KEY_DELETE or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X):
		cursor = mini(cursor, maxi(0, value.length()-1))
		if not value.is_empty():
			value = value.erase(cursor, 1)
	elif key == KEY_BACKSPACE and cursor > 0:
		cursor -= 1
		value = value.erase(cursor, 1)
	elif event is InputEventKey and event.ctrl_pressed and key == KEY_A:
		value = ""
		cursor = 0
	elif event is InputEventKey and event.unicode >= 32 and not event.ctrl_pressed:
		if replace_on_type:
			value = ""
		if value.length() < DriverProfile.LIMIT:
			value = value.insert(cursor, String.chr(event.unicode))
			cursor += 1
	else:
		return
	replace_on_type = false
	draft.driver_name = value
