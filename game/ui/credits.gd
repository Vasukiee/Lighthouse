class_name CreditsScreen
extends Control
## I titoli di coda: salgono piano dal mare, uno sotto l'altro. L'ultima riga arriva da sola, dopo una pausa, e resta.
## Un tocco li accelera, un altro li salta. Chi la usa imposta `fewer_flashes` prima di aggiungerla.

## Finiti, o saltati. Una volta sola.
signal finished

## Dopo un tocco, per un attimo non se ne sentono altri: due di fila non saltano tutto per sbaglio.
const GUARD_S := 0.35
const SPEED_PX := 40.0
const FASTER := 6.0
const GENTLE_FASTER := 3.0
## Un fotogramma lungo non fa saltare un pezzo.
const MAX_DELTA_S := 0.1
## Dove comincia il mare, come parte dell'altezza.
const HORIZON := 0.68
## In quanto spazio le righe svaniscono, in alto.
const FADE_PX := 120.0
## L'ultima riga: quanto si aspetta, quanto ci mette a comparire, quanto resta, e quanto ci mette tutto a spegnersi.
const PAUSE_S := 1.6
const APPEAR_S := 2.0
const STAY_S := 6.0
const LEAVE_S := 1.5

var fewer_flashes := false

## Quanto sono già salite le righe.
var _risen_px := 0.0
var _is_fast := false
## Da quando le righe sono passate tutte.
var _last_s := 0.0
var _sea_s := 0.0
var _guard_left := 0.0
var _done := false


func _ready() -> void:
	%Game.text = Db.text("titoli.gioco")
	%Last.text = Db.text("titoli.ultimo")
	%Hint.text = Db.text("titoli.tocca")
	for line in Db.text("titoli.ruoli").split("\n"):
		_add(line.get_slice(": ", 0), line.get_slice(": ", 1))
	%Tap.pressed.connect(_touch)
	Play.set_margins(%Margins, Play.device_margins(self))
	var sea: ShaderMaterial = %Backdrop.material
	sea.set_shader_parameter("deep", Sea.DEEP)
	sea.set_shader_parameter("wave", Sea.WAVE)
	resized.connect(_place)
	%Lines.minimum_size_changed.connect(_place)
	_place()


func _process(delta: float) -> void:
	advance(minf(delta, MAX_DELTA_S))


func advance(delta: float) -> void:
	if _done:
		return
	_guard_left = maxf(_guard_left - delta, 0.0)
	_sea_s += delta / (Sea.GENTLE_SLOWDOWN if fewer_flashes else 1.0)
	if not is_last():
		var faster := GENTLE_FASTER if fewer_flashes else FASTER
		_risen_px += SPEED_PX * delta * (faster if _is_fast else 1.0)
	else:
		_last_s += delta
	_place()
	if _last_s >= PAUSE_S + APPEAR_S + STAY_S + LEAVE_S:
		_finish()


## Vero quando le righe sono passate e resta l'ultima.
func is_last() -> bool:
	return _risen_px >= horizon() + %Lines.size.y


func horizon() -> float:
	return snappedf(size.y * HORIZON, 2.0)


## Subito dopo un altro tocco o gesto non fa nulla.
func go_back() -> void:
	if _guard_left == 0.0:
		_finish()


func _touch() -> void:
	if _guard_left > 0.0:
		return
	if _is_fast or is_last():
		_finish()
	else:
		_is_fast = true
		_guard_left = GUARD_S
		%Hint.visible = true


func _finish() -> void:
	if not _done:
		_done = true
		finished.emit()


func _add(role: String, who: String) -> void:
	var row: Control = %Row.duplicate()
	row.unique_name_in_owner = false
	row.get_node("Role").text = role
	row.get_node("Who").text = who
	row.visible = true
	%Lines.add_child(row)


func _place() -> void:
	var sea: ShaderMaterial = %Backdrop.material
	%Sky.size = Vector2(size.x, horizon())
	%Lines.size = Vector2(size.x, %Lines.get_combined_minimum_size().y)
	%Lines.position = Vector2(0.0, roundf(horizon() - _risen_px))
	for row: Control in %Lines.get_children():
		row.modulate.a = clampf((%Lines.position.y + row.position.y) / FADE_PX, 0.0, 1.0)
	var shown := smoothstep(PAUSE_S, PAUSE_S + APPEAR_S, _last_s)
	%Last.modulate.a = shown
	%Last.size = Vector2(size.x, %Last.get_combined_minimum_size().y)
	%Last.position = Vector2(0.0, roundf(horizon() * 0.5))
	if is_last():
		%Hint.visible = false
	modulate.a = 1.0 - smoothstep(0.0, LEAVE_S, _last_s - PAUSE_S - APPEAR_S - STAY_S)
	var last_px := Vector2(%Last.position.y, %Last.position.y + %Last.size.y)
	for value: Array in [["size_px", size], ["horizon_px", horizon()], ["last_px", last_px],
			["sea_drift", Sea.drift(_sea_s)], ["glow", shown]]:
		sea.set_shader_parameter(value[0], value[1])
