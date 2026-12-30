extends DuelPlayer
## Chi segue i suggerimenti contro la Riflessa: guarda le palpebre e fissa quella che le batte dopo le altre.

## Due palpebre più vicine di così sembrano insieme.
const TOGETHER_S := 0.2

## Chi ha battuto le palpebre in quest'ondata, uid → quando.
var _began := {}
var _late := 0
var _wave := 0


## Un'occasione comincia quando si vede quella in ritardo, e dura fino all'ondata dopo o allo scambio.
func occasion(view: Dictionary) -> Variant:
	for foe: Dictionary in view.foes:
		if foe.pose in [&"chiude", &"apre"]:
			_began.clear()
			_late = 0
			return null
	var blinking: Array = view.foes.filter(func(foe: Dictionary) -> bool: return foe.pose == &"palpebre")
	if blinking.is_empty() and _began.size() == view.foes.size():
		_began.clear()
	for foe: Dictionary in blinking:
		if foe.uid in _began:
			continue
		_began[foe.uid] = view.t
		if _began.size() == view.foes.size() and view.t - _began.values().min() >= TOGETHER_S:
			_late = foe.uid
			_wave += 1
	return _wave if _late != 0 else null


func decide(view: Dictionary) -> Dictionary:
	return {} if view.target == _late else {kind = &"target", uid = _late}
