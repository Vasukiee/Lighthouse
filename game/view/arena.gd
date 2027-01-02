class_name Arena
extends Node2D
## Il campo di gioco: faro, isola, mare, buio e nemici. Legge il combattimento e non decide nulla.
## L'origine è il centro del faro: chi la usa la sposta dove vuole, la nebbia copre comunque lo schermo.
## I piani (z_index) sono negativi, così l'interfaccia nella stessa scena resta sopra:
## terra alla luce -4, corpi -3, nebbia -2, faro e segni degli attacchi -1, occhi 0.

const PX_PER_M := 12.0
## La rete si vede almeno per tanto, in tempo vero, e quanto ci mette la cima a comparire.
const NET_LEAST_S := 0.45
const MOOR_S := 0.12
## Fotogrammi di camminata per ogni metro percorso.
const STEPS_PER_M := 3.0
## Sfasamento tra un nemico e l'altro, perché non sbattano gli occhi insieme.
const PHASE_S := 0.73
## Anteprima: posti fissi, tutti oltre la luce più larga. Gradi dal lato d'arrivo e metri dal faro.
const PREVIEW_PLACES: Array[Vector2] = [
	Vector2(-27.0, 10.6), Vector2(17.0, 10.6), Vector2(-17.0, 13.2), Vector2(27.0, 13.2),
]
const PREVIEW_BOSS_PLACE := Vector2(0.0, 12.4)
## Il Relitto ha una fila di oblò così larga che sta più in là degli altri.
const PREVIEW_SHIP_PLACE := Vector2(0.0, 16.0)
## Dove si sceglie tra due ondate il campo è più basso: gli occhi stanno su un cerchio solo, più larghi, e nemmeno il
## boss sta più lontano.
const LOW_PREVIEW_PLACES: Array[Vector2] = [
	Vector2(-25.0, 10.6), Vector2(25.0, 10.6), Vector2(-44.0, 10.6), Vector2(44.0, 10.6),
]
const LOW_PREVIEW_BOSS_PLACE := Vector2(0.0, 10.6)
## Quanto restano dentro il campo.
const PREVIEW_EDGE_PX := 4.0
const PREVIEW_ON_S := Vector2(0.3, 0.8)
const PREVIEW_OFF_S := Vector2(0.6, 1.6)
## Con meno lampi: quanto ci mettono gli occhi a sfumare, e quante volte più a lungo restano così.
const GENTLE_FADE_S := 0.8
const GENTLE_SLOWDOWN := 3.0

## Il faro colpito trema: pixel, scosse al secondo e durata.
const SHAKE_PX := 2.0
const SHAKES_PER_S := 14.0
const SHAKE_S := 0.3
const TREMOR_S := 1.2
## Il Relitto oltre la luce si intravede: quanto, e in quanta strada da quando la prua entra nella luce.
const HULL_IN_DARK := 0.45
const HULL_SEEN_M := 2.0
## L'ombra c'è tutta già quando si intravede per questa parte. Poi, senza di lui, quanto ci mette a svanire.
const SHADE_IN := 0.5
const SHADE_OUT_S := 0.5
## Quanto resta tra il centro del Relitto al largo e il bordo del campo, al minimo: gli oblò sono un poco più su.
const SUNK_EDGE_PX := 16.0
## Fin dove, dietro la prua, un Calafato è ancora a bordo.
const ABOARD_M := 3.0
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

## Il duello con una Nemesi. Quanto ci mette la luce ad allargarsi da sola, quando si aprono gli occhi, e quanto aspetta.
const WIDEN_S := 1.4
const WIDEN_AFTER_S := 0.4
## In quanto si allarga, e poi torna, con l'Ampolla.
const POUR_S := 0.35
## Quanto ci mette la lampada a spegnersi e a riaccendersi, e con meno lampi. A ×4 la metà: deve starci tutto.
const DARK_FADE_S := 0.55
const GENTLE_DARK_FADE_S := 1.0
## Con meno lampi la luce cala tutta insieme, e intanto si stringe appena: fin qui.
const GENTLE_DARK_WIDE := 0.78
## In quanto si ferma il mare, e in quanto torna.
const HUSH_S := 0.5
const SEA_BACK_S := 2.0
## Chi lei rialza esce a ventaglio, di tanti pixel l'uno dall'altro: ammucchiati non si conterebbero.
const FAN_PX := 26.0
## In quanto il campo perde colore e lo ritrova mentre canta, con meno lampi. Senza, è subito.
const GENTLE_GREY_S := 0.5
## Chi sta sopra il grigio.
const ABOVE_GREY_Z := 3
## Lo stesso mentre la Nenia canta: a ×4 dura poco più di mezzo secondo.
const SONG_HUSH_S := 0.12
const SONG_BACK_S := 0.4
## Se vince lei, da quando ha colpito: fin quando la luce si abbassa, guarda, torna in mare, e la luce si riaccende. E
## quanta luce resta, e fin dove se ne va, in metri.
const DIM_S := 0.9
const LOOK_S := 2.4
const LEAVE_S := 3.7
const RELIT_S := 4.5
const DIM_M := 1.6
const SEA_M := 14.0

const ENEMY_SCENE: PackedScene = preload("res://view/enemy_view.tscn")
## Dove si vede aprirsi a vuoto la Fossa chiesta dal pulsante.
const EMPTY_PIT_AT := Vector2(0, 26)
## Dove sta la bocca del Soffio, e dove la corda è legata al casco del Palombaro, dal loro centro.
const BREATH_AT := Vector2(0, -14)
const ROPE_AT := Vector2(0, -32)
## Quanto oltre la luce viene tirato via, in metri.
const PULL_BEYOND_M := 3.0
const NEMESIS_SCENE: PackedScene = preload("res://view/nemesis_view.tscn")

## uid del nemico → EnemyView.
var views: Dictionary[int, EnemyView] = {}
var preview_views: Array[EnemyView] = []
## Quanto spazio c'è sopra e sotto il faro, in pixel, per gli occhi di show_preview() quando il campo è basso.
var room_px := INF:
	set(value):
		if value != room_px:
			room_px = value
			_keep_preview_inside()

## Per chi è infastidito dai lampi: gli occhi in anteprima sfumano, e niente bagliori improvvisi.
var gentle := false:
	set(value):
		gentle = value
		effects.gentle = value
		for view: EnemyView in views.values() + preview_views + _dying + _pulled + _watching + _leaving:
			view.gentle = value
		_echo.gentle = value
		if _veil != null:
			_veil.gentle = value

## Vero con la luce della Veglia: contro un boss cambia colore, vedi Lamp.
var follows_bosses := false:
	set(value):
		follows_bosses = value
		_set_lamp_now()

## La fine della partita, da quando comincia: vedi Ending.open().
var ending: Ending
## Quanto si muovono nebbia e mare: a partita persa si fermano piano, da 1 a 0.
var calm := 1.0

## A ×4 dirada i lampi. La velocità gliela dà chi fa scorrere il tempo.
var pace := Pace.new()

