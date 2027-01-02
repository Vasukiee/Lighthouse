class_name Effects
extends Node2D
## I segni brevi del combattimento: attacchi, schegge, esplosioni, fosse, e quelli degli
## ordini, che restano finché l'ordine vale. Solo grafica, disegnata qui.
## L'origine è il centro del faro, le misure sono in pixel della base.

## La lanterna, da cui partono gli sguardi e i raggi.
const LANTERN := Vector2(0, -7)
## Oltre questo numero di segni insieme se ne perde qualcuno: non si distinguerebbero comunque.
const MAX_MARKS := 48
## Segno → durata in secondi.
const DURATIONS := {
	&"shovel": 0.28, &"gaze": 0.4, &"beam": 0.4, &"burst": 0.4, &"splinter": 0.18, &"impact": 0.2,
	&"wave": 0.6, &"clods": 0.45, &"dust": 0.45, &"order": 0.5, &"refused": 0.5,
	&"cut": 0.3, &"thread": 0.6, &"harpoon": 0.45, &"cast": 0.4, &"slack": 0.3, &"echo": 0.42, &"finger": 0.42, &"voices": 0.5,
	&"campana": 1.0, &"razzo": 0.5, &"catrame": 1.4, &"conchiglia": 1.0,
	&"moment": 1.1,
	&"gust": 0.8, &"gasp": 0.6,
}
## I segni degli attacchi, che `haste` accorcia.
const ATTACKS: Array[StringName] = [&"shovel", &"gaze", &"beam", &"cut", &"harpoon", &"echo", &"finger"]
## Gli artefatti che agiscono subito, o il loro inizio. Quelli che durano si vedono finché agiscono: `lasting`.
const ARTIFACTS: Array[StringName] = [&"campana", &"razzo", &"catrame", &"conchiglia"]
const RED := Color("cf4a3c")
const SALT := Color("e8eef0")
const TAR := Color("120d0b")
const SEA := Color("7fd0bd")
## Quanto ci mette a comparire e a sparire ciò che dura, normalmente e con meno lampi.
const LASTING_FADE_S := Vector2(0.25, 0.8)
## Dove sta sospeso il razzo, sopra il faro.
const FLARE_AT := Vector2(0, -58)
## Un granello di sale ogni tanti pixel quadrati di luce.
const GRAIN_AREA_PX := 170.0
## L'angolo tra un granello e il prossimo: si spargono senza file né mucchi.
const GRAIN_TURN := 2.39996
const BONE := Color("d9e2e4")
const EARTH := Color("8b8f8c")
const WARM := Color("f2b45c")
## Si distingue anche sopra la luce, che è calda.
const PALE := Color("fff0c8")
## Quanto si vedono al massimo i bagliori con meno lampi.
const GENTLE_GLOW := 0.5
## A quanti pixel dal faro il raggio ha già tutta la sua larghezza.
const BEAM_TAPER_PX := 12.0
## Metà della larghezza di una fossa.
const PIT_HALF_PX := 9.0
## Da dove parte la linea della direzione, e metà del riquadro di chi è fissato.
const ORDER_FROM_PX := 14.0
const TARGET_HALF_PX := 15.0
## Il momento giusto riuscito: da dove a dove si allarga il cerchio.
const MOMENT_PX := Vector2(16.0, 58.0)
## Quanto durano i nomi delle fasce, quanto ci mettono a comparire e a sparire, e come sono scritti.
const NAMES_S := 1.5
const NAMES_FADE_S := 0.25
const NAMES_FONT: Font = preload("res://ui/caratteri/piccolo.res")
const NAMES_FONT_PX := 12
const NIGHT := Color("0a0f17")
## L'onda della Risacca: da quanto prima del nemico parte, metà della sua larghezza, e la parte del tempo
## in cui corre. Nel resto si infrange dove finisce la luce.
const WAVE_RUN_PX := 24.0
const WAVE_HALF_PX := 17.0
const WAVE_RUN_PART := 0.45
## Con meno lampi, al suo posto: il raggio dell'anello, all'inizio e alla fine.
const WAVE_RING_PX := Vector2(7.0, 12.0)
## Le colate di catrame sul faro: da che parte, e quanto scendono.
const TAR_RUNS: Array[Vector2] = [Vector2(-8, 11), Vector2(-3, 16), Vector2(2, 9), Vector2(6, 13)]
const TAR_PLUSES: Array[Vector2] = [Vector2(-19, -12), Vector2(0, -26), Vector2(19, -14)]
## Le toppe del Rattoppo: dove stanno, ai lati del faro per non coprirlo, da che altezza a che altezza salgono
## e in quanto tempo.
const PATCHES_X: Array[float] = [-8.0, 8.0, -7.0]
const PATCH_RISE_PX := Vector2(11.0, -11.0)
const PATCH_RISE_S := 2.4
## La Sutura: quanto è lungo il pezzo di filo che corre verso il faro, sul tutto, e quanto si incurva.
const THREAD_PART := 0.4
const THREAD_BEND_PX := 14.0
## L'aria che il Soffio si prende: quanti fili, da dove a dove corrono, quanto sono lunghi e in quanto arrivano.
const AIR_LINES := 11
const AIR_PX := Vector2(46.0, 13.0)
const AIR_LONG_PX := 11.0
const AIR_S := 0.9
const AIR := Color("c4f1ff")
## Quando soffia: fin dove arriva l'onda, e metà della sua apertura, in radianti.
const GUST_PX := 90.0
const GUST_HALF := 0.55
## Fin dove va la corda del Palombaro, dal casco.
const ROPE_PX := 130.0
## La fiocina: quanto è lunga, in che parte del suo tempo arriva e da quando la lenza la riporta indietro, e di quanto.
const HARPOON_PX := 20.0
const HARPOON_FLIES := 0.2
const HARPOON_STAYS := 0.55
const HARPOON_BACK_PX := 14.0
## Quanto ci mette l'amo ad arrivare, in secondi, e di quanto cede la lenza quando si allenta.
const CAST_S := 0.1
const SLACK_PX := 12.0
## La lenza della Sfuggita: quanto pende quando è molle, quanto si scosta mentre trema, quanto è lunga un'onda, e quante
## ne passano al secondo. Con meno lampi l'onda si muove più piano, ma resta larga uguale: la forma dice tutto da sola.
const SAG_PX := 15.0
const UPRIGHT := 0.2
const QUIVER_PX := 5.0
const QUIVER_LONG_PX := 15.0
const QUIVERS_PER_S := 7.0
const GENTLE_QUIVER := 4.0
## Le maglie della rete: quanto sono larghe, e da quanto più grande cala addosso, nella prima parte del suo tempo.
const MESH_PX := 6.0
const NET_FALLS := 0.2
const NET_FROM := 1.7
## Il colpo del Cieco: quanto è lungo, in che parte del suo tempo arriva, e da dove a dove va l'eco che torna al faro.
const KNOCK_PX := 13.0
const KNOCK_LANDS := 0.2
const ECHO_PX := Vector2(7.0, 19.0)
const ECHO_HALF := 0.62
## Le voci che si stringono attorno a chi entra nella luce: da quanto lontano a quanto vicino.
const VOICES_PX := Vector2(21.0, 11.0)
## Il dito che indica chi è oltre la luce: a quanto sta da lui.
const FINGER_PX := 15.0
## Il fango attorno ai piedi di chi ci è rimasto: metà della pozza.
const MUD_HALF := Vector2(11.0, 3.5)
## Direzioni delle zolle che saltano, sempre le stesse.
const CLODS: Array[Vector2] = [
	Vector2(-7, -9), Vector2(-3, -14), Vector2(2, -12), Vector2(6, -15), Vector2(9, -8),
]

