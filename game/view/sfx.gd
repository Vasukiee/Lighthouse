class_name Sfx
extends Node
## Suona ciò che succede e fa vibrare il telefono. Legge gli eventi e non decide nulla.
## Il volume generale non è cosa sua: tutto esce dal bus 0, che regola Main.

const VOICES := 12
const SAME_MAX := 3
## I versi arrivano a frotte: due copie al massimo, e la seconda più piano.
const SAME_CRY_MAX := 2
const CRY_COPY_DB := -4.0
const AMBIENCE: Array[StringName] = [&"mare", &"vento"]
const EFFECTS: Array[StringName] = [
	&"campana", &"faro_colpito", &"fossa", &"amo", &"carta", &"acquisto", &"vittoria", &"sconfitta",
	&"morte", &"esplosione", &"marea", &"tuffo", &"fiato", &"fiato_spezzato", &"soffio", &"divisione",
	&"affonda", &"riemerge", &"oblo", &"canto_1", &"canto_2", &"canto_3", &"uovo_rintocco", &"uovo_motivetto", &"uovo_fusa", &"uovo_sonagli", &"nave_bottino",
	&"nave_agguato", &"lampada_spenta", &"lampada_accesa",
]
## Gli artefatti si sentono con i suoni che ci sono già.
const ARTIFACTS: Dictionary[StringName, StringName] = {
	&"campana": &"campana", &"razzo": &"esplosione", &"cassa_di_sale": &"fossa",
	&"lanterna_rossa": &"carta", &"catrame": &"acquisto", &"conchiglia": &"carta",
	&"ampolla": &"carta",
}
## I suoni delle Nemesi stanno a parte: verso_ID quando si aprono gli occhi, momento_ID quando riesce il momento
## giusto, morte_ID. Si leggono solo quando comincia un duello.
const NEMESIS := "nemesi/%s_%s"
## La lenza della Sfuggita: quando comincia a tremare, quando si molla e quando si spezza.
const LINE: Dictionary[StringName, StringName] = {&"line_shakes": &"nemesi/lenza_trema", &"line_runs": &"nemesi/lenza_corre",
		&"line_breaks": &"nemesi/lenza_spezzata"}
## Chi colpisce con il suono di un altro.
const SAME_HIT: Dictionary[StringName, StringName] = {&"cerusico": &"veggente"}
## Senza voci libere, questi e i versi dei boss prendono il posto di un suono qualunque.
const IMPORTANT: Array[StringName] = [
	&"campana", &"faro_colpito", &"carta", &"acquisto", &"vittoria", &"sconfitta", &"marea",
	&"tuffo", &"fiato", &"fiato_spezzato", &"soffio", &"divisione",
	&"affonda", &"riemerge", &"oblo", &"canto_1", &"canto_2", &"canto_3", &"uovo_rintocco", &"uovo_motivetto", &"nave_bottino", &"nave_agguato",
	&"lampada_spenta", &"lampada_accesa",
]
## Il suono del canto dura quanto il suo file, il canto quanto dicono i dati: a ×2 e a ×4 chi era nel velo si rialza prima che il
## suono sia finito. Oltre questa velocità allora si interrompe, fino a questa va fino in fondo: 0 sempre interrotto, 4 mai.
const SONG_WHOLE_UP_TO := 1
## Quante versioni ha il canto: ognuna mezzo tono più su, e con più voci dal velo. Oltre, si alza l'ultima.
const SONGS := 3
## Dove si mescola tutto prima del bus 0: un limitatore evita che tanti suoni insieme distorcano o assordino.
const BUS := &"Suoni"
const LIMIT_DB := -6.0
## Quanto un suono si sposta di lato al massimo: a 1 da una parte non si sentirebbe nulla.
const PAN_MAX := 0.8
## Più vicino di così al faro, in metri, il lato si perde piano.
const PAN_FULL_M := 3.0
## Quanto si abbassa chi è alla distanza di comparsa.
const FAR_DB := -4.0
## I suoni che si ripetono cambiano un po' di altezza ogni volta.
const PORTHOLE_RISE := 0.035
const PITCH_SPREAD := 0.05
const VIBRATION_MS := 40
const VIBRATION_PAUSE_S := 0.5