var _combat: Combat
## Lo stesso, se è un duello. Null negli altri.
var _duel: Duel
## Creatura → di chi porta gli occhi finché non arriva alla luce. Vuoto se gli occhi dicono il vero.
var _swaps: Dictionary[StringName, StringName] = {}
## Vero se l'anteprima è quella del campo basso.
var _is_low := false
## Vero finché nel duello non si sono ancora aperti gli occhi.
var _is_silent := false
## La luce prima degli occhi, e da quanto si sta allargando: INF se è già larga.
var _lamp_from_m := 0.0
var _lamp_s := INF
## L'Ampolla allarga la luce in un attimo, non di colpo: se sta agendo, da quanto è cambiata, e da dove è partita.
var _is_poured := false
var _pour_s := INF
var _pour_from_m := 0.0
## Quanto è spenta la lampada, da 0 a 1, e la luce prima e dopo, in metri: da spenta resta solo quella dell'Ampolla.
var _dark := 0.0
var _is_dimming := false
var _lit_m := 0.0
var _dark_m := 0.0
var _smoke: LampSmoke
## Il raggio disegnato l'ultima volta in combattimento.
var _shown_m := 0.0
## Il colore della luce, quello a cui sta andando, e per quale boss: &"" se per nessuno.
var _lamp := Lamp.AMBER
var _lamp_to := Lamp.AMBER
var _lamp_for := &""
## Quanto manca alla fine del passaggio, in secondi.
var _turning_s := 0.0
## Quanto si muove il mare: 0 finché dura il duello.
var _sea := 1.0
## Ha vinto lei: da quanto, INF se no, e chi se ne sta andando → da dove.
var _parting_s := INF
var _leaving: Array[EnemyView] = []
var _left_from: Dictionary[EnemyView, Vector2] = {}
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
var _points := false
## Vero con Passi nel fango.
var _is_muddy := false
## Chi è appena morto e si sta spegnendo.
var _dying: Array[EnemyView] = []
## Chi la corda sta tirando via nel buio. Il nemico c'è ancora, ma torna da un'altra parte con una vista nuova.
var _pulled: Array[EnemyView] = []
## Chi guarda dal buio a partita persa, vedi add_eyes().
var _watching: Array[EnemyView] = []
## Il Pescatore: chi è agganciato → da quanto, in secondi, e dov'è; chi ha la rete addosso → da quanto e per quanto si
## vede; chi è legato dalla cima → da quanto.
var _hooked: Dictionary[int, float] = {}
var _hooked_at: Dictionary[int, Vector2] = {}
## La Sfuggita: da quanto l'amo l'ha presa, in secondi veri, INF se era già presa. E dov'era la sua bocca.
var _line_s := INF
var _line_at := Vector2.ZERO
var _netted: Dictionary[int, Vector2] = {}
var _moored: Dictionary[int, float] = {}
## Chi ha ricevuto un colpo che il ritmo ha taciuto → {source, power, angle, explodes}: da chi, &"" se da
## un'esplosione, quanto era forte lo sguardo, dove puntava il raggio e se morendo è esploso. Si vede con il
## prossimo attacco, o da solo.
var _withheld: Dictionary[EnemyView, Dictionary] = {}
## Quanto passa tra due attacchi a ×2, e quanto manca a mostrare da soli i colpi taciuti.
var _attack_wait_s := 0.0
var _alone_left := 0.0
## Da 1, faro appena colpito, a 0.
var _shake := 0.0
## Quanto trema il faro perché il Relitto affonda: qui non l'ha colpito nessuno, e non lampeggia.
var _tremor := 0.0
## In quanti secondi di gioco è in piedi chi si rialza.
var _rise_s: float = Db.boss(Veil.SINGER).canta.si_alza_s
## Il Relitto che si vede, anche mentre affonda o muore; quanto si intravede al buio e quanto resta della sua ombra, da 0 a 1.
var _hull: EnemyView
var _hull_seen := 0.0
var _shade_power := 0.0
## Dove sta aggrappato ogni Calafato, e fin quando lo si è guardato.
var _places: Dictionary[int, int] = {}
var _clung_t := 0.0
var _ship_at := Vector2.ZERO
## Il velo della Nenia: c'è finché c'è lei, e mentre si stende.
var _veil: VeilView
## Il velo di grigio sul campo mentre la Nenia canta: c'è solo allora, perché legge lo schermo.
var _grey: ColorRect
var _greyed := 0.0
var _song := SongWaves.new()
## Quanti si sono già alzati dall'ultimo canto.
var _fanned := 0
var _time := 0.0
## Il tempo delle creature, che mentre la Nenia canta non passa.
var _life := 0.0
## Il mare e la nebbia hanno un tempo loro: con meno lampi va più piano, e cambiando l'impostazione non salta.
var _weather_time := 0.0
## Dove starebbe ogni vista in anteprima se il campo fosse alto abbastanza.
var _preview_at: Dictionary[EnemyView, Vector2] = {}
## Quali viste in anteprima sono accese, anche se stanno ancora sfumando.
var _lit: Array[bool] = []
## Quanto manca al prossimo cambio, acceso o spento, di ogni vista in anteprima.
var _blink_left := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()

## Come si vedono le creature quando combatte il Cieco.
@onready var _echo: EchoWave = $Echo
@onready var _front: Node2D = $EchoFront
@onready var fog: ColorRect = $Fog
@onready var tower: Sprite2D = $Tower
@onready var upgrades: TowerUpgrades = $Upgrades
@onready var effects: Effects = $Effects
@onready var _enemies: Node2D = $Enemies
@onready var _fog_material: ShaderMaterial = fog.material
## Tutti quelli che dipendono dalla luce del faro.
@onready var _lit_materials: Array[ShaderMaterial] = [
	_fog_material, EnemyView.BODY_MATERIAL, EnemyView.SHIP_MATERIAL, EnemyView.CREW_MATERIAL, EnemyView.HANDS_MATERIAL,
	NemesisView.MATERIAL, upgrades.salt.material,
]


func _ready() -> void:
	_lit_materials.append_array(_echo.materials())
	_front.draw.connect(func() -> void: _echo.draw_front(_front))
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
	_show_hull()
	_show_lamp(Lamp.AMBER)
	set_light(Db.rules().luce.modi.larga.raggio_m)
	_smoke = LampSmoke.new()
	_smoke.position = tower.position
	_smoke.z_index = tower.z_index
	add_child(_smoke)
	set_notify_transform(true)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_node_ready():
		_layout()


## Collega un combattimento e toglie l'anteprima. Poi va chiamato sync() a ogni fotogramma.
## Un duello che comincia dal silenzio lascia finire di morire chi è appena morto; ripreso a metà si vede subito com'è.
func bind(c: Combat) -> void:
	var duel := c as Duel
	_clear(duel != null and not duel.is_open())
	_combat = c
	_duel = duel
	# Con lei ci sono figure grandi: chi sta più in basso passa davanti.
	_enemies.y_sort_enabled = Veil.SINGER in c.state.boss_order
	_swaps = FalseEyes.swaps(c.state)
	_is_silent = duel != null and not duel.is_open()
	if duel != null and duel.is_open():
		_sea = 0.0
	_is_poured = c.is_artifact_on(&"ampolla")
	_pour_s = INF
	_shown_m = c.light
	_lit_m = c.light if not c.is_lamp_out() else c.state.light
	_dark_m = 0.0
	if _dark != float(c.is_lamp_out()):
		_dark = float(c.is_lamp_out())
		_show_dark()
	_hands_on = Abilities.is_passive_on(c.state, &"becchino")
	_marks_on = Abilities.is_passive_on(c.state, &"veggente")
	_points = Abilities.is_passive_on(c.state, &"cieco")
	_is_muddy = c.state.synergy_on(&"passi_nel_fango")
	var active := c.state.active()
	var home: Array[StringName] = []
	# Le prove dell'arena possono fare a meno degli eroi.
	if active != &"":
		home = Abilities.home_bands(c.state, active)
	set_bands(c.light, home)
	# Ripreso a metà, il colore è già quello giusto.
	_set_lamp_now()
	_turn_echo(active == &"cieco" and duel == null)


