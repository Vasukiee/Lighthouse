class_name Arena
extends Node2D
## Il campo di gioco: faro, isola, mare, buio e nemici. Legge il combattimento e non decide nulla.
## L'origine è il centro del faro: chi la usa la sposta dove vuole, la nebbia copre comunque lo schermo.
## I piani (z_index) sono negativi, così l'interfaccia nella stessa scena resta sopra:
## terra alla luce -4, corpi -3, nebbia -2, faro e segni degli attacchi -1, occhi 0.

const PX_PER_M := 12.0
## Fotogrammi di camminata per ogni metro percorso.
const STEPS_PER_M := 3.0
## Sfasamento tra un nemico e l'altro, perché non sbattano gli occhi insieme.
const PHASE_S := 0.73
## Anteprima: posti fissi, tutti oltre la luce più larga. Gradi dal lato d'arrivo e metri dal faro.
const PREVIEW_PLACES: Array[Vector2] = [
	Vector2(-27.0, 10.6), Vector2(17.0, 10.6), Vector2(-17.0, 13.2), Vector2(27.0, 13.2),
]
const PREVIEW_BOSS_PLACE := Vector2(0.0, 12.4)
const PREVIEW_ON_S := Vector2(0.3, 0.8)
const PREVIEW_OFF_S := Vector2(0.6, 1.6)
## Con meno lampi: quanto ci mettono gli occhi a sfumare, e quante volte più a lungo restano così.
const GENTLE_FADE_S := 0.8
const GENTLE_SLOWDOWN := 3.0

## Il faro colpito trema: pixel, scosse al secondo e durata.
const SHAKE_PX := 2.0
const SHAKES_PER_S := 14.0
const SHAKE_S := 0.3
const TOWER_HIT_COLOR := Color(2.2, 2.2, 2.4)
## Quanto si vede la linea in fondo a una fascia, e quella attorno alla fascia di chi combatte.
const LINE := 0.09
const HOME_LINE := 0.22
## Quanto restano staccate almeno due linee: due quadretti di fog.gdshader.
const LINES_APART_PX := 4.0
## Sotto quanti radianti di differenza due raggi insieme si disegnano come uno.
const SAME_BEAM := 0.02
## Quanto si vedono le mani rimaste al buio.
const HANDS_IN_DARK := 0.4

const ENEMY_SCENE: PackedScene = preload("res://view/enemy_view.tscn")

## uid del nemico → EnemyView.
var views: Dictionary[int, EnemyView] = {}
var preview_views: Array[EnemyView] = []

## Per chi è infastidito dai lampi: gli occhi in anteprima sfumano, e niente bagliori improvvisi.
var gentle := false:
	set(value):
		gentle = value
		effects.gentle = value
		for view: EnemyView in views.values() + preview_views + _dying + _watching:
			view.gentle = value

## La fine della partita, da quando comincia: vedi Ending.open().
var ending: Ending
## Quanto si muovono nebbia e mare: a partita persa si fermano piano, da 1 a 0.
var calm := 1.0

## A ×4 dirada i lampi. La velocità gliela dà chi fa scorrere il tempo.
var pace := Pace.new()

var _combat: Combat
## Le fasce in cui dà il meglio chi combatte.
var _home: Array[StringName] = []
## Quanto sfuma il bordo della luce, in pixel.
var _edge_px: float = Db.rules().luce.bordo_m * PX_PER_M
var _least_light_m: float = Db.rules().luce.effettiva_min_m
## Raggio della luce per cui sono già calcolate le fasce, in metri.
var _bands_light := -1.0
## Le passive di chi aiuta in questo round. Con le Mani la Fossa non c'è: è solo di chi combatte.
var _hands_on := false
var _marks_on := false
## Chi è appena morto e si sta spegnendo.
var _dying: Array[EnemyView] = []
## Chi guarda dal buio a partita persa, vedi add_eyes().
var _watching: Array[EnemyView] = []
## Chi ha ricevuto un colpo che il ritmo ha taciuto → {source, power, angle, explodes}: da chi, &"" se da
## un'esplosione, quanto era forte lo sguardo, dove puntava il raggio e se morendo è esploso. Si vede con il
## prossimo attacco, o da solo.
var _withheld: Dictionary[EnemyView, Dictionary] = {}
## Quanto passa tra due attacchi a ×2, e quanto manca a mostrare da soli i colpi taciuti.
var _attack_wait_s := 0.0
var _alone_left := 0.0
## Da 1, faro appena colpito, a 0.
var _shake := 0.0
var _time := 0.0
## Il mare e la nebbia hanno un tempo loro: con meno lampi va più piano, e cambiando l'impostazione non salta.
var _weather_time := 0.0
## Quali viste in anteprima sono accese, anche se stanno ancora sfumando.
var _lit: Array[bool] = []
## Quanto manca al prossimo cambio, acceso o spento, di ogni vista in anteprima.
var _blink_left := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()

