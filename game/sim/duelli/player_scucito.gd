extends DuelPlayer
## Chi segue i suggerimenti contro lo Scucito: quando vede tutti gli occhi aperti tocca il corpo, e per il resto lascia
## i pezzi all'eroe.


func occasion(view: Dictionary) -> Variant:
	return &"open" if _body(view).eyes == Scucito.EYES else null


func decide(view: Dictionary) -> Dictionary:
	var body := _body(view)
	return {} if view.target == body.uid else {kind = &"target", uid = body.uid}


func _body(view: Dictionary) -> Dictionary:
	return view.foes.filter(func(foe: Dictionary) -> bool: return foe.kind == &"scucito")[0]
