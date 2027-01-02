class_name EnemyView
extends Node2D
## Un nemico sullo schermo: il corpo, che si vede solo alla luce, e gli occhi, sempre visibili.
## Corpo e occhi hanno fotogrammi della stessa misura: si muovono e si girano insieme.

## Uguale per tutti i nemici: Arena ci scrive centro e raggio della luce.
const BODY_MATERIAL: ShaderMaterial = preload("res://view/body_material.tres")
## Come BODY_MATERIAL, ma al buio resta un po' visibile: è delle mani.
const HANDS_MATERIAL: ShaderMaterial = preload("res://view/hands_material.tres")
## Del Relitto: il buio lo fa la nebbia, che oltre la luce lo lascia intravedere.
const SHIP_MATERIAL: ShaderMaterial = preload("res://view/ship_material.tres")
const ART_PATH := "res://art/%s_%s.png"
## Fotogrammi della camminata in ogni disegno: gli stessi di Body nella scena.
const BODY_FRAMES := 2
## Durata, in secondi, di ogni tratto degli occhi che si aprono a turno e poi restano aperti.
const OPENING_S := 0.35
const ALL_OPEN_S := 2.0
## Scatti di lato della larva, in pixel, uno ogni DART_S.
const DARTS: Array[float] = [0.0, 0.0, 2.0, 1.0, 1.0, -1.0, -2.0, -2.0, 0.0, 1.0]
const DART_S := 0.12
## Movimenti che chiudono qualche occhio.
const CLOSING: Array[StringName] = [&"battito_lento", &"uno_si_spegne", &"si_aprono_a_turno", &"si_accendono_uno_a_uno"]
## Di quanti pixel si abbassa il Rematore quando tira.
const STROKE_PX := 2.0
## Il Relitto sta dov'è la sua prua: il centro del disegno è più in là di così.
const SHIP_OUT_PX := 42.0
## Dove si attaccano i Calafati, dal centro del Relitto che arriva dall'alto: lontano dai remi e sotto gli oblò.
const CAULKER_PLACES: Array[Vector2] = [
	Vector2(-13, 6), Vector2(14, 7), Vector2(-38, 4), Vector2(39, 5), Vector2(-23, 28), Vector2(25, 30),
]
## Quanto ci mette un Calafato ad aggrapparsi, e ogni quanto picchia, e per quanto il mazzuolo resta giù.
const CLING_S := 0.5
const BODY_Z := -3
## Sullo scafo i Calafati stanno sopra la nebbia, e anche al buio si vedono più della nave.
const CREW_MATERIAL: ShaderMaterial = preload("res://view/crew_material.tres")
const KNOCK_S := 0.9
const KNOCK_DOWN_S := 0.22
## Il nero del Calafato sta sopra il bagliore della luce, o si perderebbe nello scafo.
const BLACK_LOOKS: Array[StringName] = [&"calafato"]

## Colpo ricevuto: colore moltiplicato, rinculo in pixel e durata.
const FLASH_COLOR := Color(2.8, 2.6, 2.2)
const RECOIL_PX := 2.0
const FLASH_S := 0.16
const DEATH_S := 0.45

## Le Mani dalla terra: fotogrammi di come escono, quanto ci mettono a salire e a tornare sotto. Sono due,
## ai lati per non coprire il corpo; sui corpi più larghi di così altre due stanno in mezzo.
const HANDS_TEXTURE: Texture2D = preload("res://art/mani.png")
const HAND_FRAMES := 4
const RISE_S := 0.12
const SINK_S := 0.15
const WIDE_PX := 40.0
## Quanto il loro centro sta fuori dal corpo: solo le dita ci passano sopra.
const HAND_OUT_PX := 1.0
## Quando ai piedi è già buio escono davanti al nemico, una accanto all'altra: a quanti radianti, visti
## dal faro.
const HANDS_APART := 0.46
## Davanti alla prua del Relitto stanno più strette, o sembrerebbero tenere la terra.
const HANDS_AT_PROW := 0.3
## Il segno del Marchio appena messo: quanto dura l'arrivo, e quanto è grande all'inizio.
const STAMP_S := 0.35
const STAMP_SCALE := 3.0

## Come si presenta un boss ogni volta che torna o si divide, vedi BossMoves: a ogni aspetto il suo disegno e la sua morte.
const LOOKS: Dictionary[StringName, Array] = {
	&"palombaro": [&"palombaro", &"palombaro_rotto"], &"banco": [&"banco", &"banco_meta", &"banco_quarto"],
	&"relitto": [&"relitto", &"relitto_squarciato"],
}
## Quanto ci mette un pezzo ad arrivare al suo posto.
const SWING_S := 0.45
## Chi viene tirato via nel buio resta un momento fermo con il casco rotto e la corda che si tende, poi sparisce.
const STILL_S := 0.35
const PULL_S := 0.8
## Quanta strada fa al buio, tornando, prima che l'occhio si riapra, e quanta quando è aperto del tutto. In metri: prima
## che si riapra, quello che è stato tirato via dev'essere sparito.
const RETURN_M := Vector2(1.1, 1.7)

## Il Soffio, al buio: quanta strada fa tra un occhio che si apre e l'altro.
const EYE_EVERY_M := 0.3
## I pezzi di chi si è diviso non si disegnano più vicini di così al faro, in metri: uno sull'altro non si conterebbero.
const PIECES_APART_M := 1.7
## Lo stesso quando si è diviso così tante volte che i pezzi sono otto.
const MANY_PIECES_APART_M := 2.6
const MANY_PIECES_ACT := 3

