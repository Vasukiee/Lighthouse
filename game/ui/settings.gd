class_name SettingsScreen
extends Control
## Le impostazioni. Chi la usa imposta `values` prima di aggiungerla, applica i valori
## a ogni `changed` e li scrive nel profilo a ogni `released`.

signal changed(values: Dictionary)
## Il dito ha lasciato il comando: il valore è quello definitivo.
signal released
signal closed

const DEFAULTS := {volume = 0.8, vibration = true, fewer_flashes = false}

## {volume: float da 0 a 1, vibration: bool, fewer_flashes: bool}.
var values := DEFAULTS.duplicate()


func _ready() -> void:
	%Title.text = Db.text("impostazioni.titolo")
	%VibrationTitle.text = Db.text("impostazioni.vibrazione")
	%VibrationNote.text = Db.text("impostazioni.vibrazione.nota")
	%FlashesTitle.text = Db.text("impostazioni.lampi")
	%FlashesNote.text = Db.text("impostazioni.lampi.nota")
	%Close.text = Db.text("impostazioni.chiudi")
	%Volume.value = values.volume * 100.0
	%Vibration.button_pressed = values.vibration
	%Flashes.button_pressed = values.fewer_flashes
	_refresh()
	%Volume.value_changed.connect(func(value: float) -> void: _change("volume", value / 100.0))
	%Volume.drag_ended.connect(func(_moved: bool) -> void: released.emit())
	%Vibration.toggled.connect(func(on: bool) -> void: _change("vibration", on))
	%Flashes.toggled.connect(func(on: bool) -> void: _change("fewer_flashes", on))
	for button: Button in [%Vibration, %Flashes]:
		button.toggled.connect(func(_on: bool) -> void: released.emit())
	%Close.pressed.connect(closed.emit)


## Le impostazioni salvate; al posto di ciò che manca o non è valido, il valore iniziale.
static func read(saved: Dictionary) -> Dictionary:
	var result := DEFAULTS.duplicate()
	for key: String in DEFAULTS:
		if typeof(saved.get(key)) == typeof(DEFAULTS[key]):
			result[key] = saved[key]
	result.volume = clampf(result.volume, 0.0, 1.0) if is_finite(result.volume) else DEFAULTS.volume
	return result


func _change(key: String, value: Variant) -> void:
	values[key] = value
	_refresh()
	changed.emit(values)


func _refresh() -> void:
	%VolumeTitle.text = Db.text("impostazioni.volume") % roundi(values.volume * 100.0)
	for button: Button in [%Vibration, %Flashes]:
		button.text = Db.text("impostazioni.si" if button.button_pressed else "impostazioni.no")