class Voice extends RefCounted:
	var player := AudioStreamPlayer.new()
	var panner: AudioEffectPanner
	var id := &""
	## Più è basso, più è vecchio il suono.
	var order := 0


## Se il faro colpito fa vibrare il telefono.
var vibration := true
## Ferma tutto dov'è, mare e vento compresi. Finché è ferma, i suoni nuovi si perdono.
var paused := false:
	set(value):
		paused = value
		_apply_freeze()
## Quanto si sentono mare e vento, da 0 a 1. Lo regola la musica, che in partita prende il loro posto.
var ambience_level := 1.0:
	set(value):
		ambience_level = value
		for player in _ambience:
			player.volume_linear = value
## Come si vibra, in millisecondi. Le prove ne mettono uno loro.
var vibrate := func(ms: int) -> void: Input.vibrate_handheld(ms)

## A ×4 dirada i suoni che si ripetono. La velocità gliela dà chi fa scorrere il tempo.
var pace := Pace.new()

var _in_background := false
var _streams: Dictionary[StringName, AudioStream] = {}
var _ambience: Array[AudioStreamPlayer] = []
var _ambience_on := false
var _voices: Array[Voice] = []
var _last_order := 0
var _vibration_left := 0.0
var _combat: Combat
## uid → nemico, anche appena morto: i suoi ultimi eventi si leggono quando Combat l'ha già tolto.
var _known: Dictionary[int, Enemy] = {}
## Creatura → di chi sono gli occhi e il verso con cui arriva, vedi FalseEyes.
var _swaps: Dictionary[StringName, StringName] = {}


func _ready() -> void:
	for id in EFFECTS:
		_load(id)
	for kind: StringName in Db.ids(&"nemici") + Db.ids(&"boss"):
		_load("verso_" + kind)
	for id in Db.ids(&"personaggi"):
		_load(hit_sound(id))
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = LIMIT_DB
	bus_effect(BUS, AudioServer.get_bus_name(0), limiter)
	for id in AMBIENCE:
		_load(id)
		var player := AudioStreamPlayer.new()
		player.stream = _streams[id]
		player.bus = BUS
		add_child(player)
		_ambience.append(player)
	for i in VOICES - AMBIENCE.size():
		var voice := Voice.new()
		var bus := StringName("%s%d" % [BUS, i])
		voice.panner = bus_effect(bus, BUS, AudioEffectPanner.new())
		voice.player.bus = bus
		add_child(voice.player)
		_voices.append(voice)


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_in_background = true
			_apply_freeze()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_in_background = false
			_apply_freeze()


## Il suono del colpo di un eroe: il suo, o quello di un altro se non ne ha uno.
static func hit_sound(id: StringName) -> StringName:
	return StringName("colpo_" + SAME_HIT.get(id, id))


## Fa scorrere il tempo vero, non quello della partita. Lo chiama _process().
func advance(delta: float) -> void:
	_vibration_left = maxf(0.0, _vibration_left - delta)
	pace.advance(delta)


func start_ambience() -> void:
	if _ambience_on:
		return
	_ambience_on = true
	for player in _ambience:
		player.play()
	_apply_freeze()


func stop_ambience() -> void:
	_ambience_on = false
	for player in _ambience:
		player.stop()


## Zittisce tutto tranne mare e vento: serve quando si lascia la partita a metà.
func stop_effects() -> void:
	for voice in _voices:
		voice.player.stop()


## Suona `id`, il nome del file senza estensione. `pan` va da -1, sinistra, a 1; `db` è il volume. `pitch` vale solo per
## un suono importante e per la lenza: gli altri ne hanno già uno a caso.
## Se non c'è posto, o ce ne sono già troppi uguali, il suono si perde.
func play(id: StringName, pan := 0.0, db := 0.0, pitch := 1.0) -> void:
	var is_cry := id.begins_with("verso_")
	var copies := voices_of(id).size()
	if _is_frozen() or copies >= (SAME_CRY_MAX if is_cry else SAME_MAX):
		return
	if is_cry and copies > 0:
		db += CRY_COPY_DB
	var voice := _voice_for(id)
	if voice == null:
		return
	_last_order += 1
	voice.id = id
	voice.order = _last_order
	voice.panner.pan = pan
	# Spostando un suono mono il lato vicino raddoppia: così invece resta com'era e si abbassa l'altro.
	voice.player.volume_db = db - linear_to_db(1.0 + absf(pan))
	voice.player.pitch_scale = pitch if id in IMPORTANT or id in LINE.values() else randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD)
	voice.player.stream = _streams[id]
	voice.player.play()