## Chi l'amo coglie mentre scatta: il "?!" sopra la testa e gli occhi spalancati. Quanto durano in tempo vero, qualunque
## sia la velocità, quanto ci mette il segno a saltare fuori e a sparire, e da quanto sotto il suo posto parte.
const STARTLE_TEXTURE: Texture2D = preload("res://art/stupore.png")
const STARTLE_S := 0.55
const STARTLE_IN_S := 0.09
const STARTLE_OUT_S := 0.12
const GENTLE_STARTLE_FADE_S := 0.18
const STARTLE_JUMP_PX := 5.0
const WIDE_EYES := "occhi_spalancati"

## Di quanto i piedi di chi sembra vero stanno sopra il fondo del suo posto.
const WAX_FEET := Vector2(0, -3)
## Dove sta il Marchio, in pixel dal centro: su di lei in cima al velo, non sul viso; su chi è sotto il velo, sopra la schiena.
const WAX_MARK_PX := Vector2(-58, -30)
## La Nenia: quanti graffi ha al massimo sul viso, uno per canto.
const SCRATCHES := 6
## Chi lei rialza viene su da terra di tanti pixel. Quando cade lei si ricorica, in tanti secondi veri.
const RISE_PX := 9.0
const LIE_S := 0.55
## In quanto si volta, di quanto al massimo aspetta ognuno, e con meno lampi.
const TURN_S := 0.28
const TURN_SPREAD_S := 0.16
const GENTLE_TURN_S := 0.5

static var _art: Dictionary[String, Texture2D] = {}
## Disegno → la colonna in mezzo ai suoi occhi.
static var _eyes_middle: Dictionary[StringName, int] = {}

var kind: StringName
## Quale dei disegni ha adesso: è l'id, o uno di LOOKS.
var look: StringName
## Di chi sono gli occhi che si vedono: i suoi, tranne al buio dove gli occhi mentono, vedi disguise().
var eyes_kind: StringName
## Niente lampi né sfarfallii.
var gentle := false

## A partita persa: il corpo non si muove più dal suo posto, gli occhi sì.
var still := false

## Quanto è ancora lontano dal suo posto, in radianti attorno al faro: di un boss che si è appena diviso.
var swing := 0.0
## Quanto si vede: meno di 1 mentre torna dal buio.
var presence := 1.0:
	set(value):
		if value != presence:
			presence = value
			modulate.a = value

## Vero se ha il Marchio: il segno sta sopra la testa e si vede anche al buio.
var marked := false:
	set(value):
		if value != marked:
			marked = value
			mark.visible = value

var _movement: StringName
## Quante volte è tornato o si è diviso, vedi Enemy.act.
var _act := 0
## Quanti occhi ha, e il fotogramma che mostrano mentre respira o accende gli oblò: -1 se vanno per conto loro.
var _eye_count := 0
var _told_frame := -1
## Il tempo del combattimento, su cui remano tutti insieme: -1 fuori.
var beat_s := -1.0
## Da quale angolo viene, e quanto manca: da 1 a 0.
var _swing_from := 0.0
var _swing_left := 0.0
## Da dove e fin dove viene tirato via, e da quanto.
var _pull_from := Vector2.ZERO
var _pull_to := Vector2.ZERO
var _pulled_s := 0.0
## Da 1, appena colpito, a 0.
var _flash := 0.0
## Da 1, segno appena messo, a 0.
var _stamp := 0.0
## Da quanto è sorpreso, in secondi: INF se non lo è. Il segno c'è dalla prima volta che serve.
var _startled_s := INF
var _startle_mark: Sprite2D
## Di quale disegno sono gli occhi che si vedono.
var _eyes_look: StringName
## Quanto dura la presa delle mani. Da un combattimento ripreso non si sa: sono già fuori.
var _hold_s := INF
## Create la prima volta che servono: a molti non servono mai.
var _hands: Array[Sprite2D] = []
## Dove sta ognuna ai piedi del nemico.
var _hand_places := PackedVector2Array()
## Come muore un boss: c'è da quando comincia a morire.
var _death: BossDeath
## Il suo ballo: c'è solo finché balla.
var _dance: BossDance
## Il boccale di chi canta, vedi Shanty.
var _singer: Singer
## Per quale posto e quale luce sono già sistemate.
var _placed_for := Vector3.INF

## Da 0 a 1, quanto un Calafato è ormai aggrappato al Relitto.
var _cling := 0.0
## Il nero del corpo, per chi lo ha a parte.
var _black: Sprite2D