@onready var fog: ColorRect = $Fog
@onready var tower: Sprite2D = $Tower
@onready var upgrades: TowerUpgrades = $Upgrades
@onready var effects: Effects = $Effects
@onready var _enemies: Node2D = $Enemies
@onready var _fog_material: ShaderMaterial = fog.material
## Tutti quelli che dipendono dalla luce del faro.
@onready var _lit_materials: Array[ShaderMaterial] = [
	_fog_material, EnemyView.BODY_MATERIAL, EnemyView.HANDS_MATERIAL, upgrades.salt.material,
]


func _ready() -> void:
	for shader_material: ShaderMaterial in _lit_materials:
		shader_material.set_shader_parameter("edge_px", _edge_px)
	upgrades.setup(tower)
	_fog_material.set_shader_parameter("night", Coast.colours(Coast.NIGHT))
	_fog_material.set_shader_parameter("day_colours", Coast.colours(Coast.DAY))
	_fog_material.set_shader_parameter("day_wave", Sea.DAY_WAVE)
	# I materiali sono gli stessi per ogni campo: quello di prima può averli lasciati al buio o di giorno.
	for look: String in Ending.LOOKS:
		show_look(look, Ending.LOOKS[look])
	_fog_material.set_shader_parameter("sea_deep", Sea.DEEP)
	_fog_material.set_shader_parameter("sea_wave", Sea.WAVE)
	set_light(Db.rules().luce.modi.larga.raggio_m)
	set_notify_transform(true)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_node_ready():
		_layout()


## Collega un combattimento e toglie l'anteprima. Poi va chiamato sync() a ogni fotogramma.
func bind(c: Combat) -> void:
	_clear()
	_combat = c
	_hands_on = Abilities.is_passive_on(c.state, &"becchino")
	_marks_on = Abilities.is_passive_on(c.state, &"veggente")
	var active := c.state.active()
	var home: Array[StringName] = []
	# Le prove dell'arena possono fare a meno degli eroi.
	if active != &"":
		home = Abilities.home_bands(c.state, active)
	set_bands(c.light, home)


## Mostra gli occhi del primo gruppo: `p` viene da RoundGen.preview(). Le paia sono sempre quattro,
## perché il numero vero non si deve capire. I boss si vedono tutti, ognuno dal suo lato. Con un dizionario vuoto non si vede nulla.
func show_preview(p: Dictionary) -> void:
	_clear()
	_combat = null
	if p.is_empty():
		return
	# Stessa anteprima, stesso ritmo.
	_rng.seed = hash(p)
	for i in PREVIEW_PLACES.size():
		_add_preview(p.kinds[i % p.kinds.size()], p.side, PREVIEW_PLACES[i])
	for i in p.bosses.size():
		_add_preview(p.bosses[i], p.boss_sides[i], PREVIEW_BOSS_PLACE)


## Raggio della luce, in metri. Nel buio i segni a terra non restano, anche se il combattimento è fermo.
func set_light(m: float) -> void:
	for shader_material: ShaderMaterial in _lit_materials:
		shader_material.set_shader_parameter("light_px", m * PX_PER_M)
	# In combattimento la luce non scende mai sotto il minimo: più in basso il faro si sta spegnendo.
	EnemyView.HANDS_MATERIAL.set_shader_parameter("dark_alpha", HANDS_IN_DARK * minf(1.0, m / _least_light_m))
	effects.set_light(m * PX_PER_M)
	upgrades.set_light(m * PX_PER_M)
	_show_bands(m)