## Mostra gli occhi del primo gruppo: `p` viene da RoundGen.preview(). Le paia sono sempre quattro,
## perché il numero vero non si deve capire. I boss si vedono tutti, ognuno dal suo lato. Con un dizionario vuoto non si vede nulla.
## `low`: sotto c'è anche la scelta tra due ondate, e gli occhi stanno più vicini.
func show_preview(p: Dictionary, low := false) -> void:
	_clear()
	_is_low = low
	_combat = null
	_duel = null
	if p.is_empty():
		return
	# Le sue figure pesano: si caricano adesso, mentre si sceglie, e quando se n'è andata si lasciano.
	if Veil.SINGER in p.bosses:
		WaxView.ask()
	else:
		WaxView.drop_sheets()
	# Stessa anteprima, stesso ritmo.
	_rng.seed = hash(p)
	var places := LOW_PREVIEW_PLACES if low else PREVIEW_PLACES
	for i in places.size():
		_add_preview(p.kinds[i % p.kinds.size()], p.side, places[i])
	for i in p.bosses.size():
		_add_preview(p.bosses[i], p.boss_sides[i],
				LOW_PREVIEW_BOSS_PLACE if low else PREVIEW_SHIP_PLACE if p.bosses[i] == Wreck.SHIP else PREVIEW_BOSS_PLACE)
	_keep_preview_inside()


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
		for shader_material: ShaderMaterial in [EnemyView.BODY_MATERIAL, EnemyView.HANDS_MATERIAL, NemesisView.MATERIAL] + _echo.materials():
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
	var idle_beams: Array[float] = []
	var is_sewn := false
	# Chi è appena entrato nella luce: il primo colpo del Cieco è di Voci lontane.
	var arrived: Array[int] = []
	# Ciò che si può mostrare in questo fotogramma: tutto, se il gioco non corre.
	var shown := {}
	# Con meno lampi no: i segni si accenderebbero in metà tempo, più bruschi.
	effects.haste = 1.0 if gentle else pace.haste()
	for event in events:
		var view: EnemyView = views.get(event.uid)
		match event.type:
			&"enter" when view != null:
				# Anche se muore prima del prossimo sync(): alla luce si vede chi è.
				view.reveal()
				if _combat.state.synergy_on(&"voci_lontane"):
					arrived.append(event.uid)
			&"hit" when view != null:
				if not exploding.is_empty():
					# Si vede con l'attacco che ha provocato l'esplosione: nello stesso istante, senza un lampo in più.
					if _is_shown(&"attack", Pace.attack_gap_s(_combat), shown):
						view.hit()
					elif view not in _withheld:
						_withheld[view] = {source = &""}
					continue
				# La rete di chi aiuta, o Voci lontane: non è un attacco, e non ne prende il posto.
				var is_voice: bool = event.source == &"cieco" and event.uid in arrived
				if is_voice or event.source in [&"pescatore", &"cieco"] and _combat.state.active() != event.source:
					if _is_shown(&"net", Pace.CROWD_GAP_S, shown):
						view.hit()
						if is_voice:
							effects.add(&"voices", view.middle())
					arrived.erase(event.uid)
					continue
				if event.source == &"guardiano":
					pierced.append(view)
				if event.source == &"cieco":
					_echo.knock(pace.speed)
				if not _is_shown(&"attack", Pace.attack_gap_s(_combat), shown):
					_withheld[view] = {source = event.source, power = _focus_power(event.source)}
					continue
				_withheld.erase(view)
				view.hit()
				_show_attack(event.source, view.middle(), _focus_power(event.source))
			&"explosion":
				exploding.append(event.uid)
				if view in _withheld:
					_withheld[view].explodes = true
				elif view != null and _is_shown(&"explosion", Pace.CROWD_GAP_S, shown):
					effects.add(&"burst", view.position)
			&"die":
				exploding.erase(event.uid)
				if view is NemesisView:
					(view as NemesisView).leave(_last_pose(view.kind, true))
			&"tower_hit" when view != null and _is_shown(&"tower", Pace.CROWD_GAP_S, shown):
				_shake = 1.0
				var far: bool = view.kind != Wreck.SHIP and view.position.length() > 2.0 * Db.rules().nemici.contatto_m * PX_PER_M \
						and not (view is NemesisView and (view as NemesisView).is_striking())
				effects.add(&"splinter" if far else &"impact", view.front())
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
			&"beam_idle" when _is_shown(&"attack", Pace.attack_gap_s(_combat), shown):
				idle_beams.append(event.angle)
			&"dive" when view != null:
				_pull_away(event.uid)
			&"sink" when view != null:
				# Svanisce dov'era. Al largo lo mostra un disegno nuovo, con gli oblò ancora spenti.
				views.erase(event.uid)
				view.hold(0.0)
				_dying.append(view)
				_tremor = 1.0
			&"veiled" when view != null and _veil != null:
				_veil.receive(event.place, view.position)
			&"raised" when _veil != null:
				_fanned = 0
				_veil.empty()
			&"farewell":
				_say_farewell(event.uids)
			&"blow" when view != null:
				effects.add(&"gust", view.position)
			&"breath_broken" when view != null:
				effects.add(&"gasp", view.position + BREATH_AT)
			&"divide" when view != null:
				_part_ways(view, [event.uid, event.other])
			&"right_moment" when view != null and _is_shown(&"moment", Pace.CROWD_GAP_S, shown):
				effects.add(&"moment", view.middle())
			&"scatter" when view != null:
				effects.add(&"refused", view.position)
			&"line_taken":
				_line_s = 0.0
			&"hook" when _has_view(event.uid):
				view = views[event.uid]
				if event.caught and _is_shown(&"startle", Pace.CROWD_GAP_S, shown):
					view.startle()
				_hooked[event.uid] = 0.0
				_hooked_at[event.uid] = view.position
			&"fished" when _has_view(event.uid):
				view = views[event.uid]
				# Un boss si vede sempre: pesa, e il faro trema.
				if view.kind in Db.ids(&"boss") or _is_shown(&"startle", Pace.CROWD_GAP_S, shown):
					view.startle()
				if view.kind in Db.ids(&"boss"):
					_tremor = 1.0
				_hooked[event.uid] = 0.0
				_hooked_at[event.uid] = view.position
			&"landed" when _has_view(event.uid) and views[event.uid].kind in Db.ids(&"boss"):
				_tremor = 1.0
			&"net" when _has_view(event.uid) and _is_shown(&"net_falls", Pace.CROWD_GAP_S, shown):
				# A tempo vero: a ×4 una rete che dura quanto il gioco la tiene sarebbe solo un lampo.
				_netted[event.uid] = Vector2(0.0, maxf(NET_LEAST_S, event.duration_s / pace.speed))
			&"line" when _has_view(event.uid):
				_moored[event.uid] = 0.0
			&"fossa_empty":
				# Dal pulsante non ha un punto: si apre davanti al faro.
				var at: Vector2 = event.at * PX_PER_M if event.at != Vector2.ZERO else EMPTY_PIT_AT
				effects.add(&"clods", Effects.inside(at, Effects.CLODS_BOX, _lit_px()))
			&"spawn" when event.enemy.kind == Duel.PIECE:
				_gesture(&"perde", (_duel as Scucito).eyes)
			&"sewn":
				is_sewn = true
			&"eyes" when is_sewn:
				_gesture(&"ricuce", event.eyes + 2)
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
				if _is_beam_held():
					beams[angle] = maxf(beams.get(angle, 0.0), _combat.light * PX_PER_M)
	if not idle_beams.is_empty():
		effects.beam_half_px = Abilities.beam_half_width_m(_combat.state) * PX_PER_M
		for angle in idle_beams:
			beams[angle] = _combat.light * PX_PER_M
	if shown.get(&"attack", false):
		_attack_wait_s = Pace.attack_wait_s(_combat)
		_show_withheld(beams, shown)


