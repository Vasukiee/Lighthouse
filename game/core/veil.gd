class_name Veil
extends RefCounted
## La Nenia e il suo velo. Chi muore mentre lei è in campo finisce nel velo, tranne chi muore bloccato e chi nasce solo da altri.
## Ogni tanto lei canta, e si ferma tutto il resto, eroi compresi: gli ordini si possono dare lo stesso. Alla fine quelli nel
## velo si rialzano dietro di lei, con una parte della salute, e possono rialzarsi ancora. Caduta lei, chi ha rialzato si ricorica e chi era nel velo non torna più.
## Appartiene a un Combat, che lo fa avanzare. Lo stesso fa `veloce/lampo.cpp`: una regola cambiata qui va cambiata anche lì.

const SINGER := &"nenia"

## Lei, null se è morta.
var singer: Enemy
## Chi è nel velo, dal primo caduto.
var fallen: Array[StringName] = []

## Solo un riferimento debole: Combat possiede già questo oggetto, e un ciclo non si libera mai.
var _combat: WeakRef
## Da quanto aspetta di cantare, o da quanto canta. Bloccata o spinta via non conta.
var _song_t := 0.0


func _init(c: Combat, e: Enemy) -> void:
	_combat = weakref(c)
	singer = e


## Da chiamare all'inizio di ogni passo: finito il canto, si rialzano. Mai mentre si scorrono i nemici.
func step() -> void:
	if singer == null or not singer.is_singing or _song_t < singer.data.canta.dura_s - Combat.EPSILON:
		return
	singer.is_singing = false
	singer.songs += 1
	_song_t = 0.0
	var risen: Array[int] = []
	for kind in fallen:
		risen.append(_raise(kind).uid)
	fallen.clear()
	_c().emit_event({type = &"raised", uid = singer.uid, uids = risen})


## Vero se in questo passo canta e il mondo sta fermo, anche la lampada che il Cieco tiene spenta: non passa nemmeno il tempo del round. Se la si blocca, la si spinge o la si tira il
## canto si interrompe, e intanto il mondo riparte.
func is_hushed() -> bool:
	return singer != null and singer.is_singing and not _c().is_stuck(singer) and singer.push_left_m <= 0.0 \
			and singer.haul_t <= Combat.EPSILON \
			and _song_t < singer.data.canta.dura_s - Combat.EPSILON


## Vero se in questo passo `e` non fa altro che cantare. Con il velo vuoto non comincia: aspetta il primo che cade.
func holds(e: Enemy) -> bool:
	if e != singer:
		return false
	_song_t += Combat.TICK
	if not e.is_singing and _song_t >= e.data.canta.ogni_s - Combat.EPSILON and not fallen.is_empty():
		e.is_singing = true
		_song_t = 0.0
		_c().emit_event({type = &"song", uid = e.uid, duration_s = e.data.canta.dura_s})
		_c().attacks.snaps(e, e.data.canta.dura_s)
	return e.is_singing


## Da chiamare quando muore qualcuno, appena tolto dal campo.
func on_death(e: Enemy) -> void:
	if singer == null:
		return
	if e == singer:
		_say_farewell()
	elif _enters(e):
		fallen.append(e.kind)
		_c().emit_event({type = &"veiled", uid = e.uid, place = fallen.size() - 1})


## Comincia a cantare tra tanti secondi: serve alla scena del bestiario.
func sing_in(seconds: float) -> void:
	_song_t = singer.data.canta.ogni_s - seconds


## Da quanto canta, da 0 a 1.
func song_share() -> float:
	return clampf(_song_t / singer.data.canta.dura_s, 0.0, 1.0) if singer != null and singer.is_singing else 0.0


## Chi muore bloccato resta dov'è. Chi nasce solo da altri, come la Larva, non ha un round di comparsa.
func _enters(e: Enemy) -> bool:
	return not e.is_boss and "dal_round" in e.data and not _c().is_stuck(e)


## Per la luce è un nemico nuovo: chi aiuta agisce su di lui un'altra volta. Non lascia più né olio né Occhi.
func _raise(kind: StringName) -> Enemy:
	var c := _c()
	var data: Dictionary = singer.data.canta
	var r := minf(Db.rules().luce.comparsa_m, singer.r + c.roll(data.dietro_m[0], data.dietro_m[1]))
	var e := c.spawn(kind, singer.angle + c.roll(-data.largo_m, data.largo_m) / r, r)
	e.has_risen = true
	e.hp = e.max_hp * data.quota_salute
	e.rise_t = data.si_alza_s
	return e


## Chi ha rialzato se ne va con lei: non l'ha ucciso nessuno.
func _say_farewell() -> void:
	var gone: Array[int] = []
	for e in _c().enemies:
		if e.has_risen:
			e.hp = 0.0
			e.is_drowned = true
			gone.append(e.uid)
	_c().emit_event({type = &"farewell", uid = singer.uid, uids = gone})
	singer.is_singing = false
	singer = null
	fallen.clear()


func _c() -> Combat:
	return _combat.get_ref()