## A che punto è il canto della Nenia, da 0 a 1.
var song_share := 0.0
## I graffi della Nenia: ci sono dal primo canto.
var _scratches: Sprite2D
## La Nenia, e chi lei rialza: figure che sembrano vere, al posto dei quadretti. Gli occhi di chi è sotto il velo sono i suoi.
var _wax: WaxView
## Di lei, in tempo di gioco: adesso, da quando ha finito di cantare e da quando il canto si è interrotto. E quanta strada ha fatto.
var _wax_t := 0.0
var _sang_t := -INF
var _broke_t := -INF
var _was_singing := false
var _songs := 0
var _walked_px := 0.0
## Chi si rialza esce a ventaglio attorno a lei, di tanti pixel di lato, e si riavvicina alla sua strada camminando.
var fan_px := 0.0
var _eyes_off := Vector2.ZERO
var _fan_r := 0.0
## Da quanto se ne va, in secondi veri.
var _parted_s := 0.0
## Quanto è in piedi chi lei sta rialzando, da 0 a 1.
var _risen := 1.0
## Da quanto si sta ricoricando: negativo finché aspetta il suo turno, INF se muore come gli altri.
var _lying_s := INF
## A lampada spenta torna sui suoi passi: da 0, rivolto al faro, a 1, di spalle.
var _turned := 0.0
var _turns_away := false
var _turn_wait_s := 0.0
## Di chi è voltato resta la metà degli occhi dalla parte dove va. C'è dalla prima volta che serve.
var _aside: Sprite2D
## Vero nei round del Cieco, vedi hide_body().
var _is_unseen := false

@onready var body: Sprite2D = $Body
@onready var eyes: Sprite2D = $Eyes
@onready var mark: Sprite2D = $Mark


## Va chiamato quando il nodo è già nella scena.
func setup(new_kind: StringName) -> void:
	kind = new_kind
	eyes_kind = kind
	_read_eyes()
	# Gli altri aspetti si caricano adesso: a metà di un combattimento non si aspetta.
	for other: StringName in LOOKS.get(kind, [kind]):
		if BossDeath.has(other):
			BossDeath.prepare(other)
	_dress()
	animate(0.0)


## Mostra un boss com'è adesso: si legge tutto dal nemico, così vale anche per un combattimento ripreso a metà.
func follow(e: Enemy) -> void:
	if e.act != _act:
		_act = e.act
		_dress()
	if "fiato" in e.data:
		_told_frame = _frame_of_breath(e)
	elif "affonda" in e.data:
		_told_frame = 0 if e.portholes == _eye_count else 1 + e.portholes
	elif "torna" in e.data:
		presence = 1.0 if e.act == 0 or not e.bands_entered.is_empty() \
				else smoothstep(RETURN_M.x, RETURN_M.y, e.data.torna.da_m - e.r)
	elif e.kind == Veil.SINGER:
		_show_song(e)


## Mentre canta ha un altro disegno e gli occhi aperti. A ogni canto un graffio in più sul viso, che resta.
func _show_song(e: Enemy) -> void:
	_told_frame = int(e.is_singing)
	body.texture = art(look, "canto" if e.is_singing else "corpo")
	var count := mini(e.songs + int(e.is_singing), SCRATCHES)
	if _wax != null:
		_wax.crack(count - (1.0 - smoothstep(0.1, 0.4, song_share) if e.is_singing else 0.0))
		return
	if count == 0:
		return
	if _scratches == null:
		_scratches = Sprite2D.new()
		_scratches.texture = art(look, "graffi")
		_scratches.hframes = SCRATCHES
		_scratches.vframes = 2
		add_child(_scratches)
	_scratches.frame_coords = Vector2i(count - 1, int(e.is_singing))


func _wear_wax() -> void:
	_wax = WaxView.new()
	add_child(_wax)
	move_child(_wax, 0)
	body.self_modulate.a = 0.0
	if kind == Veil.SINGER:
		eyes.self_modulate.a = 0.0
		mark.position.y = WAX_MARK_PX.x


## Di lei: quale figura si vede adesso, al secondo `t` di gioco. `r` è quanto dista dal faro, in metri. `sings` è falso anche se
## sta cantando ma è bloccata: il canto si spezza, e poi riprende da dov'era.
func move_wax(e: Enemy, t: float, r: float, sings: bool) -> void:
	_wax_t = t
	_walked_px = -r * Arena.PX_PER_M
	if _was_singing and not sings:
		if e.songs > _songs:
			_sang_t = t
		else:
			_broke_t = t
	_was_singing = sings
	_songs = e.songs
	var after := int((t - _sang_t) * WaxView.FPS) if _sang_t > -INF else WaxView.AFTER.y
	var broken := int((t - _broke_t) * WaxView.FPS) if _broke_t > -INF else WaxView.BROKEN.y
	if sings:
		_wax.pose("lei", WaxView.SONG.x + mini(int(song_share * WaxView.SONG.y), WaxView.SONG.y - 1))
	elif broken < WaxView.BROKEN.y:
		_wax.pose("lei", WaxView.BROKEN.x + broken)
	elif after < WaxView.AFTER.y:
		_wax.pose("lei", WaxView.AFTER.x + after)
	elif r <= Db.rules().nemici.contatto_m + 0.01:
		_wax.pose("lei", WaxView.IDLE.x + int(t * WaxView.FPS) % WaxView.IDLE.y)
	else:
		_wax.step(_walked_px)


## L'ha rialzato la Nenia: da qui è una sagoma sotto il velo, con gli occhi di prima.
func wear_veil() -> void:
	if _wax != null or kind not in WaxView.SHAPES:
		return
	_wear_wax()
	_wax.size = WaxView.SIZES.get(kind, 1.0)
	_eyes_off = Rect2(eyes_texture(kind).region).get_center() - Vector2(eyes.texture.get_width() / float(eyes.hframes), eyes.texture.get_height()) / 2.0
	_wax.pose("%s_cade" % WaxView.SHAPES[kind], WaxView.EMPTIES - 1)
	mark.position.y = WAX_MARK_PX.y


