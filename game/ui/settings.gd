class_name SettingsScreen
extends Control
## Le impostazioni, e il tutorial per chi lo vuole rileggere. Chi la usa imposta `values` e `in_match` prima di
## aggiungerla, applica i valori a ogni `changed` e li scrive nel profilo a ogni `released`.

signal changed(values: Dictionary)
## Il dito ha lasciato il comando: il valore è quello definitivo.
signal released
signal closed
## Come in MenuScreen: sotto il dito ci sono di nuovo le impostazioni.
signal tutorial_closed(seen: bool)

const DEFAULTS := {volume = 0.8, music = 0.8, vibration = true, fewer_flashes = false, updates = true}

## {volume e music: float da 0 a 1, vibration: bool, fewer_flashes: bool, updates: bool}.
var values := DEFAULTS.duplicate()
## Vero se sotto c'è una partita in pausa: allora il tutorial non si propone.
var in_match := false


func _ready() -> void:
	%Title.text = Db.text("impostazioni.titolo")
	%VibrationTitle.text = Db.text("impostazioni.vibrazione")
	%VibrationNote.text = Db.text("impostazioni.vibrazione.nota")
	%FlashesTitle.text = Db.text("impostazioni.lampi")
	%FlashesNote.text = Db.text("impostazioni.lampi.nota")
	%UpdatesTitle.text = Db.text("impostazioni.aggiornamenti")
	%UpdatesNote.text = Db.text("impostazioni.aggiornamenti.nota")
	%HowTo.text = Db.text("menu.tutorial")
	%HowTo.visible = not in_match
	%Close.text = Db.text("impostazioni.chiudi")
	%Volume.value = values.volume * 100.0
	%Music.value = values.music * 100.0
	%Vibration.button_pressed = values.vibration
	%Flashes.button_pressed = values.fewer_flashes
	%Updates.button_pressed = values.updates
	_refresh()
	%Volume.value_changed.connect(func(value: float) -> void: _change("volume", value / 100.0))
	%Volume.drag_ended.connect(func(_moved: bool) -> void: released.emit())
	%Music.value_changed.connect(func(value: float) -> void: _change("music", value / 100.0))
	%Music.drag_ended.connect(func(_moved: bool) -> void: released.emit())
	%Vibration.toggled.connect(func(on: bool) -> void: _change("vibration", on))
	%Flashes.toggled.connect(func(on: bool) -> void: _change("fewer_flashes", on))
	%Updates.toggled.connect(func(on: bool) -> void: _change("updates", on))
	for button: Button in [%Vibration, %Flashes, %Updates]:
		button.toggled.connect(func(_on: bool) -> void: released.emit())
	%HowTo.pressed.connect(%Tutorial.open)
	%Tutorial.finished.connect(tutorial_closed.emit.bind(true))
	%Tutorial.dismissed.connect(tutorial_closed.emit.bind(false))
	%Close.pressed.connect(closed.emit)


## Il gesto "indietro" mentre si legge il tutorial. Falso se non è aperto.
func go_back() -> bool:
	if not %Tutorial.visible:
		return false
	%Tutorial.go_back()
	return true


## Le impostazioni salvate; al posto di ciò che manca o non è valido, il valore iniziale.
static func read(saved: Dictionary) -> Dictionary:
	var result := DEFAULTS.duplicate()
	for key: String in DEFAULTS:
		if typeof(saved.get(key)) == typeof(DEFAULTS[key]):
			result[key] = saved[key]
	for key: String in ["volume", "music"]:
		result[key] = clampf(result[key], 0.0, 1.0) if is_finite(result[key]) else DEFAULTS[key]
	return result


func _change(key: String, value: Variant) -> void:
	values[key] = value
	_refresh()
	changed.emit(values)


func _refresh() -> void:
	%VolumeTitle.text = Db.text("impostazioni.volume") % roundi(values.volume * 100.0)
	%MusicTitle.text = Db.text("impostazioni.musica") % roundi(values.music * 100.0)
	for button: Button in [%Vibration, %Flashes, %Updates]:
		button.text = Db.text("impostazioni.si" if button.button_pressed else "impostazioni.no")
