class_name Hud
extends HBoxContainer
## La barra in alto: olio, Occhi, round e salute. In Slot vanno i comandi durante la preparazione: allora il round
## va a capo. Olio e Occhi hanno solo l'icona, perché con quattro pulsanti accanto le parole non ci stanno.

const MAX_SHOWN := 999
## Quanto in fretta la parte di salute appena persa sparisce dalla barra, in salute al secondo.
const LOST_PER_S := 25.0


func show_state(s: RunState) -> void:
	%Oil.get_parent().visible = not s.is_vigil()
	%Eyes.get_parent().visible = not s.is_vigil()
	%Round.text = _vigil_text(s) if s.is_vigil() else Db.text("campagna.round" if s.is_night() else "gioco.round") % [s.round, s.total_rounds()]
	show_totals(s)


static func _vigil_text(s: RunState) -> String:
	if s.vigil.order.is_empty():
		return Db.text("veglia.rivincita")
	return Db.text("veglia.punto") % [s.vigil.place + 1, s.vigil.order.size()]


## Solo olio, Occhi e salute.
func show_totals(s: RunState) -> void:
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
