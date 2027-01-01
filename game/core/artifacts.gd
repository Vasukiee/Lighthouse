class_name Artifacts
extends RefCounted
## Gli artefatti: quali porta il mare, e cosa fa in combattimento quello che si ha. Se è già stato usato, e
## per quanto agisce ancora, lo tiene Combat.

## Le passive che agiscono su chi entra e possono rifarlo. Il Marchio resta fino alla morte e il Rattoppo non
## riguarda i nemici: non si ripetono.
const REPEATABLE: Array[StringName] = [&"mani", &"risacca", &"rete"]


## Mette in `s.offered_artifacts` le proposte del round, o nessuna se non è uno di quelli giusti o se la notte non
## ne ha. Mai quello che si ha, né uno che non servirebbe; quelli già proposti tornano solo se i nuovi non bastano.
static func offer(s: RunState) -> void:
	var rules: Dictionary = Db.rules().artefatti
	s.offered_artifacts.clear()
	if s.round not in rules.ai_round or Nights.rule(s.night, &"niente_artefatti"):
		return
	# Un generatore suo: nemici, boss e carte dello stesso seme non cambiano.
	var rng := s.rng("artifacts")
	var fresh: Array[StringName] = []
	var seen: Array[StringName] = []
	for id in Db.ids(&"artefatti"):
		if id != s.artifact and not _is_out_of_place(s, id) and Maps.may_offer(s.unlocked, s.night, id):
			(seen if id in s.seen_artifacts else fresh).append(id)
	s.offered_artifacts = (RunState.shuffled(fresh, rng) + RunState.shuffled(seen, rng)).slice(0, rules.proposte)


## Che cosa riceve chi non ha nessun artefatto se li lascia tutti: {loot, amount}, salute o, a faro pieno, olio. Vuoto per chi
## ne ha uno, e senza proposte. Lo stesso fa `leave_arts()` in `veloce/lampo.cpp`.
static func left_gift(s: RunState) -> Dictionary:
	if s.artifact != &"" or s.offered_artifacts.is_empty():
		return {}
	var rules: Dictionary = Db.rules().artefatti
	var number: int = rules.ai_round.find(s.round)
	return {loot = &"olio", amount = rules.lascia.olio[number]} if s.is_full() else {loot = &"salute", amount = rules.lascia.salute[number]}


## Prende una delle proposte al posto di quello che si ha, o con &"" le lascia tutte: chi non ne ha riceve left_gift(). Falso,
## senza effetti, se non c'è niente da scegliere o `id` non è tra quelle.
static func take(s: RunState, id: StringName) -> bool:
	if s.offered_artifacts.is_empty() or (id != &"" and id not in s.offered_artifacts):
		return false
	var gift := left_gift(s) if id == &"" else {}
	for offered in s.offered_artifacts:
		if offered not in s.seen_artifacts:
			s.seen_artifacts.append(offered)
	s.offered_artifacts.clear()
	if id != &"":
		s.artifact = id
	match gift.get("loot", &""):
		&"salute":
			s.hp = minf(s.max_hp(), s.hp + gift.amount)
		&"olio":
			s.oil += gift.amount
	return true


## Vero se da qui in poi un artefatto non farebbe nulla: la Conchiglia se nessuno di chi aiuta ha una passiva che si
## ripete, la Lanterna se fuori dalle fasce di chi combatterà non c'è mai luce.
static func _is_out_of_place(s: RunState, id: StringName) -> bool:
	match id:
		&"conchiglia":
			return not s.supports().any(func(hero: StringName) -> bool:
				return is_repeatable(hero) and Nights.can_light(s.night, Db.character(hero).fascia))
		&"lanterna_rossa":
			return not s.heroes_left().any(func(hero: StringName) -> bool:
				return Bands.ALL.any(func(band: StringName) -> bool:
					return Nights.can_light(s.night, band) and band not in Abilities.home_bands(s, hero)))
	return false


