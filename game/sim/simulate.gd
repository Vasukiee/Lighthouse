extends SceneTree
## Gioca partite senza schermo e scrive una riga JSON per ognuna. Lo lancia tools/sim.sh.
## Uso: godot --headless --path game -s sim/simulate.gd -- --mode=MODO [opzioni]
##   --mode=reasoned|attentive|random|saving|cards|defeats|idle   idle non tocca niente
##   --mode=first:ID           il ragionato che compra sempre per primo quel potenziamento del faro
##   --mode=random:PARTE       il ragionato che sceglie a caso solo tower, hero, light o cards
##   --mode=never:ID           il ragionato che non compra mai quel potenziamento dell'eroe
##   --mode=hero_first:ID      il ragionato che compra sempre per primo quel potenziamento dell'eroe
##   --heroes=ID,ID,...        gli eroi tra cui si formano le squadre, tutti se manca
##   --night=N                 la notte N della campagna, con le sue regole e tutte le sue squadre. Non va con
##                             --heroes né con defeats. Le squadre si alternano e ogni partita ha un seme suo
##                             Una mappa si gioca allo stesso modo, con il suo numero: 101 la prima, vedi Maps
##   --waves=COME              dove si sceglie tra due ondate: light, heavy, early:N (pesante fino al round N), sizes (guarda
##                             quanti sono e basta), reads (guarda anche chi sono), six o bosses (le sfide), random.
##                             Se manca ognuno fa a modo suo
##   --ships=COME              dove ci sono le navi: none, big (quella con più lune), small, early:N (big fino al round N), cap:N
##                             (big finché i Rematori in attesa non passano N), plain (decide ogni volta, senza guardare chi
##                             combatte per ultimo). Se manca guarda anche quello. Chi sceglie a caso ne apre una a caso
##   --lights=COME             dove la luce si paga: adaptive (decide round per round, è ciò che fa se manca), wide (lo
##                             stesso, ma con la Larga all'ultimo), o una lettera per round (s, m, l): l'ultima vale per
##                             tutti i dopo, e con un + alla fine mette da parte l'olio che servirà
##   --reserve=N               quanti livelli di Riserva compra per primi il ragionato dove la luce si paga, 3 se manca
##   --lent=no                 la mappa non presta il suo artefatto
##   --unlocked=ID,ID,...      i premi delle mappe già vinti, per la partita libera
##   --relitto                 nella partita libera può arrivare anche il Relitto: senza, le partite sono quelle di prima
##   --nenia                   lo stesso per la Nenia. Con --nenia=campo l'attento pulisce il campo invece di puntare lei
##   --occhi=N                 nella partita libera, quanti occhi del mare riconoscono la squadra: 0 se manca, vedi SeaMood
##   --refuse=ID               la carta che il ragionato prende solo se non c'è altro
##   --prefer=ID               la carta che il ragionato prende appena c'è
##   --teams=N,N,...           non gioca: di ognuna di queste notti scrive numero, squadre e round
##   --from=A --to=B           partite da A a B-1. Ogni 36 una terna di eroi: i suoi 6 ordini per i 6 dei boss, 18 con il Relitto,
##                             24 con la Nenia, 48 con tutti e due.
##                             Finite le terne si ricomincia con altri semi
##   --first-seed=K            il seme della prima partita. Le terne usano tutte gli stessi, casella per casella:
##                             così cambiando un eroe le partite restano appaiate
##   --runs=n,n,...            solo per defeats: i numeri delle partite perse dal ragionato
##   --artifact=none|ID        li lascia sempre tutti, con ciò che riceve chi non ne ha, o sempre quello dalla prima offerta:
##                             per confrontarli
##   --set=PERCORSO=VALORE     cambia un valore dei dati, scritto in JSON

const VARIANTS := 60
const KILL_WINDOW_S := 10.0
## Ogni quanti passi di combattimento si prova a comprare: 2 secondi di gioco.
const SHOP_TICKS := 40
const NO_ARTIFACT := "none"

