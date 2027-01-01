class_name BellCrab
extends Control
## Il Granchio campanaro nella sua scheda: chi lo tocca lo suona. Con pochi colpi propone un ritmo, e a chi lo finisce suona
## un motivetto; con troppi si offende e se ne va. Sta sopra la figura alla luce. Chi lo usa imposta `picture`.

signal sounded(id: StringName)
## La scheda si è chiusa a metà motivetto.
signal hushed

enum State { IDLE, KNOCKING, LISTENING, TUNE, LEAVING }

const KIND := &"granchio"
const CHIME := &"uovo_rintocco"
const TUNE := &"uovo_motivetto"
## Dopo così pochi tocchi, e così tanto silenzio, comincia lui.
const FEW := 3
const QUIET_S := 1.5
## Quando batte: tan, ta-ta, tan, tan. Ne mancano due.
const KNOCKS: Array[float] = [0.0, 0.4, 0.6, 0.8, 1.2]
## Quanto aspetta la risposta, e quanto possono stare lontani i due colpi.
const ANSWER_S := 3.0
const LEAST_GAP_S := 0.2
const MOST_GAP_S := 0.9
## Tanti tocchi in così poco: si offende.
const TOO_MANY := 12
const TOO_MANY_S := 6.0
## Dalla risposta all'inizio del motivetto.
const BREATH_S := 0.6
## Una battuta del motivetto, che è un valzer: dondola una volta per battuta.
const BEAT_S := 0.9
## Dall'ultimo rintocco in poi c'è solo la coda: smette di dondolare.
const SWAY_S := 5.8
## Quanto sobbalza e quanto dondola, in quadretti del disegno, e per quanto.
const HOP := 2
const SWAY := 1
const HOP_S := 0.12
## In quanto esce, e ogni quanto muove le zampe.
const LEAVE_S := 1.6
const STEP_S := 0.12

var picture: CreaturePicture

var _state := State.IDLE
## Da quanto dura lo stato di adesso.
var _t := 0.0
var _taps := 0
var _since_tap := INF
var _hop_left := 0.0
## Gli ultimi tocchi, da quanti secondi.
var _recent: Array[float] = []
var _tune_s := 0.0


func _ready() -> void:
	_tune_s = (load("res://audio/%s.wav" % TUNE) as AudioStream).get_length()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap()


func _process(delta: float) -> void:
	advance(delta)


## Aperta una scheda: con `on` è la sua. Torna al suo posto anche se si era offeso.
func start(on: bool) -> void:
	stop()
	visible = on


## Chiusa la scheda si ferma tutto.
func stop() -> void:
	if _state == State.TUNE:
		hushed.emit()
	visible = false
	_enter(State.IDLE)
	_taps = 0
	_since_tap = INF
	_hop_left = 0.0
	_recent.clear()
	_show()


func state() -> State:
	return _state


func tap() -> void:
	if _state in [State.TUNE, State.LEAVING]:
		return
	_recent.append(0.0)
	_chime()
	if _recent.size() >= TOO_MANY:
		_enter(State.LEAVING)
	elif _state == State.LISTENING:
		if _since_tap >= LEAST_GAP_S and _since_tap <= minf(MOST_GAP_S, _t):
			_enter(State.TUNE)
			_t = -BREATH_S
	else:
		_enter(State.IDLE)
		_taps += 1
	_since_tap = 0.0
	_show()


func advance(delta: float) -> void:
	if not visible:
		return
	var before := _t
	_t += delta
	_since_tap += delta
	_hop_left = maxf(0.0, _hop_left - delta)
	for i in _recent.size():
		_recent[i] += delta
	_recent = _recent.filter(func(age: float) -> bool: return age < TOO_MANY_S)
	match _state:
		State.IDLE when _taps > 0 and _since_tap >= QUIET_S:
			if _taps <= FEW:
				_enter(State.KNOCKING)
				_chime()
			_taps = 0
		State.KNOCKING:
			for at in KNOCKS:
				if at > before and at <= _t:
					_chime()
			if _t >= KNOCKS[-1]:
				_enter(State.LISTENING)
		State.LISTENING when _t >= ANSWER_S:
			_enter(State.IDLE)
		State.TUNE:
			if before < 0.0 and _t >= 0.0:
				sounded.emit(TUNE)
			if _t >= _tune_s:
				_enter(State.IDLE)
	_show()


func _enter(next: State) -> void:
	_state = next
	_t = 0.0


func _chime() -> void:
	_hop_left = HOP_S
	sounded.emit(CHIME)


func _show() -> void:
	if picture == null:
		return
	var at := Vector2i(0, -HOP if _hop_left > 0.0 else 0)
	var step := 0
	if _state == State.TUNE and _t >= 0.0 and _t < SWAY_S:
		at.x = SWAY if int(_t / BEAT_S) % 2 == 0 else -SWAY
	elif _state == State.LEAVING:
		at.x = roundi(picture.squares_to_leave() * minf(1.0, _t / LEAVE_S))
		step = int(_t / STEP_S) % EnemyView.BODY_FRAMES if _t < LEAVE_S else 0
	picture.shift = at
	picture.body_frame = step