## Quanto spazio prendono attorno ai piedi una fossa e le zolle che saltano.
const PIT_BOX := Rect2(-10, -5, 20, 7)
const CLODS_BOX := Rect2(-9, -17, 20, 19)

## Quanto arriva lontano un'esplosione, in pixel.
var _burst_px: float = Db.card(&"epitaffio").raggio_m * Arena.PX_PER_M
## Raggio della luce, in pixel.
var _light_px := INF

## Dove sono i nemici bloccati dalla Fossa: i loro piedi.
var pits := PackedVector2Array()
## Chi è rimasto nel fango, al buio: i suoi piedi.
var muds := PackedVector2Array()
## Dov'è la bocca di chi sta trattenendo il fiato.
var breaths := PackedVector2Array()
## La corda di chi viene tirato via nel buio: dove è legata, da che parte tira, quanto è tesa e quanto si vede, da 0 a 1.
var ropes: Array[Array] = []

## Le lenze tese: dov'è chi è agganciato, da quanti secondi, e per un boss trascinato il tempo di chi la mostra, se no -1: pesa,
## e la lenza trema.
var lines: Array[Array] = []
## Chi la lenza sta tirando fuori dal buio e metà della sua larghezza: la scia gli resta dietro.
var wakes: Array[Array] = []
## La lenza che tiene la Sfuggita: [la sua bocca, tesa, trema o molle, da quanto l'ha presa, il tempo di chi la mostra].
## Vuoto se non ce n'è.
var fish_line := []
## Le reti addosso: dov'è chi è preso, metà della sua misura, e a che punto è, da 0 a 1.
var nets: Array[Array] = []
## Chi è legato dalla cima: dov'è, metà della sua misura, e quanto si vede, da 0 a 1.
var moorings: Array[Array] = []

## Dov'è il nemico scelto dal giocatore, null se non c'è.
var target_at: Variant = null
## Metà del riquadro attorno a lui.
var target_half := Vector2.ONE * TARGET_HALF_PX
## Dove il giocatore tiene puntato il raggio, in radianti. Null se non l'ha scelto.
var direction: Variant = null

## I bagliori si accendono piano e restano deboli.
var gentle := false

## Quante volte più in fretta del solito passano i segni degli attacchi che partono adesso, vedi Pace.haste().
var haste := 1.0

## Le fasce accese → dove cominciano e finiscono, in pixel.
var bands: Dictionary[StringName, Vector2] = {}
## Metà della larghezza vera del raggio del Guardiano, in pixel.
var beam_half_px := 0.0

## L'artefatto che dura e sta agendo, &"" se nessuno. Quando finisce sfuma.
var lasting := &""
## Fin dove colpisce chi combatte oltre la luce, in pixel: solo con il Razzo.
var beyond_px := 0.0

## Vero finché il Rattoppo ripara il faro. Quando smette le toppe sfumano.
var patching := false
## Quanto si vedono le toppe, da 0 a 1, e da quanto salgono.
var _patch_alpha := 0.0
var _patch_time := 0.0
## Il tempo dell'aria che entra nella bocca del Soffio.
var _air_time := 0.0

## Quello che si disegna, anche mentre sfuma, e quanto si vede, da 0 a 1.
var _lasting_shown := &""
var _lasting_alpha := 0.0
## Fin dove arrivava il razzo: lo si disegna ancora mentre sfuma.
var _beyond_shown_px := 0.0
## Per quanto si leggono ancora i nomi delle fasce.
var _names_left := 0.0
## Forza del segno che si sta disegnando, da 0 a 1.
var _glow := 1.0

## {kind, at, power, age, lasts}: gli ultimi due in secondi.
var _marks: Array[Dictionary] = []


## `power` va da 0 a 1 e rende il segno più forte.
func add(kind: StringName, at: Vector2, power := 1.0) -> void:
	# Un artefatto si usa una volta per round: si deve vedere sempre.
	if _marks.size() < MAX_MARKS or kind in ARTIFACTS:
		var lasts: float = DURATIONS[kind] / (haste if kind in ATTACKS else 1.0)
		_marks.append({kind = kind, at = at, power = power, age = 0.0, lasts = lasts})


## I segni visibili adesso, dal più vecchio.
func kinds() -> Array[StringName]:
	var result: Array[StringName] = []
	for mark in _marks:
		result.append(mark.kind)
	return result


## Quanto è lontano dal faro il punto più lontano di un riquadro con questo centro e questa mezza misura.
static func reach(center: Vector2, half: Vector2) -> float:
	return (center.abs() + half).length()


## Quanto può stare lontano dal faro, in direzione `way`, un riquadro con questa mezza misura per restare
## tutto entro `lit_px`: è la distanza a cui reach() vale `lit_px`.
static func farthest(way: Vector2, half: Vector2, lit_px: float) -> float:
	var along := way.abs().dot(half)
	return maxf(0.0, sqrt(maxf(0.0, along * along + lit_px * lit_px - half.length_squared())) - along)


