class_name Hud
extends HBoxContainer
## La barra in alto: olio, Occhi, round e salute. In Slot vanno i comandi durante la preparazione: allora il round
## va a capo. Olio e Occhi hanno solo l'icona, perché con quattro pulsanti accanto le parole non ci stanno.

const MAX_SHOWN := 999
## Quanto in fretta la parte di salute appena persa sparisce dalla barra, in salute al secondo.
const LOST_PER_S := 25.0


func show_state(s: RunState) -> void:
	%Round.text = Db.text("gioco.round" if s.night == 0 else "campagna.round") % [s.round, s.total_rounds()]
	show_totals(s)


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