## Allinea nemici e luce al combattimento. `alpha` va da 0 (passo precedente) a 1 (passo attuale).
func sync(alpha: float) -> void:
	_turn_lamp()
	if _duel != null and _duel.finished:
		_end_duel()
		return
	var is_opening := _is_silent and _duel.is_open()
	if is_opening:
		_is_silent = false
		_lamp_s = 0.0
	elif _is_silent:
		_lamp_from_m = _combat.light
	if _is_poured != _combat.is_artifact_on(&"ampolla"):
		_is_poured = not _is_poured
		_pour_from_m = _shown_m
		_pour_s = 0.0
	if _combat.is_lamp_out():
		_dark_m = _lamp_m()
	else:
		_lit_m = _lamp_m()
	_shown_m = lerpf(_dark_m, _lit_m, _wide_left())
	set_light(_shown_m)
	effects.lasting = _combat.state.artifact if _combat.artifact_ticks > 0 else &""
	effects.patching = _combat.patching
	# Con Occhio nel buio da solo il raggio resta disegnato alla luce, come sempre.
	effects.beyond_px = _combat.attacks.beyond_light_m() * PX_PER_M if _combat.is_artifact_on(&"razzo") else 0.0
	var gone := views.duplicate()
	effects.pits.clear()
	effects.muds.clear()
	effects.breaths.clear()
	effects.lines.clear()
	effects.wakes.clear()
	effects.nets.clear()
	effects.moorings.clear()
	var lit_px := _lit_px()
	var held: Array[int] = []
	var caulkers: Array[Enemy] = []
	for e in _combat.enemies:
		gone.erase(e.uid)
		if e.uid not in views:
			views[e.uid] = _add_enemy(e)
		var view := views[e.uid]
		if e.entered:
			view.reveal()
		if e.kind == Veil.SINGER and _combat.veil != null:
			view.song_share = _combat.veil.song_share()
		if e.is_boss:
			view.follow(e)
		if _combat.wreck != null:
			view.beat_s = _combat.t
		if view is NemesisView:
			view.marked = e.marked and _marks_on
			(view as NemesisView).show_duel(_duel, e, alpha)
			if e == _duel.main:
				_show_line(view as NemesisView)
			if is_opening:
				(view as NemesisView).begin()
			continue
		var r := lerpf(e.prev_r, e.r, alpha)
		var away := view.shown_distance(r) * PX_PER_M
		if e.kind == Wreck.SHIP:
			away += EnemyView.SHIP_OUT_PX
			if e.act > 0:
				# Sugli schermi bassi il largo sarebbe sotto la barra in alto: aspetta lì, e da lì torna.
				away = minf(away, room_px - SUNK_EDGE_PX)
		view.position = Vector2.from_angle(lerp_angle(e.prev_angle, e.angle, alpha) + view.swing + view.fanned(r)) * away
		if e.kind == Wreck.CAULKER:
			caulkers.append(e)
		if e.is_inhaling:
			effects.breaths.append(view.position + BREATH_AT)
		# Chi è bloccato non si gira: resta voltato com'era.
		# La Nenia canta rivolta al faro.
		view.turn_away(_combat.attacks.is_lamp_off() and not e.is_singing and (view.is_turned_away() if _is_stopped(e) else _walks_back(e)), e.uid)
		view.face_tower()
		# Nell'ombra del Relitto si vedono solo gli occhi, anche dove la luce arriva. Di lui, al largo, solo gli oblò.
		view.body.visible = not _combat.is_shaded(e) and not e.is_sunk and not _echo.is_on
		# I passi seguono la strada fatta: chi è fermo non cammina sul posto, e chi è trascinato nemmeno.
		if e.haul_t <= Combat.EPSILON:
			view.walk(e.uid - floori(r * STEPS_PER_M))
		if e.kind == Veil.SINGER:
			view.move_wax(e, _combat.t, r, _combat.veil.is_hushed())
		if e.has_risen:
			view.wear_veil()
			view.rise(1.0 - clampf(e.rise_t / _rise_s, 0.0, 1.0))
			view.move_veiled(-r * PX_PER_M)
		# Come Combat.is_marked(), ma la passiva è già controllata in bind(): rifarlo qui, per ognuno e a ogni
		# fotogramma, costa. A luce spenta il segno resta, anche se non conta più.
		view.marked = e.marked and _marks_on
		if e.hook_t > Combat.EPSILON or e.haul_t > Combat.EPSILON:
			held.append(e.uid)
		# Chi è tenuto solo dal Pescatore mostra lenza, rete o cima: lì sotto non c'è nessuna fossa.
		var is_caught := _show_catch(e, view)
		var stuck := e.stun_t > Combat.EPSILON and not is_caught
		if stuck and _is_muddy and e.r > _combat.light and not view.is_grabbed():
			effects.muds.append(view.position + view.feet())
			stuck = false
		# Le mani si vedono finché tengono, anche se intanto la luce si è accorciata: si deve capire perché è
		# fermo. La fossa invece al buio non c'è.
		if _hands_on:
			view.hold(e.stun_t + (1.0 - alpha) * Combat.TICK if stuck else 0.0, lit_px)
		elif stuck and e.r <= _combat.light:
			effects.pits.append(_ground(view, Effects.PIT_BOX))
		view.hide_body(_echo.is_on)
	_echo.reach_px = Abilities.hearing_m(_combat.state, _combat.light) * PX_PER_M if _echo.is_on else 0.0
	_show_caulkers(caulkers)
	_show_veil()
	_loosen_lines(held)
	show_orders()
	for uid: int in gone:
		var view := views[uid]
		_moored.erase(uid)
		views.erase(uid)
		_dying.append(view)
		view.hold(0.0)
		if view not in _withheld:
			_raise_dust(view)
	# Chi è appena morto adesso è tra chi muore: la sua sagoma resta.
	_show_shade(alpha)


