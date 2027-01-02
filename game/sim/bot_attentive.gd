class_name BotAttentive
extends BotReasoned
## Il ragionato che dà anche ordini all'eroe, con regole che una persona può seguire guardando il campo.
## Reagisce a ciò che ha visto mezzo secondo prima e non tocca più di una volta ogni secondo e mezzo.

const REACTION_TICKS := 10
const ORDER_TICKS := 30
## La Fossa si apre quando blocca almeno questi nemici, o un boss entro questa distanza, in metri.
const FOSSA_ENEMIES := 3
const BOSS_NEAR_M := 4.0
## Meno nemici di così non fanno una fila: il raggio torna al Guardiano.
const LINE_ENEMIES := 2
## L'artefatto si usa se riguarda almeno questi nemici, o un boss. La Campana solo su chi è addosso al faro, il
## Catrame sotto questa parte della salute.
const ARTIFACT_ENEMIES := 3
const CLOSE_M := 1.5
const TAR_HEALTH := 0.45
## Chi da solo sceglie il più debole riceve un ordine solo per chi è nel Cuore o a questa distanza dall'entrarci,
## in metri: è chi arriva lì a fermarlo.
const HEART_NEAR_M := 1.0
## Un boss sta per scattare quando gli resta questa parte di salute sopra la soglia.
const SNAP_NEAR := 0.15
## Con il Relitto si bada solo al Rematore che sta per arrivare, a meno di tanti metri.
const ROWER_NEAR_M := 2.5
## Con la Nenia si toglie di mezzo solo chi è a meno di tanti metri, e il resto va su di lei.
const RISEN_NEAR_M := 1.5

## Con la Nenia: vero se invece si pulisce il campo, e lei per ultima. Serve a misurare quanto conta la scelta.
static var clears_first := false

## La lampada si spegne con tanti nemici, o un boss, a meno di tanti metri dal faro.
const LAMP_ENEMIES := 3
const LAMP_NEAR_M := 2.5

## Ciò che si è visto negli ultimi passi, dal più vecchio.
var _views: Array[Dictionary] = []
var _last_order := -ORDER_TICKS


## Vero se ciò che si vede a questo passo potrà servire: se allora si starà ancora aspettando dopo l'ultimo ordine
## no, e a order() basta il passo.
func looks(tick: int) -> bool:
	return _is_another_round(tick) or tick + REACTION_TICKS - _last_order >= ORDER_TICKS


## Va chiamato a ogni passo. `view` è ciò che si vede: {tick, hero, enemies, order, fossa_ready, hook_ready, to_fish,
## half_width, artifact, touched, health}, con i soli nemici che si possono colpire. Restituisce l'ordine da dare, {} se nessuno.
func order(view: Dictionary) -> Dictionary:
	if _is_another_round(view.tick):
		_views.clear()
		_last_order = -ORDER_TICKS
	_views.append(view)
	if _views.size() <= REACTION_TICKS:
		return {}
	var past: Dictionary = _views.pop_front()
	if view.tick - _last_order < ORDER_TICKS:
		return {}
	var result := {}
	if _wants_artifact(past):
		result = {kind = RunController.ARTIFACT}
	else:
		match Orders.kind_for(past.hero):
			&"fossa":
				result = _fossa(past)
			&"amo":
				result = _hook(past)
			&"spegni":
				result = _lamp(past)
			&"target":
				result = _target(past)
			&"direction":
				result = _direction(past)
	if not result.is_empty():
		_last_order = view.tick
	return result


func _is_another_round(tick: int) -> bool:
	return not _views.is_empty() and tick <= _views[-1].tick


func _wants_artifact(view: Dictionary) -> bool:
	if view.artifact == &"catrame":
		return view.health < TAR_HEALTH
	var touched: Array = view.touched
	if view.artifact == &"campana":
		touched = touched.filter(func(e: Dictionary) -> bool: return e.r <= CLOSE_M or e.get("bites", false))
	return touched.size() >= ARTIFACT_ENEMIES or touched.any(func(e: Dictionary) -> bool: return e.boss)


## Prima la prende in mano, poi aspetta il momento.
func _fossa(view: Dictionary) -> Dictionary:
	var at := Vector2.ZERO
	if not view.order.is_empty():
		if not view.fossa_ready:
			return {}
		var inhaling := _inhaling(view)
		if not inhaling.is_empty():
			at = Vector2.from_angle(inhaling.angle) * inhaling.r
			return {kind = &"fossa", x = at.x, y = at.y}
		var bosses: Array = view.enemies.filter(func(e: Dictionary) -> bool:
			return e.kind in Db.ids(&"boss") and e.r <= BOSS_NEAR_M)
		if not bosses.is_empty():
			var nearest: Dictionary = bosses.reduce(func(best: Dictionary, e: Dictionary) -> Dictionary:
				return e if e.r < best.r else best)
			at = Vector2.from_angle(nearest.angle) * nearest.r
		elif view.enemies.size() < FOSSA_ENEMIES:
			return {}
	return {kind = &"fossa", x = at.x, y = at.y}


func _lamp(view: Dictionary) -> Dictionary:
	var near: Array = view.enemies.filter(func(e: Dictionary) -> bool: return e.r <= LAMP_NEAR_M)
	var is_full: bool = near.size() >= LAMP_ENEMIES or near.any(func(e: Dictionary) -> bool: return e.kind in Db.ids(&"boss"))
	return {kind = &"spegni"} if view.lamp_ready and is_full else {}