## Dove disegnare a terra ciò che occupa `box` attorno ad `at`: lì, o tanto più vicino al faro quanto basta
## perché stia tutto entro `lit_px`.
static func inside(at: Vector2, box: Rect2, lit_px: float) -> Vector2:
	var half := box.size / 2.0
	var middle := box.get_center()
	if reach(at + middle, half) <= lit_px:
		return at
	var way := (at + middle).normalized()
	return way * farthest(way, half, lit_px) - middle


## Toglie ciò che sta a terra e non è tutto entro `radius` pixel dal faro: le fosse sempre, i segni
## brevi quando la luce si ritira.
func set_light(radius: float) -> void:
	for i in range(pits.size() - 1, -1, -1):
		if pits[i].length() + PIT_HALF_PX > radius:
			pits.remove_at(i)
	if radius < _light_px:
		_marks = _marks.filter(func(mark: Dictionary) -> bool:
			return _mark_reach(mark) <= radius)
	_light_px = radius


## Fin dove arriva un segno a terra, in pixel dal faro. Gli altri si vedono anche al buio.
func _mark_reach(mark: Dictionary) -> float:
	match mark.kind:
		&"clods", &"dust":
			return reach(mark.at + CLODS_BOX.get_center(), CLODS_BOX.size / 2.0)
		&"burst":
			return mark.at.length() + _burst_px
	return -INF


## Scrive per un momento i nomi delle fasce accese.
func show_names() -> void:
	_names_left = NAMES_S


## I nomi che si leggono adesso, e dove: sopra il faro, ognuno in mezzo alla sua fascia.
func shown_names() -> Dictionary[StringName, Vector2]:
	var result: Dictionary[StringName, Vector2] = {}
	if _names_left > 0.0:
		for band in bands:
			result[band] = Vector2(0, -(bands[band].x + bands[band].y) / 2.0)
	return result


func hide_orders() -> void:
	target_at = null
	direction = null


func clear() -> void:
	hide_orders()
	_names_left = 0.0
	lasting = &""
	beyond_px = 0.0
	_lasting_alpha = 0.0
	patching = false
	_patch_alpha = 0.0
	_marks.clear()
	pits.clear()
	muds.clear()
	breaths.clear()
	ropes.clear()
	lines.clear()
	fish_line = []
	nets.clear()
	moorings.clear()
	queue_redraw()


func advance(delta: float) -> void:
	_names_left = maxf(0.0, _names_left - delta)
	for mark in _marks:
		mark.age += delta
	_marks = _marks.filter(func(mark: Dictionary) -> bool: return mark.age < mark.lasts)
	if lasting != &"":
		_lasting_shown = lasting
		_beyond_shown_px = beyond_px
	_lasting_alpha = move_toward(_lasting_alpha, 1.0 if lasting != &"" else 0.0,
			delta / (LASTING_FADE_S.y if gentle else LASTING_FADE_S.x))
	_air_time = fmod(_air_time + delta * (0.5 if gentle else 1.0), AIR_S)
	_patch_time = fmod(_patch_time + delta, PATCH_RISE_S)
	_patch_alpha = move_toward(_patch_alpha, 1.0 if patching else 0.0,
			delta / (LASTING_FADE_S.y if gentle else LASTING_FADE_S.x))
	queue_redraw()


## L'artefatto che si vede agire, anche mentre sfuma. &"" se nessuno.
func shown_lasting() -> StringName:
	return _lasting_shown if _lasting_alpha > 0.0 else &""


## Quanto si vedono le toppe del Rattoppo, da 0 a 1.
func shown_patches() -> float:
	return _patch_alpha


func _draw() -> void:
	if is_finite(_light_px):
		_draw_lasting()
	if _patch_alpha > 0.0:
		_draw_patches()
	for at in pits:
		_draw_pit(at)
	for at in muds:
		_draw_mud(at)
	for at in breaths:
		_draw_air(at)
	for rope in ropes:
		_draw_rope(rope[0], rope[1], rope[2], rope[3])
	for net in nets:
		_draw_net(net[0], net[1], net[2])
	for mooring in moorings:
		_draw_mooring(mooring[0], mooring[1], mooring[2])
	for wake in wakes:
		_draw_wake(wake[0], wake[1])
	for line in lines:
		if line[2] >= 0.0:
			_draw_fish_line(line[0], &"trema", line[1], line[2])
			continue
		_draw_line_to(line[0], 1.0 if gentle else minf(1.0, line[1] / CAST_S), minf(1.0, line[1] / CAST_S) if gentle else 1.0)
	if not fish_line.is_empty():
		_draw_fish_line(fish_line[0], fish_line[1], fish_line[2], fish_line[3])
	if direction != null:
		_draw_direction(direction)
	if target_at != null:
		_draw_target(target_at)
	for mark in _marks:
		var progress: float = mark.age / mark.lasts
		_glow = _glow_at(mark.kind, progress) if gentle else 1.0
		match mark.kind:
			&"shovel":
				_draw_shovel(mark.at, progress)
			&"gaze":
				_draw_gaze(mark.at, progress, mark.power)
			&"beam":
				_draw_beam(mark.at, progress)
			&"cut":
				_draw_cut(mark.at, progress)
			&"harpoon":
				_draw_harpoon(mark.at, progress)
			&"echo":
				_draw_echo(mark.at, progress)
			&"voices":
				_draw_voices(mark.at, progress)
			&"finger":
				_draw_finger(mark.at, progress)
			&"cast":
				_draw_line_to(mark.at, 1.0 if gentle else minf(1.0, mark.age / CAST_S), (1.0 - progress * progress) * _glow)
			&"slack":
				_draw_slack(mark.at, progress)
			&"thread":
				_draw_thread(mark.at, progress)
			&"moment":
				_draw_moment(mark.at, progress)
			&"gust":
				_draw_gust(mark.at, progress)
			&"gasp":
				_draw_gasp(mark.at, progress)
			&"wave":
				_draw_wave(mark.at, progress)
			&"burst":
				_draw_burst(mark.at, progress)
			&"splinter":
				_draw_splinter(mark.at, progress)
			&"impact":
				_draw_impact(mark.at, progress)
			&"order":
				_draw_order(mark.at, progress)
			&"refused":
				_draw_refused(mark.at, progress)
			&"clods", &"dust":
				_draw_clods(mark.at, progress, EARTH if mark.kind == &"clods" else BONE)
			&"campana":
				_draw_bell(progress)
			&"razzo":
				_draw_launch(progress)
			&"catrame":
				_draw_tar(progress)
			&"conchiglia":
				_draw_shell(progress)
	_draw_names()


