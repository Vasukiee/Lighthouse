class_name LampHabit
extends RefCounted
## Come il ragionato sceglie la luce dove si paga, e quanto olio tiene da parte per quella dei round dopo. Vede solo ciò
## che vede un giocatore: salute, prezzi, olio, e quanto hanno reso i nemici dell'ultimo round.

const LETTERS := {"s": &"stretta", "m": &"media", "l": &"larga"}
## Sotto la prima parte di salute accende una luce in più, sopra la seconda gli basta quella dell'eroe.
const HURT := 0.5
const WHOLE := 0.85
## Fino a questo round, con il faro intero, risparmia sulla luce se i soldi non basteranno fino in fondo.
const SAVES_UNTIL := 4
## Una luce che costa più di questa parte dell'olio è troppo, una che costa meno di quest'altra è regalata.
const TOO_MUCH := 0.6
const GIFT := 0.15
## La parte di ciò che mancherà che mette da parte davvero, e la salute che immagina di avere più avanti.
const KEEPS := 0.7
const HEALTH_LATER := 0.8
const FIRST_GUESS := 12

## "" decide round per round. Altrimenti una lettera per round (s, m, l), l'ultima vale per tutti i dopo, e con un +
## alla fine mette anche da parte l'olio che servirà.
var plan := ""
## Vero se vuole la Larga accesa all'ultimo round.
var ends_wide := false
var mode := &""
## Olio da non toccare: in preparazione, dalla Riserva in preparazione, e mentre si combatte.
var kept := 0
var kept_from_reserve := 0
var kept_in_fight := 0

var _round := 0
var _gain := FIRST_GUESS
## Quanto ne sarebbe rimasto se i nemici non avessero reso niente.
var _left := -1


## Una volta per round, prima di comprare.
func decide(s: RunState) -> void:
	if _round == s.round:
		return
	_round = s.round
	if _left >= 0:
		_gain = maxi(0, s.oil - _left - _end_of_round(s))
	mode = _planned(s, s.round) if plan != "" else _by_need(s)
	while OilLamp.price(s, mode, s.round) > s.oil:
		mode = Db.LIGHT_MODES[Db.LIGHT_MODES.find(mode) - 1]
	var now := OilLamp.price(s, mode, s.round)
	kept_from_reserve = now
	kept = now
	kept_in_fight = 0
	if plan == "" or plan.ends_with("+"):
		var share := KEEPS if plan == "" and not ends_wide else 1.0
		kept += roundi(share * _missing(s, 0))
		kept_in_fight = roundi(share * _missing(s, _gain))


## Vero se può spendere tanto senza toccare ciò che tiene da parte.
func allows(s: RunState, id: StringName) -> bool:
	var held := kept_in_fight
	if s.phase == &"prep":
		held = kept_from_reserve if id == &"riserva" else kept
	elif id == &"riserva":
		held = 0
	return s.upgrade_cost(id) <= s.oil - held


## Finita la preparazione, e poi dopo ogni acquisto in combattimento.
func note_ignite(s: RunState) -> void:
	_left = s.oil - OilLamp.price(s, mode, s.round)


func note_purchase(cost: int) -> void:
	_left -= cost


func _planned(s: RunState, number: int) -> StringName:
	var letters := plan.trim_suffix("+")
	return LETTERS[letters[mini(number, letters.length()) - 1]] if letters != "" else s.light_mode


func _by_need(s: RunState) -> StringName:
	var health := s.hp / s.max_hp()
	var tier := _tier(s, s.round, health)
	while tier < 2 and OilLamp.price(s, Db.LIGHT_MODES[tier + 1], s.round) <= s.oil * GIFT:
		tier += 1
	if RoundGen.is_boss_round(s.round) or health < HURT:
		return Db.LIGHT_MODES[tier]
	if s.round <= SAVES_UNTIL and health > WHOLE and roundi(KEEPS * _missing(s, 0)) > s.oil:
		tier = 0
	while tier > 0 and OilLamp.price(s, Db.LIGHT_MODES[tier], s.round) > s.oil * TOO_MUCH:
		tier -= 1
	return Db.LIGHT_MODES[tier]


## 0 stretta, 1 media, 2 larga: quella che vorrebbe, se i soldi bastassero.
func _tier(s: RunState, number: int, health: float) -> int:
	if ends_wide and number == s.total_rounds():
		return 2
	var hero := s.hero_in(number)
	# Il Cerusico colpisce anche lontano: con la sola Stretta non fa in tempo.
	var own := 1 if hero == &"cerusico" else _light_for(hero)
	var all := own
	for other in s.char_order:
		all = maxi(all, _light_for(other))
	if health < HURT:
		return mini(2, all + 1)
	return all if RoundGen.is_boss_round(number) or health <= WHOLE else own


## La luce più stretta che accende la fascia di un eroe, sapendo che il Centro si accontenta della più vicina.
static func _light_for(hero: StringName) -> int:
	return 1 if Db.character(hero).fascia == &"bordo" else 0


## Il massimo che mancherà da qui alla fine, oltre a ciò che arriverà. `coming` è ciò che i nemici di adesso devono
## ancora rendere.
func _missing(s: RunState, coming: int) -> int:
	var need := coming
	var most := 0
	for number in range(s.round + 1, s.total_rounds() + 1):
		var next: StringName = _planned(s, number) if plan != "" else Db.LIGHT_MODES[_tier(s, number, HEALTH_LATER)]
		need += OilLamp.price(s, next, number) - _end_of_round(s) - _gain
		most = maxi(most, need)
	return most


static func _end_of_round(s: RunState) -> int:
	return Db.rules().olio.fine_round + Db.upgrade(&"riserva").olio * s.upgrades[&"riserva"]
