class_name Nemeses
extends RefCounted
## Quando arriva una Nemesi, chi è già comparsa e chi è stata battuta. Il duello è in Duel.
## Nel profilo, sotto `nemesi` (`profile` è il risultato di SaveStore.profile()):
##   met      le Nemesi comparse almeno una volta: finché è vuoto niente deve dire che esistono
##   beaten   quelle battute almeno una volta
##   rematch  quelle che hanno vinto, e non sono ancora state battute dopo
##   bosses   i boss normali incontrati dall'ultima Nemesi comparsa: ognuno alza la probabilità
##   counted  l'ultimo round contato in `bosses`, {seed, round}, o {}
##   theme    il tema dell'ultimo duello, {seed, number}, o {}: due duelli di fila non hanno lo stesso
##   read     Nemesi → quanto se ne sapeva all'ultima apertura del bestiario, vedi level()
##   looks    gli eroi che portano l'aspetto nuovo
## Nella partita, in RunState.nemeses, vedi empty_run(). Le notti e chi gioca senza salvare non ne hanno.


## I temi musicali dei duelli.
const THEMES := 3
## Quanto si sa di una Nemesi: niente, com'è fatta, la sua storia, e a campagna finita anche il resto.
const UNKNOWN := 0
const MET := 1
const BEATEN := 2
const WHOLE := 3


## Ciò che ne sa una partita in cui non possono arrivare:
##   rolls          i numeri estratti all'inizio, uno per blocco: sotto la probabilità di quel momento, arriva
##   bosses, rematch, beaten   copiati dal profilo quando comincia
##   round          il round in cui è arrivata, 0 finché non succede. In una partita ne arriva al massimo una
##   artifact_used  vero se in quel round l'artefatto si era già usato prima del duello
##   tally, outcome   ciò che di quel round non si è potuto scrivere nel profilo, vedi record_unwritten(): il conto dei
##                  nemici, vedi Combat.tally, e com'è finito il duello, won o lost
static func empty_run() -> Dictionary:
	return {rolls = [], bosses = 0, rematch = [] as Array[StringName], beaten = [] as Array[StringName], round = 0,
		artifact_used = false, tally = {}, outcome = &""}


## Da chiamare quando comincia una partita libera che si salva.
static func prepare(s: RunState, profile: Dictionary) -> void:
	# Un generatore suo: nemici, boss, carte e artefatti dello stesso seme non cambiano.
	var rng := s.rng("nemesis")
	for i in Nights.places(0):
		s.nemeses.rolls.append(rng.randf())
	for field: String in ["bosses", "rematch", "beaten"]:
		s.nemeses[field] = RunState._copy(profile.nemesi[field])


## Quanto è probabile adesso che una Nemesi prenda il posto del boss, da 0 a 1.
static func chance(s: RunState, id: StringName) -> float:
	var rules := Db.duel_rules()
	var result: float = rules.probabilita + rules.aumento * s.nemeses.bosses
	return maxf(result, rules.rivincita) if id in s.nemeses.rematch else result


## Decide se in questo round arriva la Nemesi di chi combatte. Si chiama ad "Accendi", e la risposta si salva: rifacendo
## il round resta quella anche se le probabilità sono cambiate.
static func decide(s: RunState) -> void:
	if s.nemeses.rolls.is_empty() or s.nemeses.round != 0 or not RoundGen.is_boss_round(s.round):
		return
	var id := Db.nemesis_of(s.active())
	@warning_ignore("integer_division")
	var roll: float = s.nemeses.rolls[s.round / Db.rules().partita.round_per_blocco - 1]
	if id != &"" and roll < chance(s, id):
		s.nemeses.round = s.round


## Vero se in questo round al posto del boss c'è una Nemesi.
static func is_coming(s: RunState) -> bool:
	return s.nemeses.round == s.round


## Segna che si sono aperti i suoi occhi: da qui la probabilità torna quella di partenza. Vero se il profilo è cambiato.
static func record_meeting(profile: Dictionary, id: StringName) -> bool:
	var known: Dictionary = profile.nemesi
	if id in known.met and known.bosses == 0:
		return false
	_add(known.met, id)
	known.bosses = 0
	return true


## Segna com'è finito un duello. Rifacendolo può finire in un altro modo: vale l'ultimo, ma battuta resta battuta.
static func record_end(profile: Dictionary, id: StringName, won: bool) -> void:
	record_meeting(profile, id)
	if won:
		_add(profile.nemesi.beaten, id)
		profile.nemesi.rematch.erase(id)
	else:
		_add(profile.nemesi.rematch, id)


static func has_unwritten(s: RunState) -> bool:
	return not s.nemeses.tally.is_empty() or s.nemeses.outcome != &""


## Porta nel profilo ciò che una scrittura fallita ha lasciato nella partita. Va fatto prima di annotare altro. Se il
## bestiario ha già contato un round più avanti c'è già tutto: si sta rifacendo quel round, e non si ripete.
static func record_unwritten(profile: Dictionary, s: RunState) -> void:
	var counted: Dictionary = profile[Bestiary.mark(RunState.Kind.FREE)]
	if not has_unwritten(s) or (counted.get("seed") == s.seed and counted.round > s.nemeses.round):
		return
	Bestiary.record(profile, s.nemeses.tally, s.seed, s.nemeses.round)
	if s.nemeses.outcome != &"":
		record_end(profile, Db.nemesis_of(s.hero_in(s.nemeses.round)), s.nemeses.outcome == &"won")


