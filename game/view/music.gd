class_name Music
extends Node
## La musica della partita. Fuori dalla partita si sente il mare, dentro la musica prende il suo posto: chi cambia
## schermata chiama follow(), il resto viene da sé. In pausa si abbassa, con l'app in secondo piano tace.
## Il volume scelto dal giocatore sta su un bus suo, sotto quello generale e accanto a quello dei suoni.

enum Mode { SEA, MUSIC, SILENCE }

const DIR := "res://audio/musica/"
## I brani, cioè i nomi dei file in DIR senza estensione. Ognuno ricomincia da capo senza stacco: nell'import `loop`
## dev'essere acceso.
const TRACKS: Array[StringName] = [&"lampada", &"nebbia", &"turno", &"fondale", &"isola"]
## Chi ha un brano suo: quando è il suo turno si sente sempre quello, e agli altri non capita mai.
const OWN: Dictionary[StringName, StringName] = {&"pescatore": &"lenza", &"cieco": &"bastone"}
## Brano in più tracce → i file, lunghi uguali: suonano insieme, e ognuna ha il suo volume, vedi set_guest().
const PARTS: Dictionary[StringName, Array] = {
	&"giostra": [&"nenia/calma", &"nenia/piena"],
	&"coro": [&"coro/ultimo", &"coro/seconda", &"coro/bassi", &"coro/coro", &"coro/passi"],
}
const BUS := &"Musica"
## I temi dei duelli: il numero, da 1 a Nemeses.THEMES, e di chi è lo strumento che si sente. Cominciano con un'apertura,
## che nel giro dopo non torna: `loop_offset` nell'import.
const THEME_PATH := DIR + "nemesi/tema_%d_%s.ogg"
## Quanto ci mette un tema a sfumare quando il duello finisce.
const THEME_FADE_S := 1.2
## Quanto ci mette la musica a lasciare il posto al brano di un boss che balla, e poi a riprenderselo.
const GUEST_FADE_S := 0.8
## Quanto ci mette una traccia a tacere o a entrare: una voce che si strozza.
const PART_FADE_S := 0.14
## Come il limite dei suoni: insieme non superano il massimo, nemmeno mentre due brani si incrociano.
const LIMIT_DB := -6.0
## Quanto ci mettono mare e musica, o due brani, a darsi il cambio.
const FADE_S := 3.0
## Quanto resta della musica in pausa, e in quanto tempo ci arriva.
const PAUSED_LEVEL := 0.35
const PAUSED_FADE_S := 0.4
## In quanto tace mentre la Nenia canta.
const HUSH_FADE_S := 0.12
## Se un fotogramma si blocca, la dissolvenza lo aspetta invece di saltare.
const MAX_DELTA_S := 0.1


class Track extends RefCounted:
	var player := AudioStreamPlayer.new()
	## Da 0 a 1, a tempo costante. Il volume vero lo dà _loudness().
	var level := 0.0


## Il mare a cui dà il cambio. Quando i suoni sono fermi per la pausa, la musica si abbassa.
var sfx: Sfx
## Vero mentre la Nenia canta: si sente solo lei.
var hushed := false
## Dal silenzio torna svelta come se n'era andata.
var _was_hushed := false
## I brani da usare: vuoto vuol dire TRACKS. Si imposta prima di aggiungere il nodo.
var tracks: Array[StringName] = []
## Il volume scelto dal giocatore, da 0 a 1.
var volume := 1.0:
	set(value):
		volume = value
		_apply_volume()

var mode := Mode.SEA
## Il brano della partita, un posto in `tracks`, e dopo quelli in OWN: -1 finché non se n'è scelto uno.
var current := -1
var sea_level := 1.0
## Quante volte un brano è partito dall'inizio.
var starts := 0

var _voices: Array[Track] = []
## I brani non ancora usciti in questo giro.
var _left: Array[int] = []
## Un caso tutto suo: quello di Godot decide il seme delle partite.
var _rng := RandomNumberGenerator.new()
## La partita e l'eroe per cui si è scelto il brano.
var _key := []
var _fade_s := FADE_S
var _pause_level := 1.0
var _in_background := false
## Il tema del duello: c'è da quando comincia. Suona solo nel silenzio, cioè dopo stop().
var _theme: Track
var _theme_on := false
## Il brano di un boss che balla, e quale: finché c'è, quello della partita aspetta.
var _guest: Track
var _guest_id := &""
## Quanto il suono arriva dopo. Chiederlo costa: si fa una volta per brano.
var _guest_late_s := 0.0
## Se il brano è in più tracce: quanto si sente ognuna, e quanto si deve sentire.
var _parts: Array[float] = []
var _wanted_parts: Array[float] = []


## Il file di un tema.
static func theme_path(number: int, nemesis: StringName) -> String:
	return THEME_PATH % [number, nemesis]


## Il file di un brano.
static func path_of(id: StringName) -> String:
	return DIR + id + ".ogg"


