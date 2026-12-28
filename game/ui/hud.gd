class_name Hud
extends HBoxContainer
## La barra in alto: olio, Occhi, round e salute. In Slot vanno i comandi durante la preparazione.

const MAX_SHOWN := 999
## Quanto in fretta la parte di salute appena persa sparisce dalla barra, in salute al secondo.
const LOST_PER_S := 25.0


func show_state(s: RunState) -> void:
	%Round.text = Db.text("gioco.round") % [s.round, Db.rules().partita.round_totali]
	show_totals(s)


## Solo olio, Occhi e salute.
func show_totals(s: RunState) -> void:
	%Oil.text = Db.text("gioco.olio") % shown(s.oil)
	%Eyes.text = Db.text("gioco.occhi") % shown(s.eyes)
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