func _draw_lasting() -> void:
	match shown_lasting():
		&"razzo":
			_draw_flare(_lasting_alpha)
		&"cassa_di_sale":
			_draw_salt(_lasting_alpha)
		&"lanterna_rossa":
			draw_circle(Vector2.ZERO, _light_px, Color(RED, 0.2 * _lasting_alpha))
			draw_arc(Vector2.ZERO, _light_px - 1.0, 0.0, TAU, 64, Color(RED, 0.7 * _lasting_alpha), 2.0)


## Razzo: una stella rossa sospesa, e una corona di trattini fin dove adesso si colpisce.
func _draw_flare(alpha: float) -> void:
	var radius := _light_px + _beyond_shown_px
	draw_circle(FLARE_AT, 11.0, Color(RED, 0.25 * alpha))
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		draw_line(FLARE_AT - way * 7.0, FLARE_AT + way * 7.0, Color(RED, alpha), 2.0)
	_dot(FLARE_AT, 6.0, Color(RED, alpha))
	_dot(FLARE_AT, 4.0, Color(PALE, alpha))
	const DASHES := 40
	for i in DASHES:
		var from := TAU * i / DASHES
		draw_arc(Vector2.ZERO, radius, from, from + TAU / DASHES * 0.5, 3, Color(RED, 0.75 * alpha), 2.0)


## La scia del razzo che sale dalla lanterna.
func _draw_launch(progress: float) -> void:
	var tip := FLARE_AT if gentle else LANTERN.lerp(FLARE_AT, minf(1.0, progress * 1.6))
	draw_line(LANTERN, tip, _tint(RED, 1.0 - progress), 3.0)
	draw_line(LANTERN, tip, _tint(PALE, 1.0 - progress), 1.0)


## Cassa di sale: granelli fermi su tutta la luce.
func _draw_salt(alpha: float) -> void:
	var count := floori(PI * _light_px * _light_px / GRAIN_AREA_PX)
	for i in count:
		var at := Vector2.from_angle(i * GRAIN_TURN) * sqrt((i + 0.5) * GRAIN_AREA_PX / PI)
		if at.length() > 12.0:
			_dot(at, 3.0 if i % 3 == 0 else 2.0, Color(SALT, (0.9 if i % 2 == 0 else 0.6) * alpha))


## Campana: tre cerchi che si allargano fino in fondo al Cuore.
func _draw_bell(progress: float) -> void:
	_draw_rings(progress, bands.get(&"cuore", Vector2(0, _light_px)).y, PALE)


## Conchiglia: lo stesso su tutta la luce, spezzato e del colore del mare.
func _draw_shell(progress: float) -> void:
	_draw_rings(progress, _light_px, SEA, 5)


## Cerchi che partono dal faro uno dopo l'altro. Con meno lampi stanno fermi e sfumano. `pieces` archi l'uno,
## o interi se è 0.
func _draw_rings(progress: float, reach_px: float, color: Color, pieces := 0) -> void:
	const RINGS := 3
	for i in RINGS:
		var run := (i + 1.0) / RINGS if gentle else clampf(progress * 1.6 - i * 0.2, 0.0, 1.0)
		if run == 0.0:
			continue
		var radius := reach_px * sqrt(run) - 1.0
		var tint := _tint(color, (1.0 - progress) * (1.0 - 0.2 * i))
		if pieces == 0:
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, tint, 3.0)
		for piece in pieces:
			var from := TAU * (piece + 0.5 * (i % 2)) / pieces
			draw_arc(Vector2.ZERO, radius, from, from + TAU / pieces * 0.6, 12, tint, 3.0)


## Catrame: colate scure che scendono sul faro, e tre segni "+" che dicono che è riparato.
func _draw_tar(progress: float) -> void:
	var fade := 1.0 - maxf(0.0, progress - 0.6) / 0.4
	var run := 1.0 if gentle else minf(1.0, progress * 2.5)
	for i in TAR_RUNS.size():
		var from := Vector2(TAR_RUNS[i].x, -4.0)
		var length := TAR_RUNS[i].y * run
		draw_rect(Rect2(from, Vector2(3, length)), _tint(TAR, fade))
		draw_rect(Rect2(from, Vector2(1, length)), _tint(WARM, fade))
		_dot(from + Vector2(1.5, length), 4.0, _tint(TAR, fade))
	for at in TAR_PLUSES:
		var center := (at - Vector2(0, 0 if gentle else roundi(8.0 * progress))).round()
		for size: Vector2 in [Vector2(9, 3), Vector2(3, 9)]:
			draw_rect(Rect2(center - (size + Vector2(2, 2)) / 2.0, size + Vector2(2, 2)), _tint(TAR, fade))
		for size: Vector2 in [Vector2(9, 3), Vector2(3, 9)]:
			draw_rect(Rect2(center - size / 2.0, size), _tint(PALE, fade))


## Una linea debole dal faro al bordo della luce.
func _draw_direction(angle: float) -> void:
	var way := Vector2.from_angle(angle)
	if _light_px > ORDER_FROM_PX and is_finite(_light_px):
		draw_dashed_line(way * ORDER_FROM_PX, way * _light_px, Color(PALE, 0.6), 2.0, 6.0)


## Quattro angoli intorno a chi è fissato, che non coprono il disegno.
func _draw_target(at: Vector2) -> void:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var tip := at + corner * target_half
		draw_line(tip, tip - Vector2(corner.x * 6.0, 0), WARM, 2.0)
		draw_line(tip, tip - Vector2(0, corner.y * 6.0), WARM, 2.0)


## Il cerchio dove si è dato un ordine.
func _draw_order(at: Vector2, progress: float) -> void:
	draw_arc(at, lerpf(24.0, 18.0, progress), 0.0, TAU, 24, _tint(WARM, 1.0 - progress * progress), 2.0)


## Una croce: qui l'ordine non si può eseguire.
func _draw_refused(at: Vector2, progress: float) -> void:
	for side: float in [-1.0, 1.0]:
		draw_line(at - Vector2(6, 6 * side), at + Vector2(6, 6 * side), _tint(BONE, 0.8 * (1.0 - progress)), 2.0)


## Con meno lampi: i bagliori si accendono piano, la risposta a un ordine invece si deve vedere subito.
func _glow_at(kind: StringName, progress: float) -> float:
	return GENTLE_GLOW if kind in [&"order", &"refused"] else GENTLE_GLOW * sin(progress * PI)