func _ready() -> void:
	_rng.randomize()
	if tracks.is_empty():
		tracks = TRACKS
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = LIMIT_DB
	Sfx.bus_effect(BUS, AudioServer.get_bus_name(0), limiter)
	_apply_volume()
	for id: StringName in tracks + OWN.values():
		var track := Track.new()
		track.player.stream = load(path_of(id))
		track.player.bus = BUS
		add_child(track.player)
		_voices.append(track)


func _process(delta: float) -> void:
	advance(minf(delta, MAX_DELTA_S))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_in_background = true
			_apply()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_in_background = false
			_apply()


## Dice in quale partita siamo, null se fuori: menu, ordine e risultati. Un altro eroe o un'altra partita vogliono un
## altro brano, chi ne ha uno suo quello; altrimenti quello che c'è continua. Dello stato legge solo di chi è il turno.
func follow(state: RunState) -> void:
	if state == null or state.phase in [&"won", &"lost"]:
		if mode != Mode.SEA:
			mode = Mode.SEA
			_fade_s = FADE_S
		return
	var key := [state.seed, state.night, floori((state.round - 1.0) / Db.rules().partita.round_per_blocco)]
	if key == _key and mode != Mode.SEA:
		return
	if key != _key:
		_key = key
		if state.active() in OWN:
			_play_track(tracks.size() + OWN.keys().find(state.active()))
		else:
			_change_track()
	mode = Mode.MUSIC
	_fade_s = FADE_S


## Un brano fuori dalla partita, per i titoli di coda: dura finché non si chiama follow().
func play_out() -> void:
	_key = []
	_change_track()
	mode = Mode.MUSIC
	_fade_s = FADE_S


## Silenzio totale, senza mare: resta finché non si chiama start(), non cambia eroe o non si lascia la partita.
func stop(fade_s := FADE_S) -> void:
	if mode == Mode.MUSIC:
		_switch(Mode.SILENCE, fade_s)


## Dopo stop(), riprende il brano da dov'era.
func start(fade_s := FADE_S) -> void:
	if mode == Mode.SILENCE:
		_switch(Mode.MUSIC, fade_s)


## Nel silenzio di stop() fa partire il tema di un duello, dall'inizio e subito a piena forza.
func start_theme(number: int, nemesis: StringName) -> void:
	if mode != Mode.SILENCE:
		return
	if _theme == null:
		_theme = Track.new()
		_theme.player.bus = BUS
		add_child(_theme.player)
	_theme.player.stream = load(theme_path(number, nemesis))
	_theme.level = 1.0
	_theme_on = true
	_theme.player.play()
	_apply()


## Il duello è finito: il tema sfuma, e resta il silenzio.
func end_theme() -> void:
	_theme_on = false
	_fade_s = THEME_FADE_S


func is_theme_on() -> bool:
	return _theme_on and mode == Mode.SILENCE


func theme_player() -> AudioStreamPlayer:
	return _theme.player if _theme != null else null


## Il brano di un boss che balla, dall'inizio e subito a piena forza; con &"" torna quello di prima. Si può ripetere a ogni
## fotogramma. Vale solo mentre si sente la musica della partita. `parts`, da 0 a 1, è quanto si sente ogni traccia di chi è
## in PARTS: cambia anche mentre suona.
func set_guest(id: StringName, parts: Array[float] = []) -> void:
	if mode != Mode.MUSIC:
		return
	if id != &"":
		_wanted_parts = parts
	if id == _guest_id:
		return
	_guest_id = id
	_fade_s = GUEST_FADE_S
	if id != &"":
		if _guest == null:
			_guest = Track.new()
			_guest.player.bus = BUS
			add_child(_guest.player)
		_guest.player.stream = _together(PARTS[id]) if id in PARTS else load(path_of(id))
		_parts = parts.duplicate()
		_apply_parts()
		_guest.level = 1.0
		_guest.player.pitch_scale = 1.0
		_guest_late_s = AudioServer.get_output_latency()
		_guest.player.play()
	_apply()


## A che punto è il brano di chi balla, in secondi, per come si sente: dal telefono il suono esce un po' dopo.
func guest_s() -> float:
	if _guest == null or not _guest.player.playing:
		return 0.0
	var at := _guest.player.get_playback_position() + AudioServer.get_time_since_last_mix() - _guest_late_s
	return fposmod(at, _guest.player.stream.get_length())


## Dove è arrivato davvero il file, senza il ritardo con cui si sente: i suoni del gioco escono con lo stesso ritardo.
func guest_file_s() -> float:
	return _guest.player.get_playback_position() + AudioServer.get_time_since_last_mix() \
			if _guest != null and _guest.player.playing else 0.0


## Quanto più su suona, e quindi più svelto.
func pitch_guest(pitch: float) -> void:
	_guest.player.pitch_scale = pitch


