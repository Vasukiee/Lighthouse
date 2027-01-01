class_name Pace
extends RefCounted
## Dirada suoni e lampi quando il gioco corre: oltre ×2 la stessa cosa non si ripete prima di un certo tempo
## vero, così in cuffia e negli occhi non arriva più fitta che a ×2. Fino a ×2 passa tutto.

const FREE_SPEED := 2
## Per ciò che dipende da quanti nemici ci sono: colpi al faro, morti ed esplosioni.
const CROWD_GAP_S := 0.5
## Le onde della Risacca partono in posti diversi e dicono chi è stato spinto: se ne perdono meno. Quelle di un gruppo
## partono insieme e contano per una.
const WAVE_GAP_S := 0.3
## Gli oblò del Relitto: a ×4 se ne sente uno su due.
const PORTHOLE_GAP_S := 1.2
## Oltre ×2, quanti suoni in tutto possono partire in un secondo vero prima di tacere quelli comuni.
const SOUNDS_PER_S := 10
## Quanta parte dell'attesa tra due attacchi a ×2 si pretende: i fotogrammi non cadono mai precisi.
const ATTACK_SHARE := 0.9
## Un colpo taciuto si vede da solo se il prossimo attacco non è arrivato dopo tante attese di quelle a ×2: un
## po' più di una, perché un attacco puntuale faccia in tempo a portarlo con sé.
const ALONE_SHARE := 1.1

## La velocità del gioco adesso.
var speed := 1

## Cosa → secondi veri prima che si possa ripetere.
var _left: Dictionary[StringName, float] = {}
## Quanto manca, per ogni suono partito nell'ultimo secondo, a non contarlo più.
var _recent: Array[float] = []


## Quanto passa, in tempo vero, tra due attacchi a ×2.
static func attack_wait_s(combat: Combat) -> float:
	# Le prove della grafica possono fare a meno degli eroi.
	if combat.state.active() == &"":
		return 0.0
	return 1.0 / (combat.attacks.attack_rate() * FREE_SPEED)


## Ogni quanto, in tempo vero, si mostra un attacco: a ×4 ne resta uno su due.
static func attack_gap_s(combat: Combat) -> float:
	return ATTACK_SHARE * attack_wait_s(combat)


## Quante volte più in fretta che a ×2 corre il gioco: i segni degli attacchi durano altrettanto di meno, e in
## tempo di gioco mai più che a ×2.
func haste() -> float:
	return maxf(1.0, float(speed) / FREE_SPEED)


## Il tempo vero, non quello della partita.
func advance(delta: float) -> void:
	for id: StringName in _left.keys():
		_left[id] -= delta
		if _left[id] <= 0.0:
			_left.erase(id)
	for i in _recent.size():
		_recent[i] -= delta
	_recent = _recent.filter(func(left: float) -> bool: return left > 0.0)


## Vero se `id` si può mostrare o suonare adesso. Da qui conta `gap_s` prima della prossima volta.
func allows(id: StringName, gap_s: float) -> bool:
	if speed > FREE_SPEED and id in _left:
		return false
	_left[id] = gap_s
	return true


## Vero se tra tanti suoni diversi un altro si può ancora sentire.
func has_room() -> bool:
	return speed <= FREE_SPEED or _recent.size() < SOUNDS_PER_S


## Va detto a ogni suono che parte.
func count_sound() -> void:
	_recent.append(1.0)
