class_name Hud
extends HBoxContainer
## La barra in alto: olio, Occhi, round e salute. In Slot vanno i comandi durante la preparazione: allora il round
## va a capo. Olio e Occhi hanno solo l'icona, perché con quattro pulsanti accanto le parole non ci stanno.

const MAX_SHOWN := 999
## Quanto in fretta la parte di salute appena persa sparisce dalla barra, in salute al secondo.
const LOST_PER_S := 25.0

## Ciò che si legge adesso.
var _round := []
var _totals := []


func show_state(s: RunState) -> void:
	show_totals(s)
	var round_now := [s.round, s.night, s.total_rounds(), s.vigil.get("place"), s.vigil.get("order"), s.is_vigil()]
	if round_now == _round:
		return
	_round = round_now.duplicate(true)
	%Oil.get_parent().visible = not s.is_vigil()
	%Eyes.get_parent().visible = not s.is_vigil()
	%Round.text = _vigil_text(s) if s.is_vigil() else Db.text("campagna.round" if s.is_night() else "gioco.round") % [s.round, s.total_rounds()]


static func _vigil_text(s: RunState) -> String:
	if s.vigil.order.is_empty():
		return Db.text("veglia.rivincita")
	return Db.text("veglia.punto") % [s.vigil.place + 1, s.vigil.order.size()]


## Solo olio, Occhi e salute. Si può chiamare a ogni fotogramma: riscrive solo se qualcosa è cambiato.
func show_totals(s: RunState) -> void:
	var totals := [s.oil, s.eyes, s.hp, s.max_hp()]
	if totals == _totals:
		return
	_totals = totals
	%Oil.text = str(shown(s.oil))
	%Eyes.text = str(shown(s.eyes))
	%Health.text = Db.text("gioco.salute") % [shown(s.hp), shown(s.max_hp())]
	for bar: ProgressBar in [%Lost, %Bar]:
		bar.max_value = s.max_hp()
	%Bar.value = s.hp
	%Lost.value = maxf(%Lost.value, s.hp)


func advance(delta: float) -> void:
	%Lost.value = maxf(%Bar.value, %Lost.value - LOST_PER_S * delta)


## Come si mostra una quantità: arrotondata per eccesso, mai oltre 999.
static func shown(amount: float) -> int:
	return mini(ceili(amount - Combat.EPSILON), MAX_SHOWN)
