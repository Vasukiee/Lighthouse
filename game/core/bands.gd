class_name Bands
extends RefCounted
## Le tre fasce in cui si divide la luce: il Cuore attorno al faro, il Bordo dove la luce finisce, il
## Centro in mezzo. Ogni punto alla luce sta in una sola. Il buio non è una fascia, ma per il Cieco vale come la sua.

## Dal faro verso il buio.
const ALL: Array[StringName] = [&"cuore", &"centro", &"bordo"]
## Fuori dalla luce: nessuna luce lo accende e nessuna lo toglie.
const DARK := &"buio"


## La fascia a `r` metri dal faro quando la luce arriva a `light` metri, &"" se lì è buio.
static func at(r: float, light: float) -> StringName:
	var rules: Dictionary = Db.rules().fasce
	if r > light:
		return &""
	if r <= rules.cuore_m:
		return &"cuore"
	return &"bordo" if r > light - rules.bordo_m else &"centro"


## Dove comincia e dove finisce una fascia, in metri dal faro. Vector2.ZERO se è spenta.
static func span(band: StringName, light: float) -> Vector2:
	var rules: Dictionary = Db.rules().fasce
	var heart_end := minf(rules.cuore_m, light)
	var edge_start := maxf(heart_end, light - rules.bordo_m)
	var result := Vector2.ZERO
	match band:
		&"cuore":
			result = Vector2(0.0, heart_end)
		&"centro":
			result = Vector2(heart_end, edge_start)
		&"bordo":
			result = Vector2(edge_start, light)
	return result if result.y > result.x else Vector2.ZERO


## Le fasce che accende una luce, senza chi la accorcia. La Lente non ne aggiunge.
static func lit_in(mode: StringName) -> Array[StringName]:
	var radius: float = Db.rules().luce.modi[mode].raggio_m
	return ALL.filter(func(band: StringName) -> bool: return span(band, radius) != Vector2.ZERO)


## La fascia che vale anche come Centro, dove la regola `centro_vicino` c'è e la luce scelta non ci arriva: l'ultima
## accesa. &"" se non ce n'è bisogno.
static func stand_in(s: RunState) -> StringName:
	if Nights.rule(s.night, &"centro_vicino") == null:
		return &""
	var lit := lit_in(s.light_mode)
	return &"" if &"centro" in lit else lit[-1]


## Quanto una luce moltiplica ciò che gli eroi fanno nella loro fascia: meno fasce, più forza.
static func strength(mode: StringName) -> float:
	return Db.rules().luce.modi[mode].forza