## Uno degli aspetti di Ending.LOOKS: quanto il faro fa ancora luce vale anche per i corpi, le linee anche per il Sale
## che ci sta in mezzo, il resto è della nebbia.
func show_look(look: String, value: float) -> void:
	_fog_material.set_shader_parameter(look, value)
	if look == "lines_seen":
		upgrades.salt.material.set_shader_parameter(look, value)
	elif look == "burning":
		for shader_material: ShaderMaterial in [EnemyView.BODY_MATERIAL, EnemyView.HANDS_MATERIAL]:
			shader_material.set_shader_parameter(look, value)


## La luce, in metri, e le fasce in cui dà il meglio chi combatte, che si vedono più marcate.
func set_bands(light_m: float, home: Array[StringName]) -> void:
	_home = home
	_bands_light = -1.0
	set_light(light_m)


## Scrive per un momento il nome di ogni fascia accesa. Solo in preparazione.
func show_band_names() -> void:
	if _combat == null:
		effects.show_names()


## Mostra ciò che è successo: `events` viene da Combat.events. Va chiamato prima di sync(), che
## toglie i morti: così si sa ancora dov'erano.
func react(events: Array[Dictionary]) -> void:
	# Chi è attivo firma anche i danni delle esplosioni: tra l'esplosione di un nemico e la sua morte
	# i colpi non sono attacchi.
	var exploding: Array[int] = []
	var pierced: Array[EnemyView] = []
	# Ciò che si può mostrare in questo fotogramma: tutto, se il gioco non corre.
	var shown := {}
	# Con meno lampi no: i segni si accenderebbero in metà tempo, più bruschi.
	effects.haste = 1.0 if gentle else pace.haste()
	for event in events:
		var view: EnemyView = views.get(event.uid)
		match event.type:
			&"hit" when view != null:
				if not exploding.is_empty():
					# Si vede con l'attacco che ha provocato l'esplosione: nello stesso istante, senza un lampo in più.
					if _is_shown(&"attack", Pace.attack_gap_s(_combat), shown):
						view.hit()
					elif view not in _withheld:
						_withheld[view] = {source = &""}
					continue
				if event.source == &"guardiano":
					pierced.append(view)
				if not _is_shown(&"attack", Pace.attack_gap_s(_combat), shown):
					_withheld[view] = {source = event.source, power = _focus_power(event.source)}
					continue
				_withheld.erase(view)
				view.hit()
				_show_attack(event.source, view.position, _focus_power(event.source))
			&"explosion":
				exploding.append(event.uid)
				if view in _withheld:
					_withheld[view].explodes = true
				elif view != null and _is_shown(&"explosion", Pace.CROWD_GAP_S, shown):
					effects.add(&"burst", view.position)
			&"die":
				exploding.erase(event.uid)
			&"tower_hit" when view != null and _is_shown(&"tower", Pace.CROWD_GAP_S, shown):
				_shake = 1.0
				var far: bool = view.position.length() > 2.0 * Db.rules().nemici.contatto_m * PX_PER_M
				effects.add(&"splinter" if far else &"impact", view.position)
			&"fossa":
				for uid: int in event.uids:
					if uid in views:
						effects.add(&"clods", _ground(views[uid], Effects.CLODS_BOX))
			&"hands" when _has_view(event.uid):
				view = views[event.uid]
				view.grab(event.duration_s)
				effects.add(&"clods", _ground(view, Effects.CLODS_BOX))
			&"mark" when _has_view(event.uid):
				views[event.uid].stamp()
			&"wave" when _has_view(event.uid) and _is_shown(&"wave", Pace.WAVE_GAP_S, shown):
				effects.add(&"wave", views[event.uid].position)
			&"suture" when _has_view(event.uid) and _is_shown(&"thread", Pace.CROWD_GAP_S, shown):
				effects.add(&"thread", views[event.uid].position)
			&"artifact" when event.id in Effects.DURATIONS:
				effects.add(event.id, Vector2.ZERO)
	# Direzione → fin dove arriva il raggio.
	var beams: Dictionary[float, float] = {}
	if not pierced.is_empty():
		effects.beam_half_px = Abilities.beam_half_width_m(_combat.state) * PX_PER_M
		# Il primo è quello a cui si mira, non per forza il più vicino. Il raggio arriva fino al più lontano.
		var angle := _beam_angle(pierced[0].position)
		for view in pierced:
			if view in _withheld:
				_withheld[view].angle = angle
			else:
				_lengthen(beams, angle, view)
	if shown.get(&"attack", false):
		_attack_wait_s = Pace.attack_wait_s(_combat)
		_show_withheld(beams, shown)