## Suona e fa vibrare ciò che è successo in `combat`: `events` viene da Combat.events, letto e svuotato
## da chi chiama. Va chiamato a ogni fotogramma, anche senza eventi: così si sa dov'era chi muore.
func react(events: Array[Dictionary], combat: Combat) -> void:
	if combat != _combat:
		_combat = combat
		_known.clear()
		_swaps = FalseEyes.swaps(combat.state)
		if combat is Duel:
			for part: String in ["verso", "momento", "morte"]:
				_load(NEMESIS % [part, combat.nemesis])
			if combat is Sfuggita:
				for id: StringName in LINE.values():
					_load(id)
	for e in combat.enemies:
		_known[e.uid] = e
	# Ogni suono parte una volta sola per chiamata: copie identiche insieme fanno solo più rumore.
	var started := {}
	# Come per la grafica: tra l'esplosione di un nemico e la sua morte i colpi non sono attacchi.
	var exploding: Array[int] = []
	for event in events:
		# Chi è comparso e morto dopo l'ultima chiamata non è più tra i nemici: lo porta l'evento.
		if event.type == &"spawn":
			_known[event.uid] = event.enemy
		var enemy: Enemy = _known.get(event.uid)
		match event.type:
			&"spawn" when combat is Duel:
				# Chi arriva in un duello non si annuncia: il verso è uno solo, all'apertura degli occhi.
				pass
			&"open":
				# Dal centro: il lato direbbe quale figura è quella vera.
				_play_at(NEMESIS % ["verso", combat.nemesis], null, started)
				_vibrate()
			&"right_moment":
				_play_at(NEMESIS % ["momento", combat.nemesis], enemy, started)
			&"fossa_empty":
				_play_at(&"fossa", null, started)
			&"die" when combat is Duel and enemy != null and enemy.kind == combat.nemesis:
				_play_at(NEMESIS % ["morte", combat.nemesis], enemy, started)
				_known.erase(event.uid)
			&"spawn" when enemy.act > 0:
				# È un pezzo di un boss che c'era già: si sente la divisione.
				pass
			&"spawn" when enemy.has_risen:
				# Si era già annunciato: adesso si sente il canto.
				pass
			&"spawn":
				# Dove gli occhi mentono mente anche il verso: se no si saprebbe subito chi arriva.
				_play_at("verso_" + _swaps.get(enemy.kind, enemy.kind), enemy, started, Pace.CROWD_GAP_S)
			&"hit" when exploding.is_empty() and event.source == combat.state.active():
				_play_at(hit_sound(event.source), enemy, started, Pace.attack_gap_s(combat))
			&"explosion":
				exploding.append(event.uid)
				_play_at(&"esplosione", enemy, started, Pace.CROWD_GAP_S)
			&"die":
				if enemy != null and enemy.kind == Wreck.SHIP:
					_play_at(&"affonda", enemy, started)
				elif enemy != null and enemy.kind == Veil.SINGER:
					# Quando cade lei resta il carillon, vedi Carousel.
					_stop_song()
				else:
					_play_at(&"morte", enemy, started, Pace.CROWD_GAP_S)
				exploding.erase(event.uid)
				_known.erase(event.uid)
			&"fossa":
				_play_at(&"fossa", _known.get(event.uids[0]), started)
			&"hook", &"fished":
				_play_at(&"amo", enemy, started, Pace.CROWD_GAP_S)
			&"line_taken":
				_play_at(&"amo", enemy, started)
			&"line_shakes", &"line_runs", &"line_breaks":
				# A ×2 trema per metà del tempo: il suono corre con lei.
				stop(LINE[&"line_shakes"])
				_play_at(LINE[event.type], enemy, started, 0.0, float(pace.speed) if event.type == &"line_shakes" else 1.0)
			&"tower_hit":
				# Il faro è al centro, da qualunque lato arrivi il colpo.
				_play_at(&"faro_colpito", null, started, Pace.CROWD_GAP_S)
				_vibrate()
			&"dive":
				_play_at(&"tuffo", enemy, started)
			&"sink":
				_play_at(&"affonda", enemy, started)
			&"rise":
				_play_at(&"riemerge", enemy, started)
			&"dark":
				# Il mare spegne la lampada in un soffio.
				_play_at(&"soffio", null, started)
			&"porthole":
				# Ogni oblò che si accende è un poco più alto: si sente che sta per tornare.
				_play_at(&"oblo", enemy, started, Pace.PORTHOLE_GAP_S, 1.0 + PORTHOLE_RISE * (event.count - 1))
			&"back":
				# Il suo verso, dal lato da cui sta tornando.
				_play_at("verso_" + enemy.kind, enemy, started)
			&"inhale":
				_play_at(&"fiato", enemy, started)
			&"breath_broken":
				stop(&"fiato")
				_play_at(&"fiato_spezzato", enemy, started)
			&"song":
				var number := enemy.songs + 1
				_play_at("canto_%d" % mini(number, SONGS), null, started, 0.0,
						pow(Carousel.SEMITONE, clampi(number, SONGS, Carousel.HIGHEST) - SONGS))
			&"raised" when pace.speed > SONG_WHOLE_UP_TO:
				_stop_song()
			&"blow":
				stop(&"fiato")
				_play_at(&"soffio", enemy, started)
			&"divide":
				_play_at(&"divisione", enemy, started)
			&"tide":
				_play_at(&"marea", null, started)
			&"lamp_off":
				_play_at(&"lampada_spenta", null, started)
			&"lamp_on":
				_play_at(&"lampada_accesa", null, started)
			&"artifact":
				_play_at(ARTIFACTS[event.id], null, started, Pace.CROWD_GAP_S)