## Vuoto se l'artefatto lo sceglie chi gioca. Altrimenti NO_ARTIFACT, o quello che si ha dalla prima offerta.
static var artifact_choice := ""
## Gli eroi tra cui si formano le squadre.
static var heroes: Array[StringName] = Db.ids(&"personaggi")
## La notte della campagna che si gioca, 0 per la partita libera. La cambia choose_night().
static var night := 0
## Come si sceglie tra due ondate, "" se decide chi gioca. Vedi BotReasoned.wave_habit.
static var waves := ""
## Come si sceglie tra le navi, "" se decide chi gioca. Vedi BotReasoned.ship_habit.
static var ships := ""
## Come si sceglie la luce dove si paga, "" se decide chi gioca. Vedi LampHabit.
static var lights := ""
static var reserve := 3
## Falso se la mappa non presta il suo artefatto.
static var lends := true
## I premi delle mappe già vinti.
static var unlocked: Array[StringName] = []
## Quanti occhi del mare riconoscono la squadra, nella partita libera.
static var sea_eyes := 0
## La carta che il ragionato lascia, &"" se nessuna.
static var refused := &""
## Quella che prende sempre.
static var preferred := &""
## Gli ordini in cui arrivano i boss nella partita libera.
static var boss_orders := RunState.boss_orders(Db.first_bosses())
## Chi si aggiunge ai boss di sempre, vedi adds_boss().
static var late_bosses: Array[StringName] = []


func _initialize() -> void:
	var options := {"lights": "", "reserve": "3", "lent": "", "waves": "", "ships": "", "unlocked": "", "occhi": "0", "refuse": "", "prefer": "", "mode": "reasoned", "from": "0", "to": "0", "first-seed": "1", "runs": "", "artifact": "", "heroes": "", "night": "", "teams": ""}
	var given: Array[String] = []
	var changes: Array[PackedStringArray] = []
	for arg in OS.get_cmdline_user_args():
		if adds_boss(arg):
			continue
		var parts := arg.trim_prefix("--").split("=", true, 1)
		if parts.size() != 2 or (parts[0] != "set" and parts[0] not in options):
			push_error("opzione sconosciuta: " + arg)
			return
		if parts[0] == "set":
			changes.append(parts[1].split("=", true, 1))
		else:
			options[parts[0]] = parts[1]
			given.append(parts[0])
	for change in changes:
		Db.override(change[0], JSON.parse_string(change[1]) if change.size() == 2 else null)
	var problems := Db.validate()
	if not problems.is_empty():
		push_error("dati non validi: " + "; ".join(problems))
		return
	if not is_mode(options.mode):
		push_error("modo sconosciuto: " + options.mode)
		return
	if options.artifact not in ["", NO_ARTIFACT] and StringName(options.artifact) not in Db.ids(&"artefatti"):
		push_error("artefatto sconosciuto: " + options.artifact)
		return
	artifact_choice = options.artifact
	if options.waves != "" and not is_wave_habit(options.waves):
		push_error("scelta delle ondate sconosciuta: " + options.waves)
		return
	waves = options.waves
	if options.ships != "" and not is_ship_habit(options.ships):
		push_error("scelta delle navi sconosciuta: " + options.ships)
		return
	ships = options.ships
	if options.lights not in ["", "adaptive", "wide"] and options.lights.trim_suffix("+").lstrip("sml") != "":
		push_error("scelta della luce sconosciuta: " + options.lights)
		return
	lights = options.lights
	reserve = options.reserve.to_int()
	lends = options.lent != "no"
	for id: String in options.unlocked.split(",", false):
		if StringName(id) not in Maps.prizes():
			push_error("premio sconosciuto: " + id)
			return
		unlocked.append(StringName(id))
	for id: String in [options.refuse, options.prefer]:
		if id != "" and StringName(id) not in Db.ids(&"carte"):
			push_error("carta sconosciuta: " + id)
			return
	if not options.occhi.is_valid_int() or options.occhi.to_int() not in range(Db.rules().mare.occhi_max + 1):
		push_error("occhi sbagliati: " + options.occhi)
		return
	sea_eyes = options.occhi.to_int()
	refused = options.refuse
	preferred = options.prefer
	if options.heroes != "" and not choose_heroes(options.heroes.split(",")):
		push_error("eroi sbagliati: " + options.heroes)
		return
	for number: String in options.teams.split(",", false):
		if not _choose_written_night(number):
			return
		print("%d %d %d" % [night, teams().size(), Nights.rounds(night)])
	if "teams" in given:
		return
	if "night" in given:
		if "heroes" in given or options.mode == "defeats":
			push_error("--night non va con --heroes né con defeats")
			return
		if not _choose_written_night(options.night):
			return
	var first_seed: int = options["first-seed"].to_int()
	if options.mode == "defeats":
		for number: String in options.runs.split(",", false):
			_print_defeat(number.to_int(), first_seed)
		return
	for number in range(options.from.to_int(), options.to.to_int()):
		print(JSON.stringify(run_record(options.mode, number, first_seed)))


