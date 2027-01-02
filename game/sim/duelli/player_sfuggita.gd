extends DuelPlayer
## Chi segue i suggerimenti contro la Sfuggita: quando vede tremare la lenza, la molla con un tocco.

## Mollata una volta aspetta lo strappo: non tocca due volte la stessa lenza.
const ONCE_S := 1.6

var _asked_at := -10.0


func occasion(view: Dictionary) -> Variant:
	var it: Dictionary = view.foes[0]
	return roundi((view.t - it.time_s) / Combat.TICK) if it.pose == &"trema" else null


func decide(view: Dictionary) -> Dictionary:
	if view.t - _asked_at < ONCE_S:
		return {}
	_asked_at = view.t
	return {kind = &"amo", uid = view.foes[0].uid}
