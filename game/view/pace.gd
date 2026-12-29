class_name Pace
extends RefCounted
## Dirada suoni e lampi quando il gioco corre: oltre ×2 la stessa cosa non si ripete prima di un certo tempo
## vero, così in cuffia e negli occhi non arriva più fitta che a ×2. Fino a ×2 passa tutto.

const FREE_SPEED := 2
## Per ciò che dipende da quanti nemici ci sono: colpi al faro, morti ed esplosioni.
const CROWD_GAP_S := 0.5
## Le onde della Risacca partono in posti diversi e dicono chi è stato spinto: se ne perdono meno.
const WAVE_GAP_S := 0.2
## Quanta parte dell'attesa tra due attacchi a ×2 si pretende: i fotogrammi non cadono mai precisi.
const ATTACK_SHARE := 0.9

## La velocità del gioco adesso.
var speed := 1

## Cosa → secondi veri prima che si possa ripetere.
var _left: Dictionary[StringName, float] = {}


## Ogni quanto, in tempo vero, si mostra un attacco: a ×4 ne resta uno su due.
static func attack_gap_s(combat: Combat) -> float:
	# Le prove della grafica possono fare a meno degli eroi.
	if combat.state.active() == &"":
		return 0.0
	return ATTACK_SHARE / (combat.attacks.attack_rate() * FREE_SPEED)


## Il tempo vero, non quello della partita.
func advance(delta: float) -> void:
	for id: StringName in _left.keys():
		_left[id] -= delta
		if _left[id] <= 0.0:
			_left.erase(id)


## Vero se `id` si può mostrare o suonare adesso. Da qui conta `gap_s` prima della prossima volta.
func allows(id: StringName, gap_s: float) -> bool:
	if speed > FREE_SPEED and id in _left:
		return false
	_left[id] = gap_s
	return true