## Di quanto è di lato adesso, in radianti, a `r` metri dal faro. Arrivato al faro, per niente.
func fanned(r: float) -> float:
	_fan_r = maxf(_fan_r, r)
	return fan_px / Arena.PX_PER_M / maxf(r, 1.0) * smoothstep(0.0, 1.0, r / _fan_r) if fan_px != 0.0 else 0.0


## Sotto il velo: a che punto è del passo, dopo tanti pixel di strada.
func move_veiled(px: float) -> void:
	_walked_px = px
	var shape := WaxView.SHAPES[kind]
	if _risen < 1.0:
		_wax.pose("%s_cade" % shape, WaxView.RISES[mini(int(_risen * WaxView.RISES.size()), WaxView.RISES.size() - 1)])
	else:
		_wax.pose("%s_cammina" % shape, WaxView.STEPS.x + int(fposmod(px / WaxView.STEPS_PX, 1.0) * WaxView.STEPS.y))


func is_veiled() -> bool:
	return _wax != null and kind != Veil.SINGER


## Quanto è già in piedi chi la Nenia sta rialzando, da 0 a 1: viene su da terra, e gli occhi si aprono.
func rise(share: float) -> void:
	_risen = share
	presence = smoothstep(0.0, 0.6, share)
	eyes.scale.y = share


## È caduta la Nenia che l'aveva rialzato: tra `after_s` secondi si ricorica e chiude gli occhi.
func lie_down(after_s: float) -> void:
	_lying_s = -after_s


func is_lying() -> bool:
	return _lying_s < INF


## Prima che entri nella luce gli occhi si aprono a turno, uno ogni tanta strada. Poi seguono il respiro. Tutti insieme mai,
## e quando trattiene il fiato si spalancano tutti insieme. Colpendolo si chiudono, e senza fiato restano socchiusi.
func _frame_of_breath(e: Enemy) -> int:
	if e.is_inhaling:
		return 2 * _eye_count - clampi(ceili(_eye_count * e.breath_left / e.breath_need), 1, _eye_count)
	if e.is_breathless:
		return 2 * _eye_count
	if not e.entered:
		return 1 + int(fposmod(-e.r / EYE_EVERY_M, _eye_count - 1))
	var filled: float = e.breath_t / (e.data.accorcia_ogni_s - e.data.fiato.dura_s)
	return 1 + clampi(int(filled * (_eye_count - 1)), 0, _eye_count - 2)


## Mette il disegno del suo aspetto. Chi ballava riprende con quello nuovo.
func _dress() -> void:
	stop_dancing()
	var looks: Array = LOOKS.get(kind, [kind])
	look = looks[mini(_act, looks.size() - 1)]
	body.texture = art(look, "corpo")
	_dress_eyes(look)
	if kind == Wreck.SHIP:
		body.material = SHIP_MATERIAL
	if look in BLACK_LOOKS and _black == null:
		_black = Sprite2D.new()
		_black.texture = art(look, "nero")
		_black.hframes = BODY_FRAMES
		_black.material = BODY_MATERIAL
		_black.z_index = BossDeath.BLACK_Z
		add_child(_black)
		move_child(_black, body.get_index() + 1)
	mark.position.y = -(body.texture.get_height() + mark.texture.get_height()) / 2.0
	# Le mani stanno ai lati del corpo: con un'altra misura si rifanno.
	for hand in _hands:
		hand.queue_free()
	_hands.clear()
	_hand_places.clear()
	_placed_for = Vector3.INF
	if kind == Veil.SINGER and _wax == null:
		_wear_wax()


## Gli occhi di un disegno: ogni fotogramma è largo come uno del corpo dello stesso disegno.
func _dress_eyes(whose: StringName) -> void:
	var its_body: Texture2D = art(whose, "corpo")
	_eyes_look = whose
	eyes.frame = 0
	eyes.texture = art(whose, WIDE_EYES if is_startled() else "occhi")
	@warning_ignore("integer_division")
	eyes.hframes = eyes.texture.get_width() / (its_body.get_width() / BODY_FRAMES)


## Come si muovono gli occhi che si vedono, e quanti sono.
func _read_eyes() -> void:
	var data := Db.boss(eyes_kind) if eyes_kind in Db.ids(&"boss") else Db.enemy(eyes_kind)
	_movement = data.occhi.movimento
	_eye_count = data.occhi.numero


## Porta gli occhi di un'altra creatura comune: disegno e movimento sono i suoi, così nemmeno quello tradisce chi è.
func disguise(whose: StringName) -> void:
	if whose == eyes_kind:
		return
	eyes_kind = whose
	_read_eyes()
	_dress_eyes(whose)


## Da qui mostra i suoi occhi, per sempre: è arrivato alla luce, e chi si è visto si riconosce.
## Le Nemesi, che si disegnano da sé, non ne portano mai altri.
func reveal() -> void:
	if eyes_kind != &"":
		disguise(kind)


## Da qui arriva al suo posto girando attorno al faro: `from` è quanto ne è lontano adesso, in radianti.
func swing_from(from: float) -> void:
	_swing_from = from
	_swing_left = 1.0
	swing = from


## Quanto è lontano dal faro sullo schermo chi in realtà ne dista `r` metri.
func shown_distance(r: float) -> float:
	if _act == 0 or kind != &"banco":
		return r
	return maxf(r, (PIECES_APART_M if _act < MANY_PIECES_ACT else MANY_PIECES_APART_M) * (1.0 - _swing_left))