## I Calafati non scendono a terra: escono dal ponte e stanno aggrappati allo scafo, ognuno al posto suo. Arrivati alla prua
## picchiano.
func _show_caulkers(caulkers: Array[Enemy]) -> void:
	var passed := maxf(0.0, _combat.t - _clung_t)
	_clung_t = _combat.t
	var ship: Enemy = null if _combat.wreck == null else _combat.wreck.ship
	var is_here := ship != null and not ship.is_sunk and ship.uid in views
	if is_here:
		_ship_at = views[ship.uid].position
	for uid: int in _places.keys():
		if uid not in views:
			_places.erase(uid)
	for e in caulkers:
		var view := views[e.uid]
		var is_aboard := is_here and e.r <= ship.r + ABOARD_M
		if is_aboard and e.uid not in _places:
			_places[e.uid] = range(_places.size() + 1).filter(func(i: int) -> bool: return i not in _places.values())[0]
		if e.uid in _places:
			# Quando affonda vanno giù con lui: restano dov'erano.
			view.cling(is_aboard or ship != null and ship.is_sunk, _ship_at, _places[e.uid], passed)
		if is_aboard:
			view.knock(_combat.t if _combat.wreck.is_at_prow(e) and e.stun_t <= Combat.EPSILON else INF, e.uid)


## Chi sta nel velo della Nenia.
func _show_veil() -> void:
	var veil := _combat.veil
	if veil == null or veil.singer == null or veil.singer.uid not in views:
		return
	if _veil == null:
		_veil = VeilView.new()
		_veil.gentle = gentle
		add_child(_veil)
		# Dopo la nebbia e le creature: gli occhi stanno sopra di lei.
		move_child(_veil, _enemies.get_index() + 1)
	_veil.follow(veil, views[veil.singer.uid])


## È caduta: il velo si stende, e chi aveva rialzato si ricorica, uno dopo l'altro.
func _say_farewell(uids: Array[int]) -> void:
	if _veil != null:
		_veil.part()
	for i in uids.size():
		if uids[i] in views:
			views[uids[i]].lie_down(VeilView.LAST_LIES_AT * VeilView.PART_S * i / uids.size())


## Mentre canta tutto il resto del campo perde colore. Intanto il campo intero scende di qualche piano: lei e il grigio stanno
## sopra le altre creature, ma sempre sotto l'interfaccia.
func _turn_grey(is_on: bool, delta: float) -> void:
	_greyed = move_toward(_greyed, float(is_on), delta / GENTLE_GREY_S if gentle else 1.0)
	if _greyed == 0.0:
		if _grey != null:
			_grey.queue_free()
			_grey = null
			_raise_singer(0)
			z_index = 0
		return
	if _grey == null:
		_grey = ColorRect.new()
		_grey.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grey.material = ShaderMaterial.new()
		(_grey.material as ShaderMaterial).shader = preload("res://view/hush.gdshader")
		_grey.z_index = ABOVE_GREY_Z - 2
		_grey.size = get_viewport_rect().size * 2.0
		_grey.position = -_grey.size / 2.0
		add_child(_grey)
		_raise_singer(ABOVE_GREY_Z)
		z_index = -ABOVE_GREY_Z - 1
	(_grey.material as ShaderMaterial).set_shader_parameter("amount", smoothstep(0.0, 1.0, _greyed))


## Le onde della sua voce, sopra il grigio e dietro di lei. Dal buio non dicono da dove partono.
func _sing(is_heard: bool, delta: float) -> void:
	_song.gentle = gentle
	_song.advance(delta, _combat.veil.song_share() if _combat != null and _combat.veil != null else 0.0, is_heard, pace.speed)
	if _grey == null:
		_song.rings.clear()
		return
	var drawn: ShaderMaterial = _grey.material
	drawn.set_shader_parameter("waves", _song.shown())
	if not is_heard:
		return
	var feet := views[_combat.veil.singer.uid].position
	var light_px: float = EnemyView.BODY_MATERIAL.get_shader_parameter("light_px")
	drawn.set_shader_parameter("mouth_px", global_position + feet + SongWaves.MOUTH)
	drawn.set_shader_parameter("tower_px", global_position)
	drawn.set_shader_parameter("light_px", light_px)
	drawn.set_shader_parameter("is_hidden", feet.length() > light_px)
	drawn.set_shader_parameter("bend_px", 0.0 if gentle else SongWaves.BEND_PX)
	drawn.set_shader_parameter("canvas_px", get_viewport_rect().size)


func _raise_singer(z: int) -> void:
	_echo.z_index = z if z > 0 else -1
	if _veil != null:
		_veil.z_index = z
	for uid in views:
		if views[uid].kind == Veil.SINGER:
			views[uid].z_index = z


func _drop_veil() -> void:
	if _veil != null:
		_veil.queue_free()
		_veil = null


## Il Relitto: l'ombra che si tira dietro, e quanto si intravede oltre la luce. Comincia quando la prua entra nella luce.
func _show_shade(alpha: float) -> void:
	var ship: Enemy = null if _combat.wreck == null else _combat.wreck.ship
	if ship == null or ship.is_sunk or ship.uid not in views:
		if _hull not in _dying:
			_hull = null
		return
	_hull = views[ship.uid]
	_shade_power = 1.0
	var r := lerpf(ship.prev_r, ship.r, alpha)
	_hull_seen = clampf((_shown_m - r) / HULL_SEEN_M, 0.0, 1.0)
	var way := Vector2.from_angle(ship.angle)
	_fog_material.set_shader_parameter("shade",
			Vector4(way.x, way.y, (r + ship.data.ombra_da_m) * PX_PER_M, ship.data.ombra_mezza_m * PX_PER_M))


## La sagoma segue il disegno anche mentre va giù; l'ombra intanto svanisce.
func _show_hull() -> void:
	if _hull == null:
		_hull_seen = 0.0
		_shade_power = 0.0
	else:
		var shape := _hull.silhouette()
		var part: Rect2 = shape[1]
		_fog_material.set_shader_parameter("hull", shape[0])
		_fog_material.set_shader_parameter("hull_part", Vector4(part.position.x, part.position.y, part.size.x, part.size.y))
		_fog_material.set_shader_parameter("hull_px", shape[2])
		_fog_material.set_shader_parameter("hull_turned", shape[3])
	_fog_material.set_shader_parameter("shade_power", _shade_power * smoothstep(0.0, SHADE_IN, _hull_seen))
	_fog_material.set_shader_parameter("faint", HULL_IN_DARK * _hull_seen if not _echo.is_on else 0.0)


## Vero se dietro il Relitto adesso c'è la sua ombra.
func has_shade() -> bool:
	return _hull != null and _hull not in _dying and _hull_seen > 0.0


## Mostra ciò con cui il Pescatore tiene un nemico. Vero se a fermarlo non c'è altro.
func _show_catch(e: Enemy, view: EnemyView) -> bool:
	var half := Vector2(view.body.get_rect().size) / 2.0
	var is_lit := e.r <= _combat.light
	if e.hook_t > Combat.EPSILON or e.haul_t > Combat.EPSILON:
		if e.uid not in _hooked:
			# Un combattimento ripreso: la lenza è già tesa.
			_hooked[e.uid] = INF
		_hooked_at[e.uid] = view.position
		var is_heavy := e.is_boss and e.haul_t > Combat.EPSILON
		effects.lines.append([view.position, _hooked[e.uid], _time if is_heavy else -1.0])
		if e.haul_t > Combat.EPSILON:
			effects.wakes.append([view.position, half.x if is_heavy else 6.0])
			return true
	if e.uid in _netted and is_lit:
		effects.nets.append([view.position, half, _netted[e.uid].x / _netted[e.uid].y])
	if e.uid in _moored:
		if e.stun_t <= Combat.EPSILON:
			_moored.erase(e.uid)
		else:
			effects.moorings.append([view.position, half, minf(1.0, _moored[e.uid] / MOOR_S)])
			return true
	var held_s := maxf(e.hook_t, e.net_t)
	return held_s > Combat.EPSILON and e.stun_t <= held_s + Combat.TICK