## Il tema del duello di una partita: sempre lo stesso se la si riprende, mai quello del duello di prima.
@warning_ignore("shadowed_global_identifier")
static func theme(profile: Dictionary, seed: int) -> int:
	var last: Dictionary = profile.nemesi.theme
	if last.get("seed") == seed:
		return last.number
	var choices := range(1, THEMES + 1).filter(func(number: int) -> bool: return number != last.get("number"))
	return choices[posmod(hash([seed, "theme"]), choices.size())]


## Segna il tema di questa partita. Vero se il profilo è cambiato.
@warning_ignore("shadowed_global_identifier")
static func record_theme(profile: Dictionary, seed: int) -> bool:
	var mark := {seed = seed, number = theme(profile, seed)}
	if profile.nemesi.theme == mark:
		return false
	profile.nemesi.theme = mark
	return true


## Quanto si sa di una Nemesi, da UNKNOWN a WHOLE.
static func level(profile: Dictionary, id: StringName) -> int:
	if id not in profile.nemesi.met:
		return UNKNOWN
	if id not in profile.nemesi.beaten:
		return MET
	return WHOLE if Campaign.is_won(profile, Nights.total()) else BEATEN


## Vero se ne si sa più dell'ultima volta che si è aperto il bestiario.
static func is_new(profile: Dictionary, id: StringName) -> bool:
	return level(profile, id) > profile.nemesi.read.get(id, UNKNOWN)


## Segna come lette tutte le voci. Vero se qualcosa è cambiato.
static func mark_read(profile: Dictionary) -> bool:
	var fresh: Array[StringName] = Db.nemesis_ids().filter(func(id: StringName) -> bool: return is_new(profile, id))
	for id in fresh:
		profile.nemesi.read[id] = level(profile, id)
	return not fresh.is_empty()


## Vero se un eroe può portare l'aspetto nuovo: la sua Nemesi è stata battuta.
static func has_look(profile: Dictionary, hero: StringName) -> bool:
	return Db.nemesis_of(hero) in profile.nemesi.beaten


## Mette o toglie l'aspetto nuovo a un eroe. Falso, senza effetti, se non l'ha.
static func wear(profile: Dictionary, hero: StringName, on: bool) -> bool:
	if not has_look(profile, hero):
		return false
	profile.nemesi.looks.erase(hero)
	if on:
		profile.nemesi.looks.append(hero)
	return true


## Conta un boss normale, una volta sola anche se il round si rifà.
@warning_ignore("shadowed_global_identifier")
static func record_boss(profile: Dictionary, seed: int, round: int) -> void:
	var mark := {seed = seed, round = round}
	if profile.nemesi.counted != mark:
		profile.nemesi.counted = mark
		profile.nemesi.bosses += 1


## La parte valida di un profilo letto dal disco.
static func read(data: Dictionary) -> Dictionary:
	var saved: Variant = data.get("nemesi")
	if not saved is Dictionary:
		saved = {}
	var bosses: Variant = saved.get("bosses")
	var counted: Variant = saved.get("counted")
	var theme_mark: Variant = saved.get("theme")
	var levels: Variant = saved.get("read")
	var known_levels := {}
	for id in Db.nemesis_ids():
		if levels is Dictionary and levels.get(id) is int:
			known_levels[id] = clampi(levels[id], UNKNOWN, WHOLE)
	var looks: Variant = saved.get("looks")
	var beaten := _known(saved.get("beaten"))
	return {
		theme = theme_mark if theme_mark is Dictionary and theme_mark.size() == 2 and theme_mark.get("seed") is int \
				and theme_mark.get("number") is int and theme_mark.number in range(1, THEMES + 1) else {},
		read = known_levels,
		looks = Db.ids(&"personaggi").filter(func(hero: StringName) -> bool:
			return looks is Array and looks.any(func(value: Variant) -> bool: return is_same(value, hero)) \
					and Db.nemesis_of(hero) in beaten),
		met = _known(saved.get("met")), beaten = beaten, rematch = _known(saved.get("rematch")),
		bosses = bosses if bosses is int and bosses >= 0 else 0,
		counted = counted if counted is Dictionary and counted.size() == 2 and counted.get("seed") is int \
				and counted.get("round") is int else {},
	}


## Vero se una partita letta dal disco può avere questi valori. `data.round` è già controllato.
static func is_possible(data: Dictionary) -> bool:
	var n: Dictionary = data.nemeses
	return (n.rolls.is_empty() or (data.night == 0 and n.rolls.size() == Nights.places(0))) \
			and n.rolls.all(func(roll: Variant) -> bool: return roll is float and roll >= 0.0 and roll <= 1.0) \
			and n.bosses >= 0 and _known(n.rematch).size() == n.rematch.size() and _known(n.beaten).size() == n.beaten.size() \
			and n.round >= 0 and n.round <= data.round and (n.round == 0 or data.night == 0) \
			and (n.round != data.round or data.phase in [&"combat", &"won", &"lost"]) \
			and Bestiary.is_tally(n.tally) and (n.tally.is_empty() or n.round > 0) \
			and (n.outcome == &"" or (n.outcome in [&"won", &"lost"] and n.round > 0 and n.round < data.round))


## Vero se il duello di una partita letta dal disco può esserci. `active` è chi combatte.
static func is_duel_possible(data: Dictionary, active: StringName) -> bool:
	return data.duel == &"" or (data.phase == &"combat" and data.nemeses.round == data.round and active != &"" \
			and data.duel == Db.nemesis_of(active))


## Gli id di Nemesi che ci sono in `saved`, ognuno una volta.
static func _known(saved: Variant) -> Array[StringName]:
	return Db.nemesis_ids().filter(func(id: StringName) -> bool:
		return saved is Array and saved.any(func(value: Variant) -> bool: return is_same(value, id)))


static func _add(ids: Array[StringName], id: StringName) -> void:
	if id not in ids:
		ids.append(id)