## Il colore di un segno: con meno lampi resta debole.
func _tint(color: Color, alpha: float) -> Color:
	return Color(color, alpha * _glow)


## Becchino: un colpo di pala ad arco sul nemico, con la terra lanciata dal faro.
func _draw_shovel(at: Vector2, progress: float) -> void:
	var fade := 1.0 - progress * progress
	var out := at.normalized()
	var turn := lerpf(-1.3, 1.3, minf(1.0, progress * 2.5))
	draw_arc(at - out * 6.0, 14.0, out.angle() - 1.3, out.angle() + turn + 0.05, 10, _tint(BONE, fade), 3.0)
	for i in 4:
		var along := clampf(progress * 2.2 - i * 0.12, 0.0, 1.0)
		if along < 1.0:
			_dot(at * along + Vector2(0, -8.0 * sin(along * PI)), 3.0, _tint(EARTH.lightened(0.3), 0.9))


## Veggente: uno sguardo sottile che si fa più intenso a ogni colpo di seguito.
func _draw_gaze(at: Vector2, progress: float, power: float) -> void:
	var color := _tint(BONE, (1.0 - progress) * lerpf(0.65, 1.0, power))
	draw_line(LANTERN, at, color, lerpf(1.5, 3.5, power))
	draw_arc(at, lerpf(11.0, 7.0, progress), 0.0, TAU, 16, color, 1.0 + power)


## Cerusico: un taglio netto di traverso, con due punti già messi.
func _draw_cut(at: Vector2, progress: float) -> void:
	var fade := 1.0 - progress * progress
	var way := Vector2(1.0, -0.7).normalized()
	var open := 1.0 if gentle else minf(1.0, progress * 3.0)
	draw_line(LANTERN, at, _tint(BONE, 0.35 * fade), 1.0)
	draw_line(at - way * 11.0, at - way * 11.0 + way * 22.0 * open, _tint(PALE, fade), 2.0)
	for along: float in [-4.0, 4.0]:
		if gentle or 11.0 + along < 22.0 * open:
			var middle := at + way * along
			draw_line(middle - way.orthogonal() * 4.0, middle + way.orthogonal() * 4.0, _tint(BONE, fade), 1.0)


## Pescatore: la fiocina parte dal faro, si pianta, e la lenza la riporta indietro. Con meno lampi è già piantata.
func _draw_harpoon(at: Vector2, progress: float) -> void:
	var way := (at - LANTERN).normalized()
	var fade := 1.0 - smoothstep(HARPOON_STAYS, 1.0, progress)
	var flown := 1.0 if gentle else minf(1.0, progress / HARPOON_FLIES)
	var back := 0.0 if gentle else HARPOON_BACK_PX * smoothstep(HARPOON_STAYS, 1.0, progress)
	var tip := LANTERN.lerp(at + way * 3.0, flown) - way * back
	var butt := tip - way * minf(HARPOON_PX, tip.distance_to(LANTERN))
	draw_line(LANTERN, butt, _tint(BONE, 0.45 * fade), 1.0)
	draw_line(butt - way, tip, _tint(TAR, 0.9 * fade), 4.0)
	draw_line(butt, tip, _tint(EARTH.lightened(0.35), fade), 2.0)
	var barb := tip - way * 6.0
	var side := way.orthogonal()
	draw_colored_polygon([tip + way * 3.0, barb + side * 5.0, barb + way * 2.0, barb - side * 5.0], _tint(TAR, fade))
	draw_colored_polygon([tip + way * 1.5, barb + side * 3.5, barb + way * 2.5, barb - side * 3.5], _tint(SALT, fade))
	if flown < 1.0 or progress > HARPOON_STAYS:
		return
	# Tre schegge dove si è piantata.
	var burst := (progress - HARPOON_FLIES) / (HARPOON_STAYS - HARPOON_FLIES) if not gentle else 0.5
	for turn: float in [-2.2, 2.2, 2.8]:
		var out := way.rotated(turn)
		draw_line(at + out * lerpf(4.0, 9.0, burst), at + out * lerpf(7.0, 11.0, burst), _tint(PALE, 1.0 - burst), 2.0)


## Cieco: un colpo secco che arriva dal buio, alle spalle, e l'eco che torna al faro. Dalla lanterna non parte niente: lui
## non guarda. Con meno lampi è già arrivato, e sfuma.
func _draw_echo(at: Vector2, progress: float) -> void:
	var way := at.normalized()
	var fade := 1.0 - progress * progress
	var landed := 1.0 if gentle else minf(1.0, progress / KNOCK_LANDS)
	var tip := at + way * lerpf(KNOCK_PX, -1.0, landed)
	var butt := tip + way * KNOCK_PX
	draw_line(butt + way, tip - way, _tint(TAR, 0.9 * fade), 5.0)
	draw_line(butt, tip, _tint(BONE, fade), 3.0)
	if landed < 1.0:
		return
	var gone := 0.5 if gentle else (progress - KNOCK_LANDS) / (1.0 - KNOCK_LANDS)
	for i in 2:
		var radius := lerpf(ECHO_PX.x, ECHO_PX.y, gone) - i * 5.0
		if radius > 4.0:
			draw_arc(at, radius, way.angle() + PI - ECHO_HALF, way.angle() + PI + ECHO_HALF, 8, _tint(BONE, fade * (1.0 - 0.4 * i)), 2.0)


## Dito nel buio: una punta che indica chi il Cieco ha sentito oltre la luce.
func _draw_finger(at: Vector2, progress: float) -> void:
	var way := at.normalized()
	var side := way.orthogonal()
	var tip := at + way * FINGER_PX
	for half: float in [-1.0, 1.0]:
		draw_line(tip, tip + way * 5.0 + side * 5.0 * half, _tint(BONE, 0.9 * (1.0 - progress * progress)), 2.0)


## Voci lontane: da una parte e dall'altra si stringono attorno a chi entra nella luce.
func _draw_voices(at: Vector2, progress: float) -> void:
	var alpha := 1.0 if gentle else sin(PI * minf(1.0, 0.25 + progress * 0.75))
	for i in 2:
		var radius := (VOICES_PX.x + VOICES_PX.y) / 2.0 if gentle else lerpf(VOICES_PX.x, VOICES_PX.y, progress)
		radius += i * 5.0
		for middle: float in [0.0, PI]:
			draw_arc(at, radius, middle - 0.5, middle + 0.5, 8, _tint(SEA, alpha * (0.9 - 0.35 * i)), 2.0)