func settle(delta: float) -> void:
	if _swing_left > 0.0:
		_swing_left = maxf(0.0, _swing_left - delta / SWING_S)
		swing = _swing_from * smoothstep(0.0, 1.0, _swing_left)


## Il Palombaro con il casco appena rotto: la corda lo tira via, fino a tanti pixel dal faro. Poi va chiamato pull().
func start_pull(to_px: float) -> void:
	_act = 1
	_dress()
	hold(0.0)
	marked = false
	_pull_from = position
	_pull_to = position.normalized() * maxf(to_px, position.length())


## Quanto è tesa la corda, da 0 a 1.
func rope_tension() -> float:
	return smoothstep(0.0, STILL_S, _pulled_s)


## Vero quando non si vede più. `delta` è il tempo della partita.
func pull(delta: float) -> bool:
	_pulled_s += delta
	var share := clampf((_pulled_s - STILL_S) / PULL_S, 0.0, 1.0)
	position = _pull_from.lerp(_pull_to, share * share)
	modulate.a = 1.0 - smoothstep(0.55, 1.0, share)
	recover(delta)
	return share == 1.0


## Il disegno di una parte di `of`. Resta caricato: altrimenti, morto l'ultimo del suo tipo, il prossimo che nasce lo rilegge dal
## disco a metà di un combattimento.
static func art(of: StringName, part: String) -> Texture2D:
	var path := ART_PATH % [of, part]
	if path not in _art:
		_art[path] = load(path)
	return _art[path]


## Gli occhi di una creatura, tutti aperti e fermi, da mostrare fuori dall'arena. Senza bordi vuoti,
## così stanno al centro del loro riquadro.
static func eyes_texture(new_kind: StringName) -> AtlasTexture:
	if NemesisView.has(new_kind):
		return NemesisView.still_eyes(new_kind)
	var result := AtlasTexture.new()
	result.atlas = art(new_kind, "occhi")
	var body_texture: Texture2D = art(new_kind, "corpo")
	@warning_ignore("integer_division")
	var frame := Rect2i(0, 0, body_texture.get_width() / BODY_FRAMES, body_texture.get_height())
	result.region = result.atlas.get_image().get_region(frame).get_used_rect()
	return result


## La sagoma del corpo com'è adesso, anche mentre muore: disegno, pezzo del disegno, angolo in alto e se è girata.
func silhouette() -> Array:
	if _death != null:
		var dying := _death.silhouette()
		dying[2] += position
		return dying
	if _dance != null and _dance.visible:
		return _dance.silhouette(self)
	var size := body.get_rect().size
	return [body.texture, Rect2(Vector2(body.frame * size.x, 0), size), position + body.position - size / 2.0, body.flip_h]


## Per EchoWave: la sagoma com'è adesso, con disegno, pezzo, dove va e come è girata, se è una figura che sembra vera, che cosa dire
## allo shader, e dove comincia il pezzo.
func outline(hold := 0.0, has_shadow := true) -> Array:
	var told := Color(hold, modulate.a, float(has_shadow))
	if _wax != null:
		return _wax.outline(transform, told)
	var shape := silhouette()
	var size: Vector2 = shape[1].size
	var wide := body.scale.x if _death == null else 1.0
	var at := Transform2D(0.0, Vector2(-wide if shape[3] else wide, 1.0), 0.0, shape[2] + size / 2.0)
	return [shape[0], shape[1], at, false, told, -size / 2.0]


## Nei round del Cieco i corpi non si vedono: li disegna EchoWave.
func hide_body(hidden: bool) -> void:
	_is_unseen = hidden
	if _wax != null:
		_wax.hide_body(hidden)


func is_dying_loudly() -> bool:
	return _death != null


## Dove il suo colpo arriva al faro: del Relitto, la prua.
func front() -> Vector2:
	return position - position.normalized() * SHIP_OUT_PX if kind == Wreck.SHIP else position


## Un Calafato a bordo: si aggrappa al posto `place` del Relitto, che sta in `ship_at`, e come lui si intravede al buio.
func cling(is_aboard: bool, ship_at: Vector2, place: int, game_delta: float) -> void:
	_cling = move_toward(_cling, float(is_aboard), game_delta / CLING_S)
	body.material = CREW_MATERIAL if _cling > 0.0 else BODY_MATERIAL
	body.z_index = BossDeath.BLACK_Z if _cling > 0.0 else BODY_Z
	if _cling > 0.0:
		position = position.lerp(ship_at + CAULKER_PLACES[place % CAULKER_PLACES.size()], smoothstep(0.0, 1.0, _cling))


## Il colpo di mazzuolo, ognuno al momento suo. Con INF lo tiene su.
func knock(time: float, number: int) -> void:
	body.frame = 0 if time == INF else int(fposmod(time + number * KNOCK_S * 0.37, KNOCK_S) < KNOCK_DOWN_S)


## Dove posa i piedi, dal suo centro.
func feet() -> Vector2:
	return Vector2(0, body.texture.get_height() / 2.0)


## Dove si vedono arrivare i colpi, dal centro del faro.
func middle() -> Vector2:
	return position