## Chi non è più tra gli agganciati `held`, perché libero o morto: la lenza si allenta. Chi trattiene il fiato non si ferma
## mai: la lenza arriva e sfuma.
func _loosen_lines(held: Array[int]) -> void:
	for uid: int in _hooked.keys():
		if uid not in held:
			effects.add(&"slack" if _hooked[uid] > 0.0 else &"cast", _hooked_at[uid])
			_hooked.erase(uid)
			_hooked_at.erase(uid)


## Per quanto ancora si guarda morire un boss, in secondi: 0 se nessuno.
func deaths_left_s() -> float:
	var result := maxf(0.0, RELIT_S - _parting_s)
	for view in _dying:
		# Se il colpo ancora non si è visto, comincia a morire solo dopo.
		var waits := maxf(0.0, _alone_left) if view in _withheld and view.death_left_s() > 0.0 else 0.0
		result = maxf(result, waits + view.death_left_s())
	return result


## Segna sul campo gli ordini in corso: chi è fissato e dove resta puntato il raggio.
func show_orders() -> void:
	effects.hide_orders()
	# Nel silenzio l'ordine di prima c'è ancora, ma non vale più.
	if _is_silent:
		return
	var target := _combat.attacks.ordered_target()
	if target != null and target.uid in views:
		effects.target_at = views[target.uid].position
		effects.target_half = NemesisView.TARGET_HALF.get(target.kind, Vector2.ONE * Effects.TARGET_HALF_PX)
	var standing := _combat.state.standing_order
	if standing.get("kind") == &"direction":
		effects.direction = standing.angle


## Fa scorrere nebbia, mare, occhi e lampeggi. Lo chiama _process(): qui il tempo si può anche dare a mano.
func advance(delta: float) -> void:
	_time += delta
	pace.advance(delta)
	_dim(delta)
	_alone_left -= delta
	if _alone_left <= 0.0 and not _withheld.is_empty():
		# Un'attesa intera prima del prossimo: così nemmeno questo lampo è più fitto che a ×2.
		pace.allows(&"attack", _attack_wait_s)
		_show_withheld({}, {})
	_lamp_s += delta
	_pour_s += delta
	if _lamp != _lamp_to:
		var left := maxf(0.0, _turning_s - delta)
		_show_lamp(_lamp_to.lerp(_lamp, left / _turning_s) if left > 0.0 else _lamp_to)
		_turning_s = left
	var is_song := _combat != null and _combat.veil != null
	var is_hushed := _duel != null and not _duel.finished or is_song and _combat.veil.is_hushed()
	_sea = move_toward(_sea, 0.0 if is_hushed else 1.0, delta / ((SONG_HUSH_S if is_hushed else SONG_BACK_S) if is_song
			else HUSH_S if is_hushed else SEA_BACK_S))
	var is_still := is_hushed and _duel == null
	_turn_grey(is_still, delta)
	_sing(is_still, delta)
	if not is_still:
		_life += delta
	if _parting_s < RELIT_S:
		_part(delta)
	_line_s += delta
	for uid in _hooked:
		_hooked[uid] += delta
	for uid: int in _netted.keys():
		_netted[uid].x += delta
		if _netted[uid].x >= _netted[uid].y:
			_netted.erase(uid)
	for uid in _moored:
		_moored[uid] += delta
	_weather_time += delta * calm * _sea / (Sea.GENTLE_SLOWDOWN if gentle else 1.0)
	_fog_material.set_shader_parameter("time_s", _weather_time)
	_fog_material.set_shader_parameter("sea_drift", Sea.drift(_weather_time))
	for uid in views:
		views[uid].recover(delta)
		# A ×4 i pezzi si separano più in fretta: intanto camminano.
		views[uid].settle(delta * pace.haste())
		views[uid].animate(_life + uid * PHASE_S)
		if not is_still or uid == _combat.veil.singer.uid:
			views[uid].turn(delta * pace.haste())
	for i in _watching.size():
		_watching[i].animate(_time + i * PHASE_S)
	for view in _dying:
		# Chi è morto di un colpo che ancora non si è visto aspetta.
		if view in _withheld:
			view.recover(delta)
		elif view.fade(delta):
			view.queue_free()
	for view in _pulled:
		if view.pull(delta * pace.speed):
			_withheld.erase(view)
			view.queue_free()
	_pulled = _pulled.filter(func(view: EnemyView) -> bool: return not view.is_queued_for_deletion())
	effects.ropes.clear()
	for view in _pulled:
		effects.ropes.append([view.position + ROPE_AT, view.position.normalized(), view.rope_tension(), view.modulate.a])
	_dying = _dying.filter(func(view: EnemyView) -> bool: return not view.is_queued_for_deletion())
	if _veil != null and _veil.advance(delta, pace.haste()):
		_drop_veil()
	if _hull in _dying:
		_shade_power = maxf(0.0, _shade_power - delta / SHADE_OUT_S)
	elif _hull != null and _hull.is_queued_for_deletion():
		_hull = null
	_show_hull()
	_hear(delta, is_still)
	effects.advance(delta)
	_shake = maxf(0.0, _shake - delta / SHAKE_S)
	_tremor = maxf(0.0, _tremor - delta / TREMOR_S)
	tower.position.x = SHAKE_PX * maxf(_shake, _tremor) * cos(_time * TAU * SHAKES_PER_S)
	tower.modulate = Color.WHITE if gentle else Color.WHITE.lerp(TOWER_HIT_COLOR, _shake)
	upgrades.follow()
	for i in preview_views.size():
		preview_views[i].animate(_time + i * PHASE_S, true)
		_blink_left[i] -= delta
		if _blink_left[i] <= 0.0:
			_lit[i] = not _lit[i]
			_blink_left[i] += _blink_duration(_lit[i])
		_show_blink(i, delta)


## Accende o spegne il campo come lo sente il Cieco: dell'onda di prima non resta niente.
func _turn_echo(is_on: bool) -> void:
	_echo.is_on = is_on
	_front.visible = is_on
	_front.queue_redraw()


## Le sagome come stanno adesso. Chi canta, e un boss che crolla, si sentono di continuo.
func _hear(delta: float, is_still: bool) -> void:
	if not _echo.is_on:
		return
	var shapes: Array[Array] = []
	for view in _dying:
		if not view.is_lying():
			shapes.append(view.outline(float(view.is_dying_loudly() or view.kind == Veil.SINGER)))
	for view in _pulled:
		shapes.append(view.outline(1.0))
	var is_near := false
	if _combat != null:
		for e in _combat.enemies:
			is_near = is_near or e.r * PX_PER_M <= _echo.reach_px and not e.is_sunk
			if e.uid in views and not e.is_sunk and not _combat.is_shaded(e):
				shapes.append(views[e.uid].outline(_greyed if e.kind == Veil.SINGER else 0.0))
	shapes.sort_custom(func(a: Array, b: Array) -> bool: return a[2].origin.y < b[2].origin.y)
	_echo.advance(delta, pace.speed, is_near and ending == null and not is_still, shapes)
	_front.queue_redraw()