## Allinea nemici e luce al combattimento. `alpha` va da 0 (passo precedente) a 1 (passo attuale).
func sync(alpha: float) -> void:
	set_light(_combat.light)
	effects.lasting = _combat.state.artifact if _combat.artifact_ticks > 0 else &""
	effects.patching = _combat.patching
	# Con Occhio nel buio da solo il raggio resta disegnato alla luce, come sempre.
	effects.beyond_px = _combat.attacks.beyond_light_m() * PX_PER_M if _combat.is_artifact_on(&"razzo") else 0.0
	var gone := views.duplicate()
	effects.pits.clear()
	var lit_px := _lit_px()
	for e in _combat.enemies:
		gone.erase(e.uid)
		if e.uid not in views:
			views[e.uid] = _add_view(e.kind)
		var view := views[e.uid]
		var r := lerpf(e.prev_r, e.r, alpha)
		view.position = Vector2.from_angle(e.angle) * r * PX_PER_M
		view.face_tower()
		# I passi seguono la strada fatta: chi è fermo non cammina sul posto.
		view.walk(e.uid - floori(r * STEPS_PER_M))
		# Come Combat.is_marked(), ma la passiva è già controllata in bind(): rifarlo qui, per ognuno e a ogni
		# fotogramma, costa. A luce spenta il segno resta, anche se non conta più.
		view.marked = e.marked and _marks_on
		var stuck := e.stun_t > Combat.EPSILON
		# Le mani si vedono finché tengono, anche se intanto la luce si è accorciata: si deve capire perché è
		# fermo. La fossa invece al buio non c'è.
		if _hands_on:
			view.hold(e.stun_t + (1.0 - alpha) * Combat.TICK if stuck else 0.0, lit_px)
		elif stuck and e.r <= _combat.light:
			effects.pits.append(_ground(view, Effects.PIT_BOX))
	show_orders()
	for uid: int in gone:
		var view := views[uid]
		views.erase(uid)
		_dying.append(view)
		view.hold(0.0)
		if view not in _withheld:
			_raise_dust(view)


## Per quanto ancora si guarda morire un boss, in secondi: 0 se nessuno.
func deaths_left_s() -> float:
	var result := 0.0
	for view in _dying:
		# Se il colpo ancora non si è visto, comincia a morire solo dopo.
		var waits := maxf(0.0, _alone_left) if view in _withheld and view.death_left_s() > 0.0 else 0.0
		result = maxf(result, waits + view.death_left_s())
	return result


## Segna sul campo gli ordini in corso: chi è fissato e dove resta puntato il raggio.
func show_orders() -> void:
	effects.hide_orders()
	var target := _combat.attacks.ordered_target()
	if target != null and target.uid in views:
		effects.target_at = views[target.uid].position
	var standing := _combat.state.standing_order
	if standing.get("kind") == &"direction":
		effects.direction = standing.angle


## Fa scorrere nebbia, mare, occhi e lampeggi. Lo chiama _process(): qui il tempo si può anche dare a mano.
func advance(delta: float) -> void:
	_time += delta
	pace.advance(delta)
	_alone_left -= delta
	if _alone_left <= 0.0 and not _withheld.is_empty():
		# Un'attesa intera prima del prossimo: così nemmeno questo lampo è più fitto che a ×2.
		pace.allows(&"attack", _attack_wait_s)
		_show_withheld({}, {})
	_weather_time += delta * calm / (Sea.GENTLE_SLOWDOWN if gentle else 1.0)
	_fog_material.set_shader_parameter("time_s", _weather_time)
	_fog_material.set_shader_parameter("sea_drift", Sea.drift(_weather_time))
	for uid in views:
		views[uid].recover(delta)
		views[uid].animate(_time + uid * PHASE_S)
	for i in _watching.size():
		_watching[i].animate(_time + i * PHASE_S)
	for view in _dying:
		# Chi è morto di un colpo che ancora non si è visto aspetta.
		if view in _withheld:
			view.recover(delta)
		elif view.fade(delta):
			view.queue_free()
	_dying = _dying.filter(func(view: EnemyView) -> bool: return not view.is_queued_for_deletion())
	effects.advance(delta)
	_shake = maxf(0.0, _shake - delta / SHAKE_S)
	tower.position.x = SHAKE_PX * _shake * cos(_time * TAU * SHAKES_PER_S)
	tower.modulate = Color.WHITE if gentle else Color.WHITE.lerp(TOWER_HIT_COLOR, _shake)
	upgrades.follow()
	for i in preview_views.size():
		preview_views[i].animate(_time + i * PHASE_S, true)
		_blink_left[i] -= delta
		if _blink_left[i] <= 0.0:
			_lit[i] = not _lit[i]
			_blink_left[i] += _blink_duration(_lit[i])
		_show_blink(i, delta)