## La lenza tesa dal faro a chi è agganciato, con l'amo in fondo. `flown` è quanta strada ha già fatto l'amo.
func _draw_line_to(at: Vector2, flown: float, alpha: float) -> void:
	var way := (at - LANTERN).normalized()
	var tip := LANTERN.lerp(at, flown)
	draw_line(LANTERN, tip, Color(TAR, 0.55 * alpha), 3.0)
	draw_line(LANTERN, tip, Color(SALT, 0.95 * alpha), 1.0)
	_draw_hook(tip, way, alpha)


## La scia di chi è trascinato verso il faro: due solchi nell'acqua che si aprono alle sue spalle, e sfumano.
func _draw_wake(at: Vector2, half: float) -> void:
	var out := at.normalized()
	var parts := 3 if half <= 6.0 else 5
	for turn: float in [-1.0, 1.0]:
		var side := out.orthogonal() * turn
		for i in parts:
			var from := at + out * (half + 3.0 + 8.0 * i) + side * (half + 3.0 * i)
			draw_line(from, from + out * 6.0 + side * 2.0, Color(SALT, 0.6 * (1.0 - float(i) / parts)), 2.0 if i < parts - 2 else 1.0)


## Le tre forme si distinguono anche ferme, da qualunque parte stia lei: dritta, a onde, curva da un lato solo.
func _draw_fish_line(mouth: Vector2, state: StringName, since: float, time: float) -> void:
	var tip := LANTERN.lerp(mouth, 1.0 if gentle else minf(1.0, since / CAST_S))
	var points := fish_line_points(tip, state, time / (GENTLE_QUIVER if gentle else 1.0))
	var is_shaking := state == &"trema"
	draw_polyline(points, Color(TAR, 0.75), 5.0 if is_shaking else 4.0)
	draw_polyline(points, PALE if is_shaking else SALT, 2.0)
	_draw_hook(tip, (tip - points[-2]).normalized(), 1.0)


static func fish_line_points(tip: Vector2, state: StringName, time: float) -> PackedVector2Array:
	var length := LANTERN.distance_to(tip)
	var side := (tip - LANTERN).normalized().orthogonal()
	# Molle pende dal lato che va più in basso. Quasi verticale non ne ha uno: si piega sempre dalla stessa parte.
	var hang := side * (signf(side.y) if absf(side.y) > UPRIGHT else signf(side.x))
	var parts := 1 if state == &"tesa" else maxi(12, int(length / 3.0))
	var points := PackedVector2Array()
	for i in parts + 1:
		var along := float(i) / parts
		var off := Vector2.ZERO
		if state == &"trema":
			off = side * QUIVER_PX * sqrt(sin(along * PI)) * sin(TAU * (along * length / QUIVER_LONG_PX - time * QUIVERS_PER_S))
		elif state == &"molle":
			off = hang * SAG_PX * sin(along * PI)
		points.append(LANTERN.lerp(tip, along) + off)
	return points


## L'amo: la curva guarda indietro, verso il faro.
func _draw_hook(tip: Vector2, way: Vector2, alpha: float) -> void:
	var bend := tip - way * 2.0 + way.orthogonal() * 2.5
	var from := way.angle() - PI / 2.0
	draw_arc(bend, 2.5, from, from + PI * 1.15, 8, Color(TAR, alpha), 3.0)
	draw_arc(bend, 2.5, from, from + PI * 1.15, 8, Color(SALT, alpha), 1.5)


## La lenza che si allenta quando lo lascia. Con meno lampi sfuma e basta.
func _draw_slack(at: Vector2, progress: float) -> void:
	const PARTS := 8
	var points := PackedVector2Array()
	for i in PARTS + 1:
		var along := float(i) / PARTS
		var sag := 0.0 if gentle else SLACK_PX * progress * sin(along * PI)
		points.append(LANTERN.lerp(at.lerp(LANTERN, 0.0 if gentle else 0.35 * progress), along) + Vector2(0, sag))
	draw_polyline(points, _tint(SALT, 0.9 * (1.0 - progress)), 1.0)


## La rete addosso a chi entra sul Bordo: maglie a rombi larghe quanto lui, con i piombi in basso.
func _draw_net(at: Vector2, half: Vector2, progress: float) -> void:
	var fallen := 1.0 if gentle else minf(1.0, progress / NET_FALLS)
	var alpha := minf(1.0, 4.0 * (1.0 - progress)) * (minf(1.0, progress / NET_FALLS) if gentle else 1.0)
	var size := half * lerpf(NET_FROM, 1.0, fallen)
	var center := at - Vector2(0, 8.0 * (1.0 - fallen))
	var mesh := net_mesh(size)
	var shifted := PackedVector2Array()
	var placed := PackedVector2Array()
	for point in mesh:
		placed.append(center + point)
		shifted.append(center + point + Vector2(0, 1))
	draw_multiline(shifted, Color(TAR, 0.5 * alpha), 1.0)
	draw_multiline(placed, Color(BONE, 0.7 * alpha), 1.0)
	for i in 5:
		var along := PI * (i + 1.0) / 6.0
		_dot(center + Vector2(cos(along) * size.x, sin(along) * size.y), 2.0, Color(BONE, 0.9 * alpha))