## I disegni guardano a destra: chi sta a destra del faro si gira verso sinistra.
func face_tower() -> void:
	body.flip_h = (position.x > 0.0) != (_turned >= 0.5)
	eyes.flip_h = body.flip_h


## Da qui si volta, o torna a guardare il faro. Ognuno un po' dopo l'altro: `number` dice quanto.
func turn_away(away: bool, number: int) -> void:
	if away != _turns_away:
		_turns_away = away
		_turn_wait_s = TURN_SPREAD_S * fposmod(number * 0.618, 1.0)


func is_turned_away() -> bool:
	return _turns_away


## Si volta: il corpo si stringe, e si riapre dall'altra parte. Va chiamato dopo animate().
func turn(delta: float) -> void:
	if _turned == 0.0 and not _turns_away:
		return
	_turn_wait_s -= delta
	if _turn_wait_s <= 0.0:
		_turned = move_toward(_turned, float(_turns_away), delta / (GENTLE_TURN_S if gentle else TURN_S))
	# A quadretti interi: quattro larghezze.
	var wide := maxf(0.25, ceilf(absf(cos(_turned * PI)) * 4.0) / 4.0)
	for part: Sprite2D in [body, eyes, _black, _scratches]:
		if part != null:
			part.scale.x = wide
	_look_aside(wide)


## Il Palombaro intero ha un oblò solo, e se ne vede metà. Gli altri boss hanno occhi da tutte le parti: voltandosi non ne
## nascondono, e nemmeno chi balla.
func _look_aside(wide: float) -> void:
	# La Nenia ha gli occhi nella sua figura, che si gira tutta intera.
	if _wax != null and not is_veiled():
		return
	var is_aside := _turned >= 0.5 and not BossDeath.has(look) and not is_dancing()
	if is_aside and _aside == null:
		_aside = Sprite2D.new()
		_aside.region_enabled = true
		add_child(_aside)
		move_child(_aside, eyes.get_index() + 1)
	if _aside == null:
		return
	_aside.visible = is_aside
	# Chi è sotto il velo li ha solo da quando è in piedi.
	var seen := smoothstep(WaxView.EYES_FROM, 1.0, _risen) if is_veiled() else 1.0
	_aside.self_modulate.a = seen
	if not is_dancing():
		eyes.self_modulate.a = seen * float(not is_aside)
	if not is_aside:
		return
	if _eyes_look not in _eyes_middle:
		_eyes_middle[_eyes_look] = roundi(eyes_texture(_eyes_look).region.get_center().x)
	var middle := _eyes_middle[_eyes_look]
	var frame := eyes.get_rect().size
	_aside.texture = eyes.texture
	_aside.region_rect = Rect2(eyes.frame * frame.x + middle, 0.0, frame.x - middle, frame.y)
	_aside.flip_h = eyes.flip_h
	_aside.scale.x = wide
	_aside.position = eyes.position + Vector2(-middle if eyes.flip_h else middle, 0.0) / 2.0


## Fotogramma della camminata.
func walk(step: int) -> void:
	body.frame = posmod(step, body.hframes)


## Muove gli occhi. I sobbalzi spostano tutto il nemico, così gli occhi restano al loro posto.
## Con `keep_open` nessun occhio si chiude: in anteprima lampeggiano già tutti insieme.
func animate(time: float, keep_open := false) -> void:
	var frame := 0
	var offset := Vector2.ZERO
	match _movement:
		&"battito_lento":
			var t := fposmod(time, 4.4)
			frame = 1 if t < 0.1 or t >= 0.28 and t < 0.38 else 2 if t < 0.28 else 0
		&"uno_si_spegne":
			var t := fposmod(time, 3.1)
			frame = int(t >= 0.45 and t < 1.1 or not gentle and (t < 0.12 or t >= 0.25 and t < 0.32))
		&"si_aprono_a_turno":
			var t := fposmod(time, ALL_OPEN_S + OPENING_S * (_eye_count - 1)) - ALL_OPEN_S
			frame = _told_frame if _told_frame >= 0 else 0 if t < 0.0 else 1 + int(t / OPENING_S)
		&"si_accendono_uno_a_uno":
			var t := fposmod(time, ALL_OPEN_S + OPENING_S * _eye_count) - ALL_OPEN_S
			frame = _told_frame if _told_frame >= 0 else 0 if t < 0.0 else 1 + int(t / OPENING_S)
		&"a_strappi":
			var stroke: Dictionary = Db.enemy(eyes_kind).strappo
			var t := fposmod(time if beat_s < 0.0 else beat_s, stroke.ciclo_s)
			offset.y = STROKE_PX * float(t >= stroke.ciclo_s - stroke.scatto_s)
		&"chiusi":
			frame = maxi(0, _told_frame)
		&"tremolio":
			frame = int(time * 10.0)
		&"nuoto_in_cerchio":
			frame = int(time * 9.0)
		&"sobbalzo":
			offset.y = -absf(sin(time * 2.2)) if still else -2.5 * absf(sin(time * 9.0))
		&"guizzo":
			offset.x = DARTS[int(time / DART_S) % DARTS.size()]
	# Chi è sorpreso li tiene aperti, tranne chi intanto respira: lì dicono a che punto è.
	if (keep_open or is_startled() and _told_frame < 0) and _movement in CLOSING:
		frame = 0
	eyes.frame = frame % eyes.hframes
	var recoil := position.normalized() * RECOIL_PX * _flash
	eyes.position = offset + recoil
	body.position = recoil if still else offset + recoil
	if _risen < 1.0 and not is_veiled():
		body.position.y += roundf(RISE_PX * (1.0 - _risen))
		eyes.position.y = body.position.y
	_place_wax()
	if _scratches != null:
		_scratches.position = eyes.position
		_scratches.flip_h = eyes.flip_h
	if _black != null:
		_black.position = body.position
		_black.frame = body.frame
		_black.flip_h = body.flip_h
		_black.visible = body.visible


