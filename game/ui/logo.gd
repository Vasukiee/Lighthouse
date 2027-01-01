class_name LogoScreen
extends Control
## Il logo di avvio: due occhi nel buio, la luce scopre il teschio, il nome, e tutto si spegne.
## Un tocco o il gesto "indietro" lo saltano, ma il primo tocco sul teschio gli fa saltare via il cappello. Il gioco si carica prima, a schermo ancora buio.

const MAIN := "res://ui/main.tscn"
const DURATION_S := 3.2
## Il fotogramma dopo il caricamento può durare molto: senza limite salterebbe un pezzo.
const MAX_DELTA_S := 0.05
## Il punto tra gli occhi, da cui si allarga la luce, in pixel del disegno.
const EYES_AT := Vector2(60, 58)
## Quanto deve allargarsi la luce per scoprire tutto il teschio, bordo sfumato compreso.
const LIGHT_PX := 150.0
const EDGE_PX := 34.0
const JAW_PX := 3.0
## Quando la mascella batte: inizio e durata dei due colpi insieme.
const LAUGH_AT_S := 1.85
const LAUGH_S := 0.44
## Lo scherzo: da quando il teschio si vede a quando comincia a spegnersi, e dove si tocca, in pixel del disegno. Intanto il
## logo va avanti, ma non si spegne finché lo scherzo non è finito.
const JOKE_FROM_S := 1.05
const JOKE_TO_S := 2.55
const JOKE_S := 3.4
const TOUCH := Rect2(13, 0, 94, 94)
const HEAD: Texture2D = preload("res://art/logo_calvo.png")
const EYES_UP: Texture2D = preload("res://art/logo_occhi_su.png")
const EYES_AHEAD: Texture2D = preload("res://art/logo_occhi_avanti.png")
const EYES_FLAT: Texture2D = preload("res://art/logo_occhi_fessura.png")
const JINGLE: AudioStream = preload("res://audio/uovo_sonagli.wav")
## Il volo del cappello: quanto dura, quanto va di lato, e la spinta in su e il peso che lo riporta giù.
const FLIGHT_S := 0.85
const FLIGHT_PX := 165.0
const PUSH_PX := 190.0
const WEIGHT_PX := 260.0
## Gli occhi: da quando cercano il cappello, da quando guardano chi ha toccato, e di quanto si spostano nelle orbite.
const SEEK_S := 0.1
const STARE_S := 1.0
## Poi le palpebre scendono, e resta lì così: -_-
const FLAT_S := 1.45
const EYES_PX := 3.0

## Cosa succede alla fine. Le prove mettono altro.
var finish := _open_game
## Il volume scelto. Le prove mettono altro.
var volume := func() -> float: return SettingsScreen.read(SaveStore.new().profile().settings).volume

var _main: PackedScene
var _time := 0.0
var _finished := false
## Da quanto è cominciato lo scherzo, INF se non c'è, e dove si è toccato.
var _joke_s := INF
var _touched := Vector2.ZERO


func _ready() -> void:
	# Non in sottofondo: gli script si citano a vicenda, e a computer occupato quel caricamento può fermarsi per sempre.
	_main = load(MAIN)
	for part: TextureRect in [%Jaw, %Skull, %Title, %Hat]:
		part.material.set_shader_parameter(&"center_px", EYES_AT)
		part.material.set_shader_parameter(&"edge_px", EDGE_PX)
	# Il nome non aspetta la luce: compare tutto insieme.
	%Title.material.set_shader_parameter(&"light_px", 2.0 * LIGHT_PX)
	show_at(0.0)


func _process(delta: float) -> void:
	delta = minf(delta, MAX_DELTA_S)
	_time += delta
	if _joke_s < INF:
		_joke_s += delta
		if _joke_s < JOKE_S:
			_time = minf(_time, JOKE_TO_S)
	show_at(_time)
	if _time >= DURATION_S:
		_finish()


func _input(event: InputEvent) -> void:
	# Conta il dito che si alza: il gesto "indietro" comincia con un tocco, poi annullato, e se il menu
	# si aprisse subito lo prenderebbe per un'uscita. Il mouse simulato dal dito non conta.
	var lifted: bool = event is InputEventScreenTouch and not event.pressed and not event.canceled
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION
	if lifted or clicked:
		get_viewport().set_input_as_handled()
		var at: Vector2 = %Picture.get_global_transform().affine_inverse() * event.position
		if _joke_s == INF and _time >= JOKE_FROM_S and _time < JOKE_TO_S and TOUCH.has_point(at):
			_joke(at)
		else:
			_finish()


func _notification(what: int) -> void:
	# Mentre la notifica gira tra i nodi non se ne possono aggiungere o togliere.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_finish.call_deferred()


## Il logo com'è dopo `time` secondi.
func show_at(time: float) -> void:
	var strength := 1.0 - smoothstep(2.6, 3.0, time)
	var light := smoothstep(0.75, 1.65, time) * LIGHT_PX
	for part: TextureRect in [%Jaw, %Skull]:
		part.material.set_shader_parameter(&"light_px", light)
		part.material.set_shader_parameter(&"strength", strength)
	%Title.material.set_shader_parameter(&"strength", smoothstep(1.35, 1.85, time) * strength)
	%Eyes.modulate.a = smoothstep(0.25, 0.6, time) * (1.0 - smoothstep(2.95, DURATION_S, time))
	var laugh := clampf((time - LAUGH_AT_S) / LAUGH_S, 0.0, 1.0)
	%Jaw.position.y = roundf(JAW_PX * absf(sin(laugh * TAU)))
	if _joke_s < INF:
		_show_joke(light, strength)


func _joke(at: Vector2) -> void:
	_joke_s = 0.0
	_touched = at
	%Skull.texture = HEAD
	%Hat.visible = true
	%Jingle.volume_linear = volume.call()
	%Jingle.stream = JINGLE
	%Jingle.play()


## Il cappello vola via nel buio, gli occhi lo cercano in alto, poi fissano chi è stato. Senza ridere.
func _show_joke(light: float, strength: float) -> void:
	var flight := minf(_joke_s / FLIGHT_S, 1.0)
	# Prima salta, poi se ne va di lato.
	var away := Vector2(FLIGHT_PX * pow(flight, 1.7), WEIGHT_PX * flight * flight - PUSH_PX * flight).round()
	%Hat.position = away
	%Hat.visible = flight < 1.0
	# La luce resta dov'è: il cappello ne esce.
	%Hat.material.set_shader_parameter(&"center_px", EYES_AT - away)
	%Hat.material.set_shader_parameter(&"light_px", light)
	%Hat.material.set_shader_parameter(&"strength", strength)
	if _joke_s >= STARE_S:
		%Jaw.position.y = 0.0
	if _joke_s >= FLAT_S:
		%Eyes.texture = EYES_FLAT
		%Eyes.position = Vector2.ZERO
	elif _joke_s >= STARE_S:
		%Eyes.texture = EYES_AHEAD
		%Eyes.position = (_touched - EYES_AT).limit_length(EYES_PX).round()
	elif _joke_s >= SEEK_S:
		%Eyes.texture = EYES_UP
		%Eyes.position.x = roundf(EYES_PX * flight)


## Una volta sola: un tocco può arrivare nello stesso fotogramma della fine.
func _finish() -> void:
	if _finished:
		return
	_finished = true
	set_process(false)
	finish.call()


func _open_game() -> void:
	get_tree().change_scene_to_packed(_main)