func _layout() -> void:
	var area := get_viewport_rect()
	fog.size = area.size
	fog.global_position = area.position
	for shader_material: ShaderMaterial in _lit_materials:
		shader_material.set_shader_parameter("center_px", global_position)


func _clear() -> void:
	for view in views.values() + preview_views + _dying + _watching:
		view.queue_free()
	views.clear()
	_dying.clear()
	_watching.clear()
	_withheld.clear()
	effects.clear()
	preview_views.clear()
	_blink_left.clear()
	_lit.clear()


func _show_bands(light_m: float) -> void:
	if light_m == _bands_light:
		return
	_bands_light = light_m
	var spans: Dictionary[StringName, Vector2] = {}
	var ends := Vector3.ZERO
	var home := Vector3.ZERO
	var lines := Vector3.ZERO
	var lines_px := Vector3.ZERO
	# La fascia prima di questa, verso il faro: la sua linea è anche il confine di questa.
	var before := -1
	var last_start := 0.0
	for i in Bands.ALL.size():
		var span := Bands.span(Bands.ALL[i], light_m) * PX_PER_M
		if span == Vector2.ZERO:
			continue
		spans[Bands.ALL[i]] = span
		ends[i] = span.y
		lines[i] = LINE
		lines_px[i] = span.y
		if Bands.ALL[i] in _home:
			home[i] = 1.0
			lines[i] = HOME_LINE
			if before >= 0:
				lines[before] = HOME_LINE
		last_start = lines_px[before] + LINES_APART_PX if before >= 0 else 0.0
		before = i
	# In fondo all'ultima fascia la luce è già spenta: la linea sta dove comincia a sfumare, ma non sopra
	# quella prima.
	if before >= 0:
		lines_px[before] = maxf(last_start, lines_px[before] - _edge_px)
	_fog_material.set_shader_parameter("ends_px", ends)
	_fog_material.set_shader_parameter("home", home)
	_fog_material.set_shader_parameter("lines_px", lines_px)
	_fog_material.set_shader_parameter("lines", lines)
	effects.bands = spans


## Vero se il nemico ha un disegno. A chi è nato in questo fotogramma lo dà adesso: ciò che gli è già
## successo si vede lo stesso.
func _has_view(uid: int) -> bool:
	if uid in views:
		return true
	for e in _combat.enemies:
		if e.uid == uid:
			views[uid] = _add_view(e.kind)
			views[uid].position = Vector2.from_angle(e.angle) * e.r * PX_PER_M
			return true
	return false


## Dove punta il raggio che ha colpito per primo chi sta in `first`: la direzione ordinata, se lo prende, o
## lui. Senza nessuno in quella direzione l'eroe ignora l'ordine, vedi Attacks.targets().
func _beam_angle(first: Vector2) -> float:
	var order := _combat.state.standing_order
	if order.get("kind") == &"direction":
		var along := first.rotated(-order.angle)
		# Un pixel in più: dal colpo a qui il nemico può essersi mosso.
		if along.x > 0.0 and absf(along.y) <= effects.beam_half_px + 1.0:
			return order.angle
	return first.angle()


## Vero se in questo fotogramma i lampi di un certo tipo si vedono, vedi Pace. Quelli insieme vanno insieme:
## la risposta resta in `shown`.
func _is_shown(kind: StringName, gap_s: float, shown: Dictionary) -> bool:
	if kind not in shown:
		shown[kind] = pace.allows(kind, gap_s)
	return shown[kind]


## Quanto è forte lo sguardo di chi colpisce adesso, da 0 a 1. Gli altri attacchi sono sempre uguali.
func _focus_power(source: StringName) -> float:
	return _combat.attacks.focus_bonus() / Db.character(source).abilita.bonus_max if source == &"veggente" else 1.0