## I fili della rete attorno al suo centro, a coppie di estremi: due fasci di diagonali tagliati da un ovale.
static func net_mesh(half: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for way: Vector2 in [Vector2(1, 1).normalized(), Vector2(1, -1).normalized()]:
		var side := way.orthogonal()
		var reach_px := maxf(half.x, half.y)
		var steps := ceili(reach_px / MESH_PX)
		for i in range(-steps, steps + 1):
			var from := side * (i * MESH_PX)
			# Dove la retta from + way * t incontra l'ovale.
			var a := (way / half).length_squared()
			var b := (from / half).dot(way / half)
			var c := (from / half).length_squared() - 1.0
			var inside_root := b * b - a * c
			if inside_root > 0.0:
				points.append(from + way * ((-b - sqrt(inside_root)) / a))
				points.append(from + way * ((-b + sqrt(inside_root)) / a))
	return points


## Cima di salvataggio: due giri di corda attorno a chi è arrivato, legata ai piedi del faro.
func _draw_mooring(at: Vector2, half: Vector2, alpha: float) -> void:
	var near := at - at.normalized() * half.x * 0.6
	_draw_twine([Vector2(0, 9), near], alpha)
	for height: float in [-0.15, 0.3]:
		var loop := PackedVector2Array()
		for i in 9:
			var along := PI * i / 8.0
			loop.append(at + Vector2(cos(along) * half.x * 0.75, half.y * height + sin(along) * 3.0))
		_draw_twine(loop, alpha)


## Una corda grossa: scura attorno, calda, con i trefoli chiari.
func _draw_twine(points: PackedVector2Array, alpha: float) -> void:
	draw_polyline(points, Color(TAR, alpha), 4.0)
	draw_polyline(points, Color(WARM.darkened(0.25), alpha), 2.0)
	for i in points.size() - 1:
		var long := points[i].distance_to(points[i + 1])
		for k in ceili(long / 4.0):
			_dot(points[i].move_toward(points[i + 1], k * 4.0), 1.0, Color(PALE, alpha))


## Sutura: un pezzo di filo di luce che dal nemico morto corre a ricucire il faro. Con meno lampi il filo è
## tutto teso e sfuma.
func _draw_thread(at: Vector2, progress: float) -> void:
	const PARTS := 10
	var from := 0.0 if gentle else maxf(0.0, progress * (1.0 + THREAD_PART) - THREAD_PART)
	var to := 1.0 if gentle else minf(1.0, progress * (1.0 + THREAD_PART))
	var bend := (LANTERN - at).orthogonal().normalized() * THREAD_BEND_PX
	var points := PackedVector2Array()
	for i in PARTS + 1:
		var along := lerpf(from, to, float(i) / PARTS)
		points.append(at.lerp(LANTERN, along) + bend * sin(along * TAU) * 0.5)
	draw_polyline(points, _tint(WARM, 0.5), 4.0)
	draw_polyline(points, _tint(PALE, 1.0), 1.5)


## A che punto della salita sono le toppe, da 0 a 1. Con meno lampi stanno ferme.
func patch_rises() -> Array[float]:
	var rises: Array[float] = []
	for i in PATCHES_X.size():
		var phase := (i + 0.5) / PATCHES_X.size()
		rises.append(phase if gentle else fmod(phase + _patch_time / PATCH_RISE_S, 1.0))
	return rises


## Rattoppo: toppe di luce calda, ognuna con i suoi punti, che salgono sul faro.
func _draw_patches() -> void:
	var rises := patch_rises()
	for i in rises.size():
		var alpha := _patch_alpha * (1.0 if gentle else minf(1.0, 3.0 * sin(rises[i] * PI)))
		var at := Vector2(PATCHES_X[i], lerpf(PATCH_RISE_PX.x, PATCH_RISE_PX.y, rises[i])).round()
		# Il contorno scuro la stacca dalla luce, che è dello stesso colore.
		draw_rect(Rect2(at - Vector2(5, 4), Vector2(10, 8)), Color(TAR, alpha))
		draw_rect(Rect2(at - Vector2(4, 3), Vector2(8, 6)), Color(WARM, alpha))
		draw_rect(Rect2(at - Vector2(3, 0), Vector2(6, 1)), Color(PALE, alpha))
		draw_rect(Rect2(at - Vector2(0, 2), Vector2(1, 4)), Color(PALE, alpha))


## Guardiano: un raggio di luce largo quanto la fila che colpisce.
func _draw_beam(at: Vector2, progress: float) -> void:
	var fade := 1.0 - progress
	var outline := beam_outline(at)
	if outline.is_empty():
		return
	draw_colored_polygon(outline, _tint(WARM, 0.5 * fade))
	draw_line(LANTERN, at.limit_length(_light_px + beyond_px), _tint(WARM.lightened(0.5), 0.9 * fade), 2.0)


## Il contorno del raggio che arriva fino ad `at`, largo quanto quello vero per tutta la lunghezza: solo
## attaccato al faro si stringe sulla lanterna, se la lanterna gli sta dietro (con un raggio molto corto può
## non starci, e il contorno si incrocerebbe). Non esce dalla luce, o da dove arriva il Razzo, nemmeno se si accorcia dopo il colpo: se
## ne resta troppo poca è vuoto.
func beam_outline(at: Vector2) -> PackedVector2Array:
	var lit_px := _light_px + beyond_px
	if lit_px <= maxf(beam_half_px, BEAM_TAPER_PX):
		return PackedVector2Array()
	var way := at.normalized()
	var side := way.orthogonal() * beam_half_px
	# Dove finiscono i lati: su un bersaglio al limite della luce, un po' prima di lui.
	var far := minf(at.length(), sqrt(lit_px * lit_px - beam_half_px * beam_half_px))
	var near := minf(BEAM_TAPER_PX, far / 2.0)
	var start := way * near
	var end := way * far
	var tip := way * minf(at.length() + beam_half_px, lit_px)
	var outline := PackedVector2Array([start - side, end - side, tip, end + side, start + side])
	# Un pixel di margine: con la lanterna quasi sulla base verrebbe una scheggia.
	if LANTERN.dot(way) <= near - 1.0:
		outline.insert(0, LANTERN)
	return outline


## Risacca: un'onda di luce che corre verso il buio e si infrange dove la luce finisce, mai oltre.
## Con meno lampi è un anello che si allarga appena e sfuma.
func _draw_wave(at: Vector2, progress: float) -> void:
	var way := at.normalized()
	var shore := minf(at.length(), _light_px) - 2.5
	if shore <= WAVE_RUN_PX:
		return
	if gentle:
		var radius := lerpf(WAVE_RING_PX.x, WAVE_RING_PX.y, progress)
		var center := way * minf(at.length(), _light_px - WAVE_RING_PX.y - 2.0)
		_draw_crest(_arc(center, radius, 0.0, PI), _tint(PALE, 1.0), 3.0)
		return
	var run := minf(1.0, progress / WAVE_RUN_PART)
	var fade := 1.0 - maxf(0.0, progress - WAVE_RUN_PART) / (1.0 - WAVE_RUN_PART)
	var front := shore - WAVE_RUN_PX * (1.0 - run * run)
	for i in 3:
		var radius := front - 5.0 * i
		var half := (WAVE_HALF_PX - 4.0 * i) / radius
		_draw_crest(_arc(Vector2.ZERO, radius, way.angle(), half),
				_tint(PALE if i == 0 else WARM, fade * (1.0 - 0.25 * i)), 4.0 - i)


func _arc(center: Vector2, radius: float, angle: float, half: float) -> PackedVector2Array:
	const PARTS := 10
	var points := PackedVector2Array()
	for i in PARTS + 1:
		points.append(center + Vector2.from_angle(angle + lerpf(-half, half, float(i) / PARTS)) * radius)
	return points


func _draw_crest(points: PackedVector2Array, color: Color, width: float) -> void:
	draw_polyline(points, color, width)


## Il momento giusto è riuscito: un chiarore caldo che si apre piano, senza lampi, e due cerchi. Con meno lampi stanno
## fermi e sfumano.
## Il Soffio trattiene il fiato: l'aria corre verso la sua bocca da tutte le parti.
func _draw_air(at: Vector2) -> void:
	for i in AIR_LINES:
		var way := Vector2.from_angle(TAU * i / AIR_LINES + 0.3 * (i % 3))
		var share := fposmod(_air_time / AIR_S + i * 0.37, 1.0)
		var from := lerpf(AIR_PX.x, AIR_PX.y, share * share)
		var alpha := sin(share * PI) * (0.45 if gentle else 0.8)
		draw_line(at + way * from, at + way * (from + AIR_LONG_PX * (0.5 + share)), Color(AIR, alpha), 2.0)


## Il soffio: tre onde d'aria che dalla sua bocca vanno verso il faro.
func _draw_gust(at: Vector2, progress: float) -> void:
	var angle := (-at).angle()
	for i in 3:
		var share := clampf(progress * 1.5 - 0.2 * i, 0.0, 1.0)
		if share > 0.0 and share < 1.0:
			draw_polyline(_arc(at, lerpf(12.0, GUST_PX, sqrt(share)), angle, GUST_HALF),
					_tint(AIR, 0.8 * (1.0 - share)), 3.0 - 0.6 * i)


## Il fiato spezzato: l'aria gli scappa da tutte le parti, a pezzi.
func _draw_gasp(at: Vector2, progress: float) -> void:
	var far := lerpf(8.0, 34.0, sqrt(progress))
	for i in 9:
		var way := Vector2.from_angle(TAU * i / 9.0 + 0.2 * (i % 2))
		_dot(at + way * far * (0.75 + 0.25 * (i % 3)), 4.0 if progress < 0.5 else 2.0, _tint(AIR, 1.0 - progress))


## La corda tesa, dal casco al buio.
## Prima di tendersi pende: in mezzo cede verso il basso.
func _draw_rope(at: Vector2, way: Vector2, tension: float, seen: float) -> void:
	const STEPS := 22
	var points := PackedVector2Array()
	for i in STEPS + 1:
		var share := float(i) / STEPS
		points.append(at + way * ROPE_PX * share + Vector2(0, sin(share * PI) * 26.0 * (1.0 - tension)))
	for i in STEPS:
		var alpha := 0.95 * seen * minf(1.0, tension * 3.0) * (1.0 - float(i) / STEPS)
		draw_line(points[i], points[i + 1], Color(BONE if i % 2 == 0 else EARTH, alpha), 2.0)


func _draw_moment(at: Vector2, progress: float) -> void:
	var seen := sin(sqrt(progress) * PI)
	var radius := MOMENT_PX.y * 0.7 if gentle else lerpf(MOMENT_PX.x, MOMENT_PX.y, sqrt(progress))
	draw_circle(at, radius, _tint(WARM, 0.16 * seen))
	draw_arc(at, radius, 0.0, TAU, 40, _tint(PALE, 0.85 * seen), 3.0)
	draw_arc(at, radius * 0.68, 0.0, TAU, 32, _tint(WARM, 0.6 * seen), 2.0)


func _draw_burst(at: Vector2, progress: float) -> void:
	draw_arc(at, _burst_px * sqrt(progress), 0.0, TAU, 24, _tint(BONE, 1.0 - progress), 3.0 - 2.0 * progress)


func _draw_splinter(at: Vector2, progress: float) -> void:
	var tip := at.lerp(LANTERN, progress)
	draw_line(tip, tip + at.normalized() * 8.0, _tint(BONE, 1.0), 2.0)


func _draw_impact(at: Vector2, progress: float) -> void:
	for i in 5:
		var ray := Vector2.from_angle(at.angle() + (i - 2) * 0.5)
		var from := ray * (8.0 + 8.0 * progress)
		draw_line(from, from + ray * 5.0, _tint(BONE, 1.0 - progress), 2.0)


func _draw_clods(at: Vector2, progress: float, color: Color) -> void:
	for way in CLODS:
		_dot(at + Vector2(way.x * progress, way.y * sin(progress * PI)), 2.0, Color(color, 1.0 - progress))


## Un orlo di terra davanti ai piedi.
func _draw_pit(at: Vector2) -> void:
	draw_rect(Rect2(at.round() + Vector2(-PIT_HALF_PX, -2), Vector2(2.0 * PIT_HALF_PX, 4)), EARTH.darkened(0.55))
	for i in 5:
		_dot(at + Vector2(-8 + i * 4, -3 if i % 2 == 0 else -1), 3.0, EARTH)


## Una pozza attorno ai piedi, appena più chiara del buio: di chiaro lì ci sono solo gli occhi.
func _draw_mud(at: Vector2) -> void:
	var rim := PackedVector2Array()
	for i in 16:
		rim.append(at.round() + Vector2.from_angle(TAU * i / 16.0) * MUD_HALF)
	draw_colored_polygon(rim, EARTH.darkened(0.72))
	for i in 7:
		var way := Vector2.from_angle(PI * i / 6.0)
		_dot(at + way * MUD_HALF + Vector2(0, -2.0 * float(i % 3 == 0)), 2.0 + float(i % 2), EARTH.darkened(0.4))


func _draw_names() -> void:
	if _names_left == 0.0:
		return
	var alpha := minf(1.0, minf(_names_left, NAMES_S - _names_left) / NAMES_FADE_S)
	var names := shown_names()
	for band in names:
		var text := Db.text("fascia.%s" % band)
		var size := NAMES_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAMES_FONT_PX)
		var at := (names[band] + Vector2(-size.x / 2.0, NAMES_FONT.get_ascent(NAMES_FONT_PX) - size.y / 2.0)).round()
		draw_string_outline(NAMES_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAMES_FONT_PX, 5, Color(NIGHT, alpha))
		draw_string(NAMES_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAMES_FONT_PX, Color(PALE, alpha))


func _dot(at: Vector2, side: float, color: Color) -> void:
	draw_rect(Rect2((at - Vector2(side, side) / 2.0).round(), Vector2(side, side)), color)