func _place_wax() -> void:
	if _wax == null:
		return
	_wax.flipped = body.flip_h
	_wax.visible = body.visible or kind == Veil.SINGER
	_wax.tint(body.modulate)
	var at := body.position + feet() + WAX_FEET
	if not is_veiled():
		# A strattoni: sta ferma, e poi è già più avanti.
		_wax.position = at - position.normalized() * (WaxView.ahead(_walked_px) if not _was_singing else 0.0)
		return
	_wax.position = at
	# Nel suo disegno gli occhi non stanno al centro: qui conta dove sono loro.
	var off := _eyes_off
	if eyes.flip_h:
		off.x = -off.x
	eyes.position = (at + _wax.eyes_at() - off).round()
	eyes.scale.y = 1.0
	eyes.self_modulate.a = smoothstep(WaxView.EYES_FROM, 1.0, _risen)


## Un lampo sul corpo, che nel buio resta coperto. Gli occhi rinculano, ma non cambiano colore.
func hit() -> void:
	_flash = 1.0


## Le mani lo afferrano adesso, per tanti secondi di gioco.
func grab(duration_s: float) -> void:
	_hold_s = duration_s


## Mostra le mani finché lo tengono: `left_s` sono i secondi di gioco che mancano, 0 se è libero.
## `lit_px` è fin dove la luce è piena: le mani restano tutte lì dentro. Se però la luce si è accorciata e lui
## è rimasto al buio, le mani restano accanto a lui.
func hold(left_s: float, lit_px := INF) -> void:
	if left_s <= 0.0:
		_hold_s = INF
		if is_held():
			for hand in _hands:
				hand.visible = false
		return
	if _hands.is_empty():
		_add_hands()
	_place_hands(lit_px)
	var out := clampf(minf((_hold_s - left_s) / RISE_S, left_s / SINK_S), 0.0, 1.0)
	for hand in _hands:
		hand.visible = true
		hand.frame = roundi(out * (HAND_FRAMES - 1))


## Vero da quando le mani l'hanno afferrato a quando lo lasciano.
func is_grabbed() -> bool:
	return _hold_s < INF


func is_held() -> bool:
	return not _hands.is_empty() and _hands[0].visible


func hands() -> Array[Sprite2D]:
	return _hands


## Il Marchio arriva adesso: il segno gli cala addosso. Con meno lampi compare piano.
func stamp() -> void:
	_stamp = 1.0


## L'amo l'ha colto mentre scattava: spalanca gli occhi, e sopra la testa compare "?!".
func startle() -> void:
	if _startle_mark == null:
		_startle_mark = Sprite2D.new()
		_startle_mark.texture = STARTLE_TEXTURE
		add_child(_startle_mark)
	var was_startled := is_startled()
	_startled_s = 0.0
	if not was_startled:
		eyes.texture = art(_eyes_look, WIDE_EYES)
	_show_startle()


func is_startled() -> bool:
	return _startled_s < STARTLE_S


func startle_mark() -> Sprite2D:
	return _startle_mark


func _show_startle() -> void:
	_startle_mark.visible = is_startled()
	if not is_startled():
		eyes.texture = art(_eyes_look, "occhi")
		return
	var left := STARTLE_S - _startled_s
	var top := -(body.texture.get_height() + STARTLE_TEXTURE.get_height()) / 2.0 - 1.0
	if marked:
		top -= mark.texture.get_height()
	if gentle:
		_startle_mark.modulate.a = minf(1.0, minf(_startled_s, left) / GENTLE_STARTLE_FADE_S)
	else:
		_startle_mark.modulate.a = minf(1.0, left / STARTLE_OUT_S)
		top += roundf(STARTLE_JUMP_PX * (1.0 - minf(1.0, _startled_s / STARTLE_IN_S)))
	_startle_mark.position = Vector2(0, top)


## Fa svanire il lampo del colpo. Va chiamato prima di animate().
func recover(delta: float) -> void:
	if is_startled():
		_startled_s += delta
		_show_startle()
	if _stamp > 0.0:
		_stamp = maxf(0.0, _stamp - delta / STAMP_S)
		mark.modulate.a = 1.0 - _stamp if gentle else 1.0
		mark.scale = Vector2.ONE * (1.0 if gentle else lerpf(1.0, STAMP_SCALE, _stamp * _stamp))
	_flash = maxf(0.0, _flash - delta / FLASH_S)
	body.modulate = Color.WHITE if gentle else Color.WHITE.lerp(FLASH_COLOR, _flash)


## Si spegne poco a poco dopo la morte, o se è un boss muore a modo suo. Vero quando non si vede più.
func fade(delta: float) -> bool:
	if is_lying():
		return _lie(delta)
	if kind == Veil.SINGER:
		_parted_s += delta
		recover(delta)
		mark.visible = false
		_wax.part(_parted_s)
		return _parted_s >= VeilView.PART_S
	if BossDeath.has(look):
		return _die(delta)
	modulate.a = maxf(0.0, modulate.a - delta / DEATH_S)
	recover(delta)
	return modulate.a == 0.0