## Chiude il programma al primo fotogramma, anche se _initialize() si è interrotto per un errore.
func _process(_delta: float) -> bool:
	return true


## Falso, senza effetti, se non bastano per una squadra o se uno non esiste o si ripete.
static func choose_heroes(ids: PackedStringArray) -> bool:
	var chosen: Array[StringName] = []
	for id in ids:
		if StringName(id) not in Db.ids(&"personaggi") or StringName(id) in chosen:
			return false
		chosen.append(StringName(id))
	if chosen.size() < Nights.places(0):
		return false
	heroes = chosen
	return true


## Da qui si gioca la notte `number`, con i suoi eroi. Con 0 torna la partita libera con tutti. Falso, senza
## effetti, se non c'è.
static func choose_night(number: int) -> bool:
	if number < 0 or number > Nights.count() and not Maps.is_map(number) and not Expert.is_on(number):
		return false
	night = number
	heroes = Nights.heroes(number).duplicate()
	return true


## Lo stesso per una notte scritta tra le opzioni: lì la partita libera non vale. Se è sbagliata lo segnala.
static func _choose_written_night(number: String) -> bool:
	if number.is_valid_int() and number.to_int() > 0 and choose_night(number.to_int()):
		return true
	push_error("notte sconosciuta: " + number)
	return false


## Una partita intera. I boss arrivano nell'ordine dato, non in quello del seme.
@warning_ignore("shadowed_global_identifier", "shadowed_variable")
static func play(c: RunController, seed: int, order: Array[StringName], bosses: Array[StringName],
		bot: RefCounted, night := 0) -> Dictionary:
	c.start(seed, night)
	c.state.boss_order = bosses.duplicate()
	if night == 0:
		c.state.unlocked = unlocked.duplicate()
	if not lends:
		c.state.artifact = &""
	if OilLamp.is_on(c.state) and bot is BotReasoned:
		var habit := LampHabit.new()
		habit.plan = "" if lights in ["adaptive", "wide"] else lights
		habit.ends_wide = lights == "wide"
		bot.pay_for_light(habit, reserve)
	# Dove la squadra possibile è una sola si comincia già dalla carta.
	if c.state.phase == &"order":
		c.choose_order(order)
	if night == 0:
		c.state.sea.seen = sea_eyes
	var offers: Array = []
	var lamps := ""
	var oil: Array[int] = []
	var durations: Array[float] = []
	var growth: Array = []
	var eyes: Array[int] = []
	var measures := SimMeasures.new()
	var gives_orders := bot.has_method("order")
	while c.state.phase not in [&"won", &"lost"]:
		if c.state.phase == &"card":
			offers.append(c.state.offered.duplicate())
			c.choose_card(bot.pick_card(c.state, c.state.offered))
		if not c.state.offered_artifacts.is_empty():
			if not lends:
				c.state.offered_artifacts.erase(&"ampolla")
			c.choose_artifact(_pick_artifact(c.state, bot))
		if bot.has_method("wants_ship"):
			c.open_ship(bot.wants_ship(c.state))
		bot.shop(c)
		if not c.set_light(bot.light(c.state)):
			push_error("luce non permessa al round %d" % c.state.round)
		if Maps.has_two_waves(c.state) and bot.has_method("wants_heavy"):
			c.choose_wave(bot.wants_heavy(c.state))
		c.ignite()
		lamps += String(c.state.light_mode)[0]
		oil.append(c.state.oil)
		c.combat.record_events = false
		measures.begin(c.combat)
		while not c.combat.finished:
			c.combat.step()
			if c.combat.tick % SHOP_TICKS == 0 and not c.combat.finished:
				bot.shop(c)
			if gives_orders and not c.combat.finished:
				# Se intanto il nemico è morto l'ordine non fa nulla, come un tocco in ritardo.
				var action: Dictionary = bot.order(seen(c) if bot.looks(c.combat.tick) else glimpsed(c))
				if action.get("kind") == RunController.ARTIFACT:
					c.use_artifact()
				elif not action.is_empty():
					c.give_order(action)
		measures.end(c.combat)
		var duration := c.combat.t
		var number := c.state.round
		var active := c.state.active()
		c.finish_combat()
		if c.state.phase == &"lost":
			break
		durations.append(duration)
		if number % Db.rules().partita.round_per_blocco == 0:
			growth.append([active, c.state.growth[active]])
			# Guadagnati dall'inizio, meno quelli dei blocchi prima. Quelli spesi da chi è uscito sono già
			# tornati, quelli dell'ultimo eroe no.
			var before: int = eyes.reduce(func(sum: int, block: int) -> int: return sum + block, 0)
			eyes.append(c.state.eyes + c.state.hero_upgrades_value() - before)
	return {
		won = c.state.phase == &"won",
		round = c.state.round,
		offers = offers,
		taken = c.state.stats.cards_taken,
		artifact = c.state.artifact,
		damage = c.state.stats.damage_to_tower_by_enemy,
		most_kills = most_kills(c.state.stats.kill_times),
		durations = durations,
		growth = growth,
		eyes = eyes,
		appeared = measures.appeared,
		seen = measures.seen,
		hits = measures.hits,
		last_level = measures.last_level,
		heavies = c.state.map.heavies,
		ships = c.state.map.opened.keys().map(func(number: int) -> Array: return [number, c.state.map.opened[number]]),
		lamps = lamps,
		oil = oil,
		challenges = Maps.challenges(Maps.id_of(night)).filter(func(id: StringName) -> bool:
			return Maps.progress(c.state, id).state == Maps.DONE) if Maps.is_map(night) else [],
		repaired = measures.repaired,
		health = measures.health,
	}