func _layout() -> void:
	var area := get_viewport_rect()
	fog.size = area.size
	fog.global_position = area.position
	for shader_material: ShaderMaterial in _lit_materials:
		shader_material.set_shader_parameter("center_px", global_position)


## Con `keep_dying` chi sta morendo e i segni brevi restano fino in fondo.
func _clear(keep_dying := false) -> void:
	for view in views.values() + preview_views + _watching + _leaving:
		view.queue_free()
	views.clear()
	_turn_echo(false)
	_watching.clear()
	_leaving.clear()
	_left_from.clear()
	_parting_s = INF
	_lamp_s = INF
	_hull = null
	_show_hull()
	_drop_veil()
	_places.clear()
	_clung_t = 0.0
	if not keep_dying:
		for view in _dying + _pulled:
			view.queue_free()
		_dying.clear()
		_pulled.clear()
		_withheld.clear()
		_hooked.clear()
		_hooked_at.clear()
		_line_s = INF
		_netted.clear()
		_moored.clear()
		effects.clear()
	preview_views.clear()
	_preview_at.clear()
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
			views[uid] = _add_enemy(e)
			views[uid].position = Vector2.from_angle(e.angle) * e.r * PX_PER_M
			return true
	return false


## La corda tira via il Palombaro: la sua vista resta qui finché è sparita, e quando torna ne ha un'altra.
func _pull_away(uid: int) -> void:
	var view := views[uid]
	views.erase(uid)
	view.start_pull((_combat.light + PULL_BEYOND_M) * PX_PER_M)
	_pulled.append(view)


## I pezzi di un boss che si è appena diviso partono da dove stava lui.
func _part_ways(from: EnemyView, uids: Array[int]) -> void:
	var angle := from.position.angle()
	for e in _combat.enemies:
		if e.uid in uids and _has_view(e.uid):
			views[e.uid].swing_from(angle_difference(e.angle, angle))


## Dove punta il raggio che ha colpito per primo chi sta in `first`: la direzione ordinata, se lo prende, o
## lui. Senza nessuno in quella direzione l'eroe ignora l'ordine, vedi Attacks.targets().
func _beam_angle(first: Vector2) -> float:
	var order := _combat.state.standing_order
	if _is_beam_held():
		return order.angle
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
	elif source == &"cieco":
		effects.add(&"echo", at)
	elif source == &"pescatore":
		effects.add(&"harpoon", at)
	if source != &"":
		_point_at(at)


## Dito nel buio: la punta su chi è stato colpito oltre la luce.
func _point_at(at: Vector2) -> void:
	if _points and at.length() > _combat.light * PX_PER_M:
		effects.add(&"finger", at)


## Mostra i colpi taciuti, ognuno dove il nemico si trova adesso, insieme ai raggi di questo attacco: `beams`,
## direzione → fin dove. Un raggio taciuto tiene la sua direzione, e se è la stessa ne basta uno.
func _show_withheld(beams: Dictionary[float, float], shown: Dictionary) -> void:
	_alone_left = Pace.ALONE_SHARE * _attack_wait_s
	for view in _withheld:
		var hit := _withheld[view]
		view.hit()
		if hit.source == &"guardiano":
			_lengthen(beams, hit.angle, view)
			_point_at(view.middle())
		else:
			_show_attack(hit.source, view.middle(), hit.get("power", 1.0))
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
	if not view.is_lying() and view.kind != Veil.SINGER and not BossDeath.has(view.look) and not NemesisView.has(view.kind) and view.position.length() <= _combat.light * PX_PER_M:
		effects.add(&"dust", _ground(view, Effects.CLODS_BOX))


## Dove disegnare a terra, ai piedi di qualcuno, ciò che occupa `box`: sul bordo della luce si sposta verso
## il faro, perché al buio non si vede nulla.
func _ground(view: EnemyView, box: Rect2) -> Vector2:
	return Effects.inside(view.position + view.feet(), box, _lit_px())


## Fin dove la luce del combattimento è piena, in pixel: più in là sfuma.
func _lit_px() -> float:
	return _combat.light * PX_PER_M - _edge_px


## Quanto era larga la luce prima che la lampada si spegnesse, in metri; se è accesa, quanto è larga.
func lamp_m() -> float:
	return _lit_m


func is_lamp_out() -> bool:
	return _dark > 0.0


func _is_stopped(e: Enemy) -> bool:
	return e.stun_t > Combat.EPSILON or e.push_left_m > 0.0


## Chi a lampada spenta dal Cieco torna sui suoi passi: il Relitto e chi gli sta dietro si fermano e basta.
func _walks_back(e: Enemy) -> bool:
	return not e.is_hiding and e.kind != Wreck.SHIP


## La lampada si spegne e si riaccende, chiunque sia stato. A partita finita, o finito il round, torna da sola.
func _dim(delta: float) -> void:
	var is_out := _combat != null and ending == null and _combat.is_lamp_out()
	_smoke.gentle = gentle
	_smoke.advance(delta, is_out and _dark > 0.5, pace.haste())
	if _dark == float(is_out) and not _smoke.is_on():
		return
	_is_dimming = is_out
	_dark = move_toward(_dark, float(is_out), delta * pace.haste() / (GENTLE_DARK_FADE_S if gentle else DARK_FADE_S))
	_show_dark()


## Quanta luce resta, da 0 a 1. Spegnendosi all'inizio cala piano: si fa in tempo a vedere chi si volta.
func _light_left() -> float:
	return 1.0 - (_dark * _dark if _is_dimming and not gentle else smoothstep(0.0, 1.0, _dark))


## Quanto è ancora larga.
func _wide_left() -> float:
	return lerpf(GENTLE_DARK_WIDE, 1.0, _light_left()) if gentle and _dark < 1.0 and _dark_m == 0.0 else _light_left()


## Il faro mentre si spegne: il chiarore, e il vetro della lanterna.
func _show_dark() -> void:
	# La fine persa si spegne per conto suo.
	if ending != null and ending.kind == Ending.Kind.FALL:
		return
	var left := _light_left()
	# Vinta al buio il campo torna largo subito: a riaccendersi piano è il chiarore.
	var burning := left if gentle or ending != null else smoothstep(0.0, 0.25, left)
	# Con l'Ampolla attorno al faro c'è ancora luce, e non è la sua.
	show_look("burning", 1.0 if _dark_m > 0.0 else burning)
	upgrades.lamp = burning
	# Da quando la scena comincia, il vetro e la porta sono suoi.
	if ending != null and ending.has_begun():
		return
	if _dark == 0.0:
		upgrades.show_lit()
	elif left > 0.45:
		upgrades.show_tower(&"fioco")
	elif left > 0.0 or _smoke.is_ember():
		upgrades.show_tower(&"brace")
	else:
		upgrades.show_tower(&"spento" if _dark_m > 0.0 else &"buio")


## Un nemico del combattimento. Se non è ancora arrivato alla luce porta gli occhi che gli toccano.
func _add_enemy(e: Enemy) -> EnemyView:
	var view := _add_view(e.kind)
	if not e.entered and e.kind in _swaps:
		view.disguise(_swaps[e.kind])
	if e.has_risen:
		# Una volta da una parte e una dall'altra: in mezzo c'è lei, e lo coprirebbe.
		@warning_ignore("integer_division")
		view.fan_px = FAN_PX * (_fanned / 2 + 1) * (1 if _fanned % 2 == 0 else -1)
		_fanned += 1
	return view