func _lie(delta: float) -> bool:
	_lying_s += delta
	recover(delta)
	if is_veiled():
		# Sotto non c'è più nessuno, e il velo cade da solo.
		if _lying_s >= 0.0:
			_wax.pose("%s_cade" % WaxView.SHAPES[kind], mini(int(_lying_s * WaxView.FPS), WaxView.EMPTIES - 1))
			eyes.visible = false
			mark.visible = false
		modulate.a = 1.0 - smoothstep(0.7, 1.0, _lying_s / WaxView.LIES_S)
		return _lying_s >= WaxView.LIES_S
	var share := clampf(_lying_s / LIE_S, 0.0, 1.0)
	eyes.scale.y = 1.0 - share
	body.position.y = roundf(RISE_PX * share)
	eyes.position.y = body.position.y
	modulate.a = 1.0 - smoothstep(0.5, 1.0, share)
	return share == 1.0


## Balla: `turns` sono i giri di ballo già fatti. Va chiamato dopo animate().
func dance(turns: float) -> void:
	if _dance == null:
		_dance = BossDance.new()
		add_child(_dance)
		_dance.setup(self)
	_dance.show_at(turns, self)


## Dove sta adesso il centro di chi balla.
func dance_centre() -> Vector2:
	return position + (_dance.offset(body.flip_h) if _dance != null else Vector2.ZERO)


func is_dancing() -> bool:
	return _dance != null


## Torna il disegno di sempre.
func stop_dancing() -> void:
	if _dance != null:
		_dance.leave(self)
		_dance.queue_free()
		_dance = null


## Canta, a tanti battiti dall'inizio del brano. Va chiamato una volta sola dopo ogni animate(). Chi è sorpreso si ferma.
func sing(beats: float) -> void:
	var is_still := is_startled()
	_hold_mug(Singer.Pose.LOW if is_still else Singer.pose_at(beats))
	if not is_still:
		var sway := Singer.sway_at(beats)
		body.position += sway
		eyes.position += sway


## Il canto è finito, e il faro è loro: il boccale resta in alto.
func toast() -> void:
	_hold_mug(Singer.Pose.HIGH)


func _hold_mug(pose: Singer.Pose) -> void:
	if _singer == null:
		_singer = Singer.new()
		body.add_child(_singer)
	_singer.show_pose(pose, self)


## Per quanto ancora lo si guarda morire, in secondi: 0 per chi sfuma e basta.
func death_left_s() -> float:
	if kind == Veil.SINGER:
		return maxf(0.0, VeilView.FALLEN_S - _parted_s)
	if not BossDeath.has(look):
		return 0.0
	return BossDeath.DURATIONS[look] if _death == null else _death.left_s()


func _die(delta: float) -> bool:
	if _death == null:
		_death = BossDeath.new()
		stop_dancing()
		_death.setup(self)
		add_child(_death)
		if _is_unseen:
			_death.hide_body()
		for part: Sprite2D in [body, eyes, mark, _startle_mark, _scratches]:
			if part != null:
				part.visible = false
		_startled_s = INF
	recover(delta)
	return _death.advance(delta, body.modulate)


## Le mani stanno ai piedi. Se anche una sola finisse al buio, escono tutte davanti al nemico, dalla parte
## del faro: così si vedono sempre tutte, da qualunque lato arrivi. Quando l'hanno preso era alla luce, che
## quindi arrivava almeno fino a lui: più vicino al faro di così non vanno.
func _place_hands(lit_px: float) -> void:
	var now := Vector3(position.x, position.y, lit_px)
	if now == _placed_for:
		return
	_placed_for = now
	# Il Relitto si tiene per la prua.
	var held := front().length()
	lit_px = maxf(lit_px, held - BODY_MATERIAL.get_shader_parameter("edge_px"))
	var half := _hands[0].get_rect().size / 2.0
	var fits := true
	for place in _hand_places:
		fits = fits and Effects.reach(position + place, half) <= lit_px
	for i in _hands.size():
		var hand := _hands[i]
		hand.position = _hand_places[i]
		if not fits:
			var way := Vector2.from_angle(position.angle() + (i - (_hands.size() - 1) / 2.0)
					* (HANDS_AT_PROW if kind == Wreck.SHIP else HANDS_APART))
			hand.position = way * minf(held, Effects.farthest(way, half, lit_px)) - position
		# Piegate verso il centro del corpo.
		hand.flip_h = hand.position.x > 0.0


## Crea le mani, piegate verso il centro del corpo, e segna il loro posto ai piedi.
func _add_hands() -> void:
	var width := body.texture.get_width() / float(body.hframes)
	for side: float in ([-1.0, 1.0] if width <= WIDE_PX else [-1.0, -0.35, 0.35, 1.0]):
		var hand := Sprite2D.new()
		hand.texture = HANDS_TEXTURE
		hand.hframes = HAND_FRAMES
		hand.material = HANDS_MATERIAL
		hand.z_index = mark.z_index
		add_child(hand)
		_hands.append(hand)
		_hand_places.append(Vector2(side * (width / 2.0 + HAND_OUT_PX),
				(body.texture.get_height() - hand.texture.get_height()) / 2.0 + 3.0))