static func _pick_artifact(s: RunState, bot: RefCounted) -> StringName:
	if artifact_choice.is_empty():
		return bot.pick_artifact(s)
	if artifact_choice != NO_ARTIFACT:
		s.artifact = artifact_choice
	return &""


## Ciò che sa anche chi in questo passo non guarda il campo.
static func glimpsed(c: RunController) -> Dictionary:
	return {tick = c.combat.tick, artifact = &"" if c.combat.artifact_used else c.state.artifact}


## Ciò che del combattimento vede chi gioca, per chi dà ordini: dei nemici al buio non c'è traccia, tranne quanti
## occhi raggiungerebbe l'artefatto. `artifact` è &"" anche quando è già stato usato.
static func seen(c: RunController) -> Dictionary:
	var attacks := c.combat.attacks
	var artifact := &"" if c.combat.artifact_used else c.state.artifact
	var target := attacks.ordered_target()
	var hero := c.state.active()
	# Si guarda a quasi ogni passo: un giro solo costa meno di filter() e map().
	var enemies: Array[Dictionary] = []
	# La Nenia quando è nel buio, per il Pescatore.
	var far: Enemy = null
	for e in c.combat.enemies:
		if hero == &"pescatore" and e.kind == Veil.SINGER and attacks.can_fish(e):
			far = e
		if attacks.can_hit(e):
			enemies.append({uid = e.uid, kind = e.kind, r = e.r, angle = e.angle, inhales = e.is_inhaling})
			if hero == &"pescatore":
				enemies[-1].snaps = BotAttentive.when_snaps(e)
	var touched: Array[Dictionary] = []
	if artifact != &"":
		for e in Artifacts.touched(c.combat):
			touched.append({boss = e.is_boss, r = e.r, bites = c.combat.is_at_tower(e)})
	return {
		tick = c.combat.tick,
		hero = hero,
		enemies = enemies,
		order = {kind = &"target", uid = target.uid} if target != null else {kind = &"amo"} if attacks.is_hook_by_hand() else c.state.standing_order,
		fossa_ready = attacks.fossa_ready(),
		hook_ready = attacks.hook_ready(),
		to_fish = far.uid if far != null else 0,
		lamp_ready = attacks.lamp_ready(),
		# Serve solo a chi punta un raggio.
		half_width = Abilities.beam_half_width_m(c.state) if "mezza_larghezza_m" in Db.character(hero) else 0.0,
		artifact = artifact,
		touched = touched,
		health = c.state.hp / c.state.max_hp(),
	}


## Il massimo di uccisioni in 10 secondi, contando ogni round per conto suo.
static func most_kills(kill_times: Dictionary) -> int:
	var best := 0
	for times: Array in kill_times.values():
		var start := 0
		for end in times.size():
			while times[end] - times[start] > KILL_WINDOW_S + Combat.EPSILON:
				start += 1
			best = maxi(best, end - start + 1)
	return best