func seek_guest(to_s: float) -> void:
	_guest.player.seek(fposmod(to_s, _guest.player.stream.get_length()))


func guest_player() -> AudioStreamPlayer:
	return _guest.player if _guest != null else null


## Fa scorrere le dissolvenze, a tempo vero: la velocità della partita non c'entra. Lo chiama _process().
func advance(delta: float) -> void:
	_move(delta / _fade_s if _fade_s > 0.0 else 1.0)
	# Chi lascia la partita dalla pausa non deve sentire la musica risalire prima di sfumare.
	if mode == Mode.MUSIC or is_theme_on():
		var paused := sfx != null and sfx.paused
		_was_hushed = hushed or _was_hushed and _pause_level < 1.0
		_pause_level = move_toward(_pause_level, 0.0 if hushed else PAUSED_LEVEL if paused else 1.0,
				delta / (HUSH_FADE_S if _was_hushed and not paused else PAUSED_FADE_S))
	if _parts != _wanted_parts:
		for i in _parts.size():
			_parts[i] = move_toward(_parts[i], _wanted_parts[i], delta / PART_FADE_S)
		_apply_parts()
	_apply()


## Quanto si sente adesso ogni traccia del brano, se ne ha più d'una.
func guest_parts() -> Array[float]:
	return _parts


func track_level(index: int) -> float:
	return _voices[index].level


func player_of(index: int) -> AudioStreamPlayer:
	return _voices[index].player


func _switch(new_mode: Mode, fade_s: float) -> void:
	mode = new_mode
	_fade_s = fade_s
	if fade_s <= 0.0:
		_move(1.0)
	_apply()


## Avvicina ogni livello al suo posto, di `step` al massimo.
func _move(step: float) -> void:
	sea_level = move_toward(sea_level, 1.0 if mode == Mode.SEA else 0.0, step)
	for i in _voices.size():
		_voices[i].level = move_toward(_voices[i].level, 1.0 if _is_wanted(i) else 0.0, step)
	if _theme != null:
		_theme.level = move_toward(_theme.level, 1.0 if is_theme_on() else 0.0, step)
	if mode != Mode.MUSIC:
		_guest_id = &""
	if _guest != null:
		_guest.level = move_toward(_guest.level, 0.0 if _guest_id == &"" else 1.0, step)


func _is_wanted(index: int) -> bool:
	return mode == Mode.MUSIC and index == current and _guest_id == &""


func _apply() -> void:
	if sfx != null:
		sfx.ambience_level = _loudness(sea_level)
	for i in _voices.size():
		var track := _voices[i]
		track.player.volume_linear = _loudness(track.level) * _pause_level
		var is_silent := track.level == 0.0 and not _is_wanted(i)
		# Il brano della partita aspetta dov'è arrivato, gli altri hanno finito.
		if is_silent and i != current:
			track.player.stop()
		track.player.stream_paused = _in_background or is_silent
	if _theme != null:
		_theme.player.volume_linear = _loudness(_theme.level) * _pause_level
		if _theme.level == 0.0:
			_theme_on = false
			_theme.player.stop()
		_theme.player.stream_paused = _in_background
	if _guest != null:
		_guest.player.volume_linear = _loudness(_guest.level) * _pause_level
		if _guest.level == 0.0:
			_guest.player.stop()
		_guest.player.stream_paused = _in_background


## Le tracce di un brano come un suono solo: non possono andare fuori tempo tra loro.
static func _together(ids: Array) -> AudioStreamSynchronized:
	var result := AudioStreamSynchronized.new()
	result.stream_count = ids.size()
	for i in ids.size():
		result.set_sync_stream(i, load(path_of(ids[i])))
	return result


func _apply_parts() -> void:
	for i in _parts.size():
		(_guest.player.stream as AudioStreamSynchronized).set_sync_stream_volume(i, maxf(-80.0, linear_to_db(_parts[i])))


## A metà strada chi esce e chi entra valgono ognuno il 71%: insieme hanno sempre la stessa forza.
static func _loudness(level: float) -> float:
	return sin(level * PI / 2.0) if level < 1.0 else 1.0


func _apply_volume() -> void:
	var bus := AudioServer.get_bus_index(BUS)
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(volume))
		AudioServer.set_bus_mute(bus, volume == 0.0)


## Il prossimo brano a caso: tutti prima di ripeterne uno, e mai lo stesso due volte di fila.
func _change_track() -> void:
	if _left.is_empty():
		_left.assign(range(tracks.size()))
	var choices := _left.filter(func(index: int) -> bool: return index != current)
	if choices.is_empty():
		choices = _left
	var next: int = choices[_rng.randi_range(0, choices.size() - 1)]
	_left.erase(next)
	_play_track(next)


func _play_track(index: int) -> void:
	current = index
	var track := _voices[current]
	# Se sta ancora sfumando, torna su da dov'è.
	if track.level == 0.0:
		track.player.play()
		starts += 1
	_apply()
