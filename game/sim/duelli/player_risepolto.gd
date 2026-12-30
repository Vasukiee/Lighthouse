extends DuelPlayer
## Chi segue i suggerimenti contro il Risepolto: apre la Fossa dove si muove la terra. A volte con il pulsante, a volte
## con il dito, che non è preciso.

## Quanto sbaglia il dito, in metri. Chi non sbaglia un colpo tocca nel punto giusto.
const FINGER_M := 0.6

## Quando ha toccato l'ultima volta: non tocca due volte la stessa terra.
var _asked_at := -10.0


func occasion(view: Dictionary) -> Variant:
	var foe: Dictionary = view.foes[0]
	return foe.angle if foe.pose == &"terra" else null


func decide(view: Dictionary) -> Dictionary:
	# Se fa da sola la si prende in mano anche scarica: da lì in poi aspetta chi gioca.
	if (not view.fossa_ready and not view.order.is_empty()) or view.t - _asked_at < 1.0:
		return {}
	_asked_at = view.t
	var at := Vector2.ZERO
	if _rng.randf() < 0.5:
		var foe: Dictionary = view.foes[0]
		at = Vector2.from_angle(foe.angle) * foe.r
		if kind != &"good":
			at += Vector2(_rng.randfn(0.0, FINGER_M), _rng.randfn(0.0, FINGER_M))
	return {kind = &"fossa", x = at.x, y = at.y}