## Un altro modo di giocare una partita persa con `order`: prima solo gli altri ordini degli stessi eroi, poi
## anche carte, acquisti e luce a caso. Restituisce {order, bot}.
@warning_ignore("shadowed_global_identifier")
static func variant(seed: int, order: Array[StringName], number: int) -> Dictionary:
	var trio: Array[StringName] = heroes.filter(func(id: StringName) -> bool: return id in order)
	var orders := permutations(trio)
	var bot := BotReasoned.new()
	if number >= orders.size() - 1:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, "variant", number])
		bot.ranking = RunState.shuffled(_useful_cards(bot.ranking, trio), rng)
		bot.rotation = RunState.shuffled(bot.rotation, rng)
		var upgrades := Db.ids(&"potenziamenti")
		for i in bot.plan.size():
			bot.plan[i] = upgrades[rng.randi_range(0, upgrades.size() - 1)]
		for id in trio:
			bot.light_by_character[id] = Db.LIGHT_MODES[rng.randi_range(0, Db.LIGHT_MODES.size() - 1)]
		bot.light_by_card.clear()
	return {order = orders[(orders.find(order) + 1 + number) % orders.size()], bot = bot}


## Tutte le squadre che si possono fare con `heroes`, sempre nella stessa sequenza: una terna dopo l'altra, di
## ognuna tutti gli ordini. In una notte sono le sue.
static func teams() -> Array[Array]:
	if night != 0:
		return Nights.teams(night)
	var result: Array[Array] = []
	for trio in _choices(heroes, Nights.places(0)):
		result.append_array(permutations(trio))
	return result


## Tutti i modi di sceglierne `count`, lasciandoli nella loro sequenza.
static func _choices(ids: Array[StringName], count: int) -> Array[Array]:
	if count == 0:
		return [[] as Array[StringName]]
	var result: Array[Array] = []
	for i in ids.size() - count + 1:
		for rest: Array[StringName] in _choices(ids.slice(i + 1), count - 1):
			var whole: Array[StringName] = [ids[i]]
			whole.append_array(rest)
			result.append(whole)
	return result


## Senza le carte di chi non è tra gli eroi dati, e senza quelle arrivate dopo dove non possono uscire: non capitano mai.
static func _useful_cards(ids: Array[StringName], among: Array[StringName]) -> Array[StringName]:
	return ids.filter(func(id: StringName) -> bool:
		return (id not in BotReasoned.LATE_CARDS or Maps.may_offer(unlocked, night, id)) and Db.card(id).di.all(func(hero: StringName) -> bool: return hero in among))


## Tutti i modi di metterli in fila, sempre nella stessa sequenza.
static func permutations(ids: Array[StringName]) -> Array[Array]:
	if ids.is_empty():
		return [[] as Array[StringName]]
	var result: Array[Array] = []
	for id in ids:
		var others: Array[StringName] = ids.filter(func(other: StringName) -> bool: return other != id)
		for rest: Array[StringName] in permutations(others):
			var whole: Array[StringName] = [id]
			whole.append_array(rest)
			result.append(whole)
	return result


## Vero se `arg` mette un altro boss tra quelli della partita libera: --relitto, o --nenia. Con --nenia=campo chi dà ordini
## pulisce il campo invece di puntare prima lei.
static func adds_boss(arg: String) -> bool:
	match arg:
		"--relitto":
			late_bosses.append(Wreck.SHIP)
		"--nenia", "--nenia=campo":
			late_bosses.append(Veil.SINGER)
			BotAttentive.clears_first = arg.ends_with("=campo")
		_:
			return false
	boss_orders = RunState.boss_orders(Db.ids(&"boss").filter(func(id: StringName) -> bool:
		return id in Db.first_bosses() or id in late_bosses))
	return true


## Ordine dei personaggi e dei boss della partita numero `number`. Quello dei boss di una notte è uno solo.
static func _cell(number: int) -> Dictionary:
	var orders := teams()
	var bosses: Array[Array] = [Nights.bosses(night)]
	if night == 0:
		bosses = boss_orders
	@warning_ignore("integer_division")
	return {
		order = orders[number / bosses.size() % orders.size()],
		bosses = bosses[number % bosses.size()],
	}