## Vero se usato adesso l'artefatto cambierebbe qualcosa.
static func would_work(c: Combat) -> bool:
	if c.state.artifact == &"catrame":
		return c.state.hp < c.state.max_hp() - Combat.EPSILON
	return not touched(c).is_empty()


## I nemici per cui usato adesso l'artefatto cambierebbe qualcosa. Il Catrame riguarda solo il faro.
static func touched(c: Combat) -> Array[Enemy]:
	var found := _in_reach(c)
	return found if c.wreck == null else found.filter(func(e: Enemy) -> bool: return not c.is_untouchable(e))


static func _in_reach(c: Combat) -> Array[Enemy]:
	var s := c.state
	match s.artifact:
		&"campana":
			return c.enemies.filter(func(e: Enemy) -> bool: return c.band_of(e) == &"cuore")
		&"razzo":
			return c.enemies.filter(func(e: Enemy) -> bool:
				var reach: float = c.light + c.attacks.beyond_light_m() + Db.artifact(&"razzo").oltre_luce_m
				return e.r > c.light and e.r <= reach and not c.attacks.can_hit(e))
		&"ampolla":
			return c.enemies.filter(func(e: Enemy) -> bool: return e.r > c.light and e.r <= Db.artifact(&"ampolla").raggio_m)
		&"cassa_di_sale":
			return c.enemies.filter(c.can_slow)
		&"lanterna_rossa":
			var home := Abilities.home_bands(s, s.active())
			return c.enemies.filter(func(e: Enemy) -> bool: return c.band_of(e) != &"" and c.band_of(e) not in home)
		&"conchiglia":
			var bands := repeatable_bands(s)
			return c.enemies.filter(func(e: Enemy) -> bool: return c.band_of(e) in bands and c.band_of(e) in e.bands_entered)
	return []


## Perché adesso non cambierebbe nulla: la chiave del testo che lo dice.
static func why_not(c: Combat) -> String:
	var id := c.state.artifact
	var is_bright: bool = id == &"ampolla" and c.light >= Db.artifact(id).raggio_m - Combat.EPSILON
	return "artefatti.%s.inutile%s" % [id, ".larga" if is_bright else ""]


## Quanto manca alla fine dell'effetto, da 1 a 0. Sempre 0 per quelli che non durano.
static func time_left(c: Combat) -> float:
	if c.artifact_ticks == 0:
		return 0.0
	return c.artifact_ticks * Combat.TICK / Db.artifact(c.state.artifact).durata_s


## Fa ciò che succede subito. Quanto dura il resto lo dice Combat, che lo applica.
static func apply(c: Combat) -> void:
	match c.state.artifact:
		&"campana":
			var data := Db.artifact(&"campana")
			for e in c.enemies:
				if c.band_of(e) == &"cuore":
					c.push(e, data.spinta_boss_m if e.is_boss else data.spinta_m)
		&"catrame":
			c.state.hp = minf(c.state.max_hp(), c.state.hp + Db.artifact(&"catrame").salute)
		&"conchiglia":
			# Dimenticata la fascia, la passiva agisce come la prima volta: al prossimo passo su chi ci si trova.
			for e in c.enemies:
				if e.r <= c.light and not c.is_shaded(e):
					e.was_pushed = false
					for band in repeatable_bands(c.state):
						e.bands_entered.erase(band)


## Le fasce in cui una passiva di supporto può agire di nuovo.
static func repeatable_bands(s: RunState) -> Array[StringName]:
	var result: Array[StringName] = []
	for id in s.supports():
		if Abilities.is_passive_on(s, id) and is_repeatable(id):
			result.append(Db.character(id).fascia)
	return result


## Vero se la passiva di questo personaggio può agire di nuovo su chi è già entrato.
static func is_repeatable(hero: StringName) -> bool:
	return Db.character(hero).passiva.id in REPEATABLE
