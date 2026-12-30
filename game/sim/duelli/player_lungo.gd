extends DuelPlayer
## Chi segue i suggerimenti contro il Lungo: finché gira punta altrove, e appena vede due occhi soli punta su di lui.

## Entro quanti gradi dal suo mezzo il raggio lo sta guardando, a occhio.
const LOOKING := 40.0
## Chi non se ne accorge ci ripensa dopo questi secondi.
const SECOND_THOUGHT_S := 2.5


func occasion(view: Dictionary) -> Variant:
	var it: Dictionary = view.foes[0]
	if it.pose == &"fila":
		return [&"aim", roundi((view.t - it.time_s) / Combat.TICK)]
	if it.pose == &"gira" and it.spread >= 1.0 and _is_on(view, LOOKING):
		return [&"away", floori(view.t / SECOND_THOUGHT_S)]
	return null


func decide(view: Dictionary) -> Dictionary:
	var it: Dictionary = view.foes[0]
	if it.pose != &"fila":
		# Più o meno dalla parte opposta.
		return {kind = &"direction", angle = wrapf(it.angle + PI + _rng.randf_range(-0.6, 0.6), -PI, PI)}
	return {} if view.order.get("kind") == &"direction" and view.order.angle == it.angle \
			else {kind = &"direction", angle = it.angle}


func _is_on(view: Dictionary, degrees: float) -> bool:
	return view.order.get("kind") != &"direction" \
			or absf(angle_difference(view.order.angle, view.foes[0].angle)) <= deg_to_rad(degrees)