## Il seme della partita numero `number`: lo stesso per tutte le terne, nella stessa casella. In una notte
## ognuna ha il suo: con pochi semi giocati da molte squadre le vittorie si somiglierebbero, e il margine del
## rapporto, che conta le partite come indipendenti, sarebbe troppo stretto.
@warning_ignore("integer_division")
static func _seed(number: int, first_seed: int) -> int:
	if night != 0:
		return first_seed + number
	var bosses := boss_orders.size()
	var trio_cells := permutations(heroes.slice(0, Nights.places(0))).size() * bosses
	var cells := teams().size() * bosses
	return first_seed + number / cells * trio_cells + number % trio_cells


## Vero se il simulatore sa giocare così, vedi l'inizio del file.
static func is_mode(mode: String) -> bool:
	if ":" not in mode:
		return mode in ["reasoned", "attentive", "random", "saving", "cards", "defeats", "idle"]
	var id := StringName(mode.get_slice(":", 1))
	match mode.get_slice(":", 0):
		"first":
			return id in Db.ids(&"potenziamenti")
		"random":
			return id in BotOneRandom.PARTS
		"never", "hero_first":
			return id in Db.ids(&"potenziamenti_eroe")
	return false


@warning_ignore("shadowed_global_identifier")
static func _make_bot(mode: String, seed: int) -> RefCounted:
	if mode == "random":
		return BotRandom.new(seed)
	if mode == "idle":
		return BotIdle.new()
	if mode == "attentive":
		return BotAttentive.new()
	if mode.begins_with("random:"):
		return BotOneRandom.new(mode.trim_prefix("random:"), seed)
	var bot := BotReasoned.new()
	if mode == "cards":
		# Con una graduatoria a caso ogni proposta ha la stessa probabilità di essere scelta.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, "ranking"])
		bot.ranking = RunState.shuffled(_useful_cards(bot.ranking, heroes), rng)
	elif mode.begins_with("first:"):
		bot.always_first(mode.trim_prefix("first:"))
	elif mode.begins_with("never:"):
		bot.never_for_hero(mode.trim_prefix("never:"))
	elif mode.begins_with("hero_first:"):
		bot.hero_first = mode.trim_prefix("hero_first:")
	elif mode == "saving":
		# Gli Occhi si conservano fino all'ultimo eroe, che li spende tutti.
		bot.spend_eyes_from = Nights.rounds(night) - Db.rules().partita.round_per_blocco + 1
	return bot


## Vero se il simulatore sa scegliere così tra due ondate.
static func is_wave_habit(habit: String) -> bool:
	return habit in ["light", "heavy", "sizes", "reads", "six", "bosses", "random"] \
			or habit.begins_with("early:") and habit.trim_prefix("early:").is_valid_int()


## Vero se il simulatore sa scegliere così tra le navi.
static func is_ship_habit(habit: String) -> bool:
	return habit in ["none", "big", "small", "plain"] \
			or habit.get_slice(":", 0) in ["early", "cap"] and habit.get_slice(":", 1).is_valid_int()


## La partita numero `number`: stesso seme, stesso ordine e stessi boss in ogni modo.
static func run_record(mode: String, number: int, first_seed: int) -> Dictionary:
	var cell := _cell(number)
	@warning_ignore("shadowed_global_identifier")
	var seed := _seed(number, first_seed)
	var record := play(FastController.new(), seed, cell.order, cell.bosses, _prepare(_make_bot(mode, seed), seed), night)
	record.merge({mode = mode, number = number, order = cell.order, bosses = cell.bosses})
	return record


## Mette le abitudini scritte tra le opzioni.
@warning_ignore("shadowed_global_identifier")
static func _prepare(bot: RefCounted, seed: int) -> RefCounted:
	if bot is BotReasoned:
		if waves != "":
			bot.wave_habit = waves
		if ships != "":
			bot.ship_habit = ships
		bot.wave_rng.seed = hash([seed, "waves"])
		if refused != &"":
			bot.ranking.erase(refused)
			bot.ranking.append(refused)
		if preferred != &"":
			bot.ranking.erase(preferred)
			bot.ranking.push_front(preferred)
	return bot


## Rigioca una partita persa finché una variante vince. `winner` è -1 se non vince nessuna.
static func _print_defeat(number: int, first_seed: int) -> void:
	var cell := _cell(number)
	@warning_ignore("shadowed_global_identifier")
	var seed := _seed(number, first_seed)
	var winner := -1
	for i in VARIANTS:
		var other := variant(seed, cell.order, i)
		if play(FastController.new(), seed, other.order, cell.bosses, other.bot).won:
			winner = i
			break
	print(JSON.stringify({mode = "defeats", number = number, winner = winner}))
