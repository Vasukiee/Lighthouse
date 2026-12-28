class_name LogoScreen
extends Control
## Il logo di avvio: due occhi nel buio, la luce scopre il teschio, il nome, e tutto si spegne.
## Un tocco o il gesto "indietro" lo saltano. Intanto si carica il gioco.

const MAIN := "res://ui/main.tscn"
const DURATION_S := 3.2
## Mentre il gioco si carica un fotogramma può durare molto: senza limite salterebbe un pezzo.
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

## Cosa succede alla fine. Le prove mettono altro.
var finish := _open_game

var _time := 0.0
var _finished := false


func _ready() -> void:
	ResourceLoader.load_threaded_request(MAIN)
	for part: TextureRect in [%Jaw, %Skull, %Title]:
		part.material.set_shader_parameter(&"center_px", EYES_AT)
		part.material.set_shader_parameter(&"edge_px", EDGE_PX)
	# Il nome non aspetta la luce: compare tutto insieme.
	%Title.material.set_shader_parameter(&"light_px", 2.0 * LIGHT_PX)
	show_at(0.0)


func _process(delta: float) -> void:
	_time += minf(delta, MAX_DELTA_S)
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


## Una volta sola: un tocco può arrivare nello stesso fotogramma della fine.
func _finish() -> void:
	if _finished:
		return
	_finished = true
	set_process(false)
	finish.call()


func _open_game() -> void:
	var main: PackedScene = ResourceLoader.load_threaded_get(MAIN)
	if main == null:
		# Il caricamento in sottofondo è fallito: si riprova nel modo normale.
		get_tree().change_scene_to_file(MAIN)
	else:
		get_tree().change_scene_to_packed(main)