## Le voci che stanno suonando `id`.
func voices_of(id: StringName) -> Array[Voice]:
	return _voices.filter(func(voice: Voice) -> bool: return voice.id == id and voice.player.playing)


func _stop_song() -> void:
	for i in SONGS:
		stop("canto_%d" % (i + 1))


func stop(id: StringName) -> void:
	for voice in voices_of(id):
		voice.player.stop()


## Suona dal punto in cui sta `enemy`, o dal centro se non c'è. A ×4 non si ripete prima di `gap_s`.
func _play_at(id: StringName, enemy: Enemy, started: Dictionary, gap_s := 0.0, pitch := 1.0) -> void:
	if id in started:
		return
	started[id] = true
	if not (_is_important(id) or pace.has_room()) or not pace.allows(id, gap_s):
		return
	pace.count_sound()
	if enemy == null:
		play(id)
		return
	var pan := PAN_MAX * cos(enemy.angle) * minf(1.0, enemy.r / PAN_FULL_M)
	play(id, pan, FAR_DB * minf(1.0, enemy.r / Db.rules().luce.comparsa_m), pitch)


## Una voce libera. Se non ce ne sono, un suono importante prende la più vecchia tra le altre.
func _voice_for(id: StringName) -> Voice:
	var oldest: Voice = null
	for voice in _voices:
		if not voice.player.playing:
			return voice
		if not _is_important(voice.id) and (oldest == null or voice.order < oldest.order):
			oldest = voice
	return oldest if _is_important(id) else null


func _is_important(id: StringName) -> bool:
	return id in IMPORTANT or id.begins_with("nemesi/") or StringName(id.trim_prefix("verso_")) in Db.ids(&"boss")


func _vibrate() -> void:
	if vibration and _vibration_left <= 0.0:
		_vibration_left = VIBRATION_PAUSE_S
		vibrate.call(VIBRATION_MS)


func _is_frozen() -> bool:
	return paused or _in_background


func _apply_freeze() -> void:
	for player in _ambience:
		player.stream_paused = _is_frozen()
	for voice in _voices:
		voice.player.stream_paused = _is_frozen()


func _load(id: StringName) -> void:
	_streams[id] = load("res://audio/%s.wav" % id)


## L'unico effetto del bus con questo nome. Se il bus non c'è lo crea con `effect`; poi resta lì,
## e chi viene dopo lo ritrova.
static func bus_effect(bus: StringName, send: StringName, effect: AudioEffect) -> AudioEffect:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		index = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, send)
		AudioServer.add_bus_effect(index, effect)
	return AudioServer.get_bus_effect(index, 0)