func _add_view(kind: StringName) -> EnemyView:
	var view: EnemyView = (NEMESIS_SCENE if NemesisView.has(kind) else ENEMY_SCENE).instantiate()
	_enemies.add_child(view)
	view.setup(kind)
	view.gentle = gentle
	return view


# --- Il duello con una Nemesi ---

## La luce che si vede: nel duello, quando si aprono gli occhi, si allarga da sola.
func _lamp_m() -> float:
	if _pour_s < POUR_S:
		return lerpf(_pour_from_m, _combat.light, smoothstep(0.0, POUR_S, _pour_s))
	var done := clampf((_lamp_s - WIDEN_AFTER_S) / WIDEN_S, 0.0, 1.0)
	return lerpf(_lamp_from_m, _combat.light, smoothstep(0.0, 1.0, done)) if _duel != null and _lamp_s < INF and done < 1.0 \
			else _combat.light


## Vero se il raggio resta dov'è puntato, anche se lì non c'è nessuno.
func _is_beam_held() -> bool:
	return _duel != null and _combat.state.standing_order.get("kind") == &"direction"


## Il gesto dello Scucito, che ha tanti occhi aperti, quando perde o ricuce un pezzo.
func _gesture(row: StringName, count: int) -> void:
	if _duel.main.uid in views:
		(views[_duel.main.uid] as NemesisView).gesture(row, count, _duel.t)


## La lenza con cui il Pescatore tiene la Sfuggita. Quando non la tiene più, spezzata o in secca, ricade.
func _show_line(view: NemesisView) -> void:
	var line := _duel.line()
	if line != &"":
		_line_at = view.mouth()
		effects.fish_line = [_line_at, &"trema" if line == Sfuggita.TAUT and view.pose.pose == &"trema" else line, _line_s, _time]
	elif not effects.fish_line.is_empty():
		effects.fish_line = []
		effects.add(&"slack", _line_at)


## Con quale posa se ne va chi muore, o chi sparisce perché è morta quella vera.
func _last_pose(kind: StringName, is_main: bool) -> StringName:
	if kind == Duel.PIECE:
		return &"si_disfa"
	return &"muore" if is_main else &"svanisce"


## Il duello è finito, e non chiama più sync(): da qui fa tutto advance(). Battuta, muore a modo suo e il resto con lei.
## Se ha vinto lei, vedi _part(). Chiamarla ancora non fa niente.
## Il primo boss arrivato tra quelli in campo decide il colore. Morto l'ultimo, torna l'ambra. In un duello si aspetta
## che si aprano gli occhi: nel silenzio non si deve capire chi arriva.
func _turn_lamp() -> void:
	var boss := &""
	if follows_bosses and _duel != null:
		boss = _duel.state.duel if _duel.is_open() and not _duel.finished else &""
	elif follows_bosses and _combat != null:
		for e in _combat.enemies:
			if e.is_boss:
				boss = e.kind
				break
	if boss == _lamp_for:
		return
	_lamp_for = boss
	_lamp_to = Lamp.against(boss) if boss != &"" else Lamp.AMBER
	_turning_s = Lamp.GENTLE_TURN_S if gentle else Lamp.TURN_S


## Se un boss è già in campo la luce è subito la sua: il passaggio si vede solo quando arriva.
func _set_lamp_now() -> void:
	_turn_lamp()
	if _lamp_for != &"":
		_show_lamp(_lamp_to)


func _show_lamp(color: Color) -> void:
	_lamp = color
	var value := Vector3(color.r, color.g, color.b)
	_fog_material.set_shader_parameter("lamp_colour", value)
	(tower.material as ShaderMaterial).set_shader_parameter("lamp_colour", value)
	for shader_material: ShaderMaterial in [NemesisView.MATERIAL, EnemyView.CREW_MATERIAL]:
		shader_material.set_shader_parameter("warm", Lamp.on_body(color))


func _end_duel() -> void:
	effects.hide_orders()
	effects.fish_line = []
	effects.lasting = &""
	effects.patching = false
	if _duel.lost and not views.is_empty():
		_parting_s = 0.0
	for uid: int in views:
		var view := views[uid] as NemesisView
		if _duel.lost and view.kind != Duel.PIECE:
			view.stare()
			_leaving.append(view)
			_left_from[view] = view.position
		else:
			view.leave(_last_pose(view.kind, uid == _duel.main.uid))
			_dying.append(view)
	views.clear()


## Ha vinto lei: la luce si abbassa quasi del tutto, lei guarda e torna in mare, camminando all'indietro. Poi la luce si
## riaccende da sola: il faro è ancora in piedi.
func _part(delta: float) -> void:
	_parting_s += delta
	var low := smoothstep(0.0, DIM_S, _parting_s) - smoothstep(LEAVE_S, RELIT_S, _parting_s)
	set_light(lerpf(_combat.light, minf(DIM_M, _combat.light), low))
	var gone := clampf((_parting_s - LOOK_S) / (LEAVE_S - LOOK_S), 0.0, 1.0)
	for view in _leaving:
		var from := _left_from[view]
		view.position = from.lerp(from.normalized() * SEA_M * PX_PER_M, gone * gone)
		view.modulate.a = 1.0 - smoothstep(0.6, 1.0, gone)
		view.recover(delta)
		if gone == 1.0:
			view.queue_free()
	if gone == 1.0:
		_leaving.clear()
		_left_from.clear()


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
	_preview_at[view] = view.position
	view.face_tower()
	view.body.visible = false
	# Metà comincia da spenta, e ogni durata è estratta a parte: non vanno mai insieme.
	_lit.append(preview_views.size() % 2 == 0)
	_blink_left.append(_blink_duration(_lit[-1]))
	preview_views.append(view)
	_show_blink(preview_views.size() - 1, INF)


## Con il campo basso nessun paio di occhi finisce sotto i comandi: chi arriva da sopra o da sotto si avvicina un poco.
func _keep_preview_inside() -> void:
	if not _is_low:
		return
	for view in preview_views:
		var at := _preview_at[view]
		var half := EnemyView.eyes_texture(view.kind).region.size.y / 2.0 + PREVIEW_EDGE_PX
		var off := EnemyView.eyes_texture(view.kind).region.get_center().y - view.eyes.get_rect().size.y / 2.0
		view.position = Vector2(at.x, clampf(at.y, minf(0.0, half - off - room_px), maxf(0.0, room_px - half - off)))


## Dove si vedono gli occhi di show_preview(), nella tela.
func preview_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for view in preview_views:
		var drawn := EnemyView.eyes_texture(view.kind).region
		result.append(Rect2(view.global_position + drawn.position - view.eyes.get_rect().size / 2.0, drawn.size))
	return result


## Accende o spegne gli occhi di una vista in anteprima: di colpo, o piano se servono meno lampi.
func _show_blink(i: int, delta: float) -> void:
	var eyes := preview_views[i].eyes
	var target := float(_lit[i])
	eyes.modulate.a = move_toward(eyes.modulate.a, target, delta / GENTLE_FADE_S) if gentle else target
	eyes.visible = gentle or _lit[i]


func _blink_duration(lit: bool) -> float:
	var limits := PREVIEW_ON_S if lit else PREVIEW_OFF_S
	return _rng.randf_range(limits.x, limits.y) * (GENTLE_SLOWDOWN if gentle else 1.0)
