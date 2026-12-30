class_name FastController
extends RunController
## La partita di sempre con un combattimento che non rifà i conti inutili: stesso risultato, un quinto di tempo in meno.
## Lo usa solo il simulatore, e un test confronta le sue partite con quelle vere.


class FastCombat extends Combat:
	## Vero se una sincronia rallenta qualcuno: in un combattimento carte, eroe e luce scelta non cambiano.
	var _slowing_card: bool

	func _init(s: RunState, round_def: Dictionary) -> void:
		super(s, round_def)
		_slowing_card = s.synergy_on(&"ultimo_metro") or s.synergy_on(&"luce_pulita")

	## Al buio niente rallenta, e alla luce solo il Sale, una sincronia o un artefatto: se non ce ne sono è inutile
	## cercare in che fascia si trova ogni nemico a ogni passo.
	func _slow(e: Enemy) -> float:
		if e.r > light or (state.upgrades[&"sale"] == 0 and not _slowing_card and artifact_ticks == 0):
			return 0.0
		return super(e)


func _make_combat() -> Combat:
	return super() if state.duel != &"" else FastCombat.new(state, RoundGen.generate(state))
