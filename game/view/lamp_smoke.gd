class_name LampSmoke
extends Node2D
## La lampada appena spenta: per un attimo resta la brace, poi un filo di fumo sale dalla lanterna finché non si riaccende.

const LANTERN := Vector2(0, -8)
const EMBER_S := 0.55
## Quanti sbuffi salgono insieme, in quanto ognuno arriva in cima, e fin dove.
const PUFFS := 9
const PUFF_S := 1.5
const RISE_PX := 26.0
const SMOKE := Color(0.46, 0.52, 0.58)
const FADE_S := 0.3
## Di quanto ondeggia, in radianti al secondo: con meno lampi la metà.
const SWAY := 1.6

var gentle := false
var _t := 0.0
## Quanto manca a che la brace si consumi.
var _ember_s := 0.0
var _seen := 0.0


## Vero finché c'è la brace.
func is_ember() -> bool:
	return _ember_s > 0.0


## Vero finché si vede qualcosa.
func is_on() -> bool:
	return _seen > 0.0


## A ×4 la brace si consuma nella metà del tempo: `haste` viene da Pace.
func advance(delta: float, is_out: bool, haste := 1.0) -> void:
	if not is_out and not is_on():
		return
	if not is_on():
		_t = 0.0
		_ember_s = EMBER_S
	_t += delta
	_ember_s -= delta * haste
	_seen = move_toward(_seen, float(is_out), delta / FADE_S)
	queue_redraw()


func _draw() -> void:
	if not is_on():
		return
	for i in PUFFS:
		var born := _t - PUFF_S * i / PUFFS
		if born < 0.0:
			continue
		var age := fposmod(born, PUFF_S) / PUFF_S
		var sway := sin(age * 5.0 + _t * SWAY * (0.5 if gentle else 1.0)) * (0.6 + 3.2 * age)
		var at := (LANTERN + Vector2(sway, -RISE_PX * age) - Vector2.ONE * 0.5).round()
		draw_rect(Rect2(at, Vector2.ONE * (2.0 if age > 0.35 else 1.0)), Color(SMOKE, _seen * 0.75 * (1.0 - age)))