## L'amo resta manuale finché un boss deve ancora scattare, così nessun altro lo consuma. A chi trattiene il fiato si
## lancia; per gli altri, quando sono vicini alla soglia, lo si lascia fare da solo.
func _hook(view: Dictionary) -> Dictionary:
	var inhaling := _inhaling(view)
	if not inhaling.is_empty():
		return {kind = &"amo", uid = inhaling.uid} if view.hook_ready else {}
	var in_hand: bool = view.order.get("kind") == &"amo"
	var waits: bool = view.enemies.any(func(e: Dictionary) -> bool: return e.snaps == &"later")
	var is_near: bool = view.enemies.any(func(e: Dictionary) -> bool: return e.snaps == &"soon")
	if waits and not is_near:
		return {} if in_hand else {kind = &"amo", uid = 0}
	if in_hand:
		return {kind = &"auto"}
	# Dal buio tira solo la Nenia: prima arriva, meno canta. Gli altri boss conviene aspettarli, e alle creature pensa da solo.
	return {kind = &"amo", uid = view.to_fish} if view.hook_ready and view.to_fish > 0 else {}


## Quando un boss scatterà: later, soon se è vicino alla soglia, &"" se non lo farà più.
static func when_snaps(e: Enemy) -> StringName:
	var at := -1.0
	if "torna" in e.data and e.act < e.data.torna.sotto_salute.size():
		at = e.data.torna.sotto_salute[e.act]
	elif "divide" in e.data and e.act < e.data.divide.volte:
		at = 0.5
	elif "fiato" in e.data:
		return &"later"
	if at < 0.0:
		return &""
	return &"soon" if e.hp <= (at + SNAP_NEAR) * e.max_hp else &"later"


## Il più pericoloso, e poi quello finché muore o esce dalla luce.
func _target(view: Dictionary) -> Dictionary:
	if view.enemies.any(func(e: Dictionary) -> bool: return e.kind in [Wreck.SHIP, Wreck.ROWER, Wreck.CAULKER]):
		return _target_with_wreck(view)
	if view.enemies.any(func(e: Dictionary) -> bool: return e.kind == Veil.SINGER):
		return _target_with_singer(view)
	var inhaling := _inhaling(view)
	if not inhaling.is_empty():
		return {} if view.order.get("uid") == inhaling.uid else {kind = &"target", uid = inhaling.uid}
	var enemies: Array = view.enemies
	if Db.character(view.hero).bersaglio == "meno_salute":
		var near: float = Db.rules().fasce.cuore_m + HEART_NEAR_M
		enemies = enemies.filter(func(e: Dictionary) -> bool: return e.r <= near)
	if not view.order.is_empty() or enemies.is_empty():
		return {}
	var best: Dictionary = enemies[0]
	for e: Dictionary in enemies:
		if _danger(e) > _danger(best):
			best = e
	return {kind = &"target", uid = best.uid}


## Con il Relitto si lascia fare, e si toglie di mezzo solo il Rematore che sta per arrivare o, se no, un Calafato.
func _target_with_wreck(view: Dictionary) -> Dictionary:
	if not view.order.is_empty():
		return {}
	var rower := {}
	var caulker := {}
	for e: Dictionary in view.enemies:
		if e.kind == Wreck.ROWER and e.r < ROWER_NEAR_M and (rower.is_empty() or e.r < rower.r):
			rower = e
		elif e.kind == Wreck.CAULKER and (caulker.is_empty() or e.r < caulker.r):
			caulker = e
	var chosen := rower if not rower.is_empty() else caulker
	return {} if chosen.is_empty() else {kind = &"target", uid = chosen.uid}


func _target_with_singer(view: Dictionary) -> Dictionary:
	var chosen := {}
	var near := {}
	for e: Dictionary in view.enemies:
		if e.kind == Veil.SINGER:
			chosen = e
		elif near.is_empty() or e.r < near.r:
			near = e
	if not near.is_empty() and (clears_first or near.r < RISEN_NEAR_M):
		chosen = near
	return {} if view.order.get("uid") == chosen.uid else {kind = &"target", uid = chosen.uid}


## Dove ci sono più nemici in fila.
func _direction(view: Dictionary) -> Dictionary:
	var inhaling := _inhaling(view)
	if not inhaling.is_empty():
		return {} if view.order.get("angle") == inhaling.angle else {kind = &"direction", angle = inhaling.angle}
	var best := 0.0
	var most := 0
	for e: Dictionary in view.enemies:
		var count := _in_line(view, e.angle)
		if count > most:
			best = e.angle
			most = count
	if most < LINE_ENEMIES:
		return {} if view.order.is_empty() else {kind = &"auto"}
	if not view.order.is_empty() and _in_line(view, view.order.angle) >= most:
		return {}
	return {kind = &"direction", angle = best}


## Il boss che trattiene il fiato, {} se nessuno: è il momento di colpire solo lui.
static func _inhaling(view: Dictionary) -> Dictionary:
	for e: Dictionary in view.enemies:
		if e.get("inhales", false):
			return e
	return {}


## Quanto male fa al secondo, diviso per quanto manca al suo arrivo.
static func _danger(e: Dictionary) -> float:
	var data := Db.boss(e.kind) if e.kind in Db.ids(&"boss") else Db.enemy(e.kind)
	return data.danno / data.intervallo_s / (1.0 + e.r / data.velocita)


static func _in_line(view: Dictionary, angle: float) -> int:
	return view.enemies.filter(func(e: Dictionary) -> bool:
		var offset: float = e.angle - angle
		return cos(offset) > 0.0 and absf(e.r * sin(offset)) <= view.half_width).size()