## Il segno di un attacco su un nemico. Il raggio del Guardiano è uno per tutti: lo fa _show_withheld().
func _show_attack(source: StringName, at: Vector2, power: float) -> void:
	if source == &"becchino":
		effects.add(&"shovel", at)
	elif source == &"veggente":
		effects.add(&"gaze", at, power)
	elif source == &"cerusico":
		effects.add(&"cut", at)


## Mostra i colpi taciuti, ognuno dove il nemico si trova adesso, insieme ai raggi di questo attacco: `beams`,
## direzione → fin dove. Un raggio taciuto tiene la sua direzione, e se è la stessa ne basta uno.
func _show_withheld(beams: Dictionary[float, float], shown: Dictionary) -> void:
	_alone_left = Pace.ALONE_SHARE * _attack_wait_s
	for view in _withheld:
		var hit := _withheld[view]
		view.hit()
		if hit.source == &"guardiano":
			_lengthen(beams, hit.angle, view)
		else:
			_show_attack(hit.source, view.position, hit.get("power", 1.0))
		if hit.get("explodes", false) and _is_shown(&"explosion", Pace.CROWD_GAP_S, shown):
			effects.add(&"burst", view.position)
		if view in _dying:
			_raise_dust(view)
	_withheld.clear()
	for angle in beams:
		effects.add(&"beam", Vector2.from_angle(angle) * beams[angle])


## Fa arrivare fino a un nemico il raggio che punta ad `angle`. Due direzioni quasi uguali sono la stessa.
func _lengthen(beams: Dictionary[float, float], angle: float, view: EnemyView) -> void:
	for other in beams:
		if absf(angle_difference(other, angle)) < SAME_BEAM:
			angle = other
	beams[angle] = maxf(beams.get(angle, 0.0), view.position.length())


## La polvere di chi muore. Nel buio si spengono solo gli occhi. I boss non ne fanno: hanno una morte loro.
func _raise_dust(view: EnemyView) -> void:
	if not BossDeath.has(view.kind) and view.position.length() <= _combat.light * PX_PER_M:
		effects.add(&"dust", _ground(view, Effects.CLODS_BOX))


## Dove disegnare a terra, ai piedi di qualcuno, ciò che occupa `box`: sul bordo della luce si sposta verso
## il faro, perché al buio non si vede nulla.
func _ground(view: EnemyView, box: Rect2) -> Vector2:
	return Effects.inside(view.position + Vector2(0, view.body.texture.get_height() / 2.0), box, _lit_px())


## Fin dove la luce del combattimento è piena, in pixel: più in là sfuma.
func _lit_px() -> float:
	return _combat.light * PX_PER_M - _edge_px


func _add_view(kind: StringName) -> EnemyView:
	var view: EnemyView = ENEMY_SCENE.instantiate()
	_enemies.add_child(view)
	view.setup(kind)
	view.gentle = gentle
	return view


## Gli occhi di una creatura fermi nel buio, senza corpo: per la fine della partita. Chi la chiama li mette a posto.
func add_eyes(kind: StringName) -> EnemyView:
	var view := _add_view(kind)
	view.body.visible = false
	view.still = true
	_watching.append(view)
	return view


func _add_preview(kind: StringName, side: float, place: Vector2) -> void:
	var view := _add_view(kind)
	view.position = Vector2.from_angle(side + deg_to_rad(place.x)) * place.y * PX_PER_M
	view.face_tower()
	view.body.visible = false
	# Metà comincia da spenta, e ogni durata è estratta a parte: non vanno mai insieme.
	_lit.append(preview_views.size() % 2 == 0)
	_blink_left.append(_blink_duration(_lit[-1]))
	preview_views.append(view)
	_show_blink(preview_views.size() - 1, INF)


## Accende o spegne gli occhi di una vista in anteprima: di colpo, o piano se servono meno lampi.
func _show_blink(i: int, delta: float) -> void:
	var eyes := preview_views[i].eyes
	var target := float(_lit[i])
	eyes.modulate.a = move_toward(eyes.modulate.a, target, delta / GENTLE_FADE_S) if gentle else target
	eyes.visible = gentle or _lit[i]


func _blink_duration(lit: bool) -> float:
	var limits := PREVIEW_ON_S if lit else PREVIEW_OFF_S
	return _rng.randf_range(limits.x, limits.y) * (GENTLE_SLOWDOWN if gentle else 1.0)
