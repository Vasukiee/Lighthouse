extends SceneTree
## Gioca partite senza schermo e scrive una riga JSON per ognuna. Lo lancia tools/sim.sh.
## Uso: godot --headless --path game -s sim/simulate.gd -- --mode=MODO [opzioni]
##   --mode=reasoned|attentive|random|saving|cards|defeats
##   --mode=first:ID           il ragionato che compra sempre per primo quel potenziamento del faro
##   --mode=random:PARTE       il ragionato che sceglie a caso solo tower, hero, light o cards
##   --mode=never:ID           il ragionato che non compra mai quel potenziamento dell'eroe
##   --mode=hero_first:ID      il ragionato che compra sempre per primo quel potenziamento dell'eroe
##   --from=A --to=B           partite da A a B-1: ogni 36 si percorre tutta la tabella 6×6
##   --first-seed=K            il seme della partita numero n è K + n
##   --runs=n,n,...            solo per defeats: i numeri delle partite perse dal ragionato
##   --artifact=none|ID        nessun artefatto, o sempre quello dalla prima offerta: per confrontarli
##   --set=PERCORSO=VALORE     cambia un valore dei dati, scritto in JSON

## Con --mode=saving il ragionato conserva gli Occhi fino a questo round: li spende tutti l'ultimo eroe.
const SAVE_EYES_UNTIL := 11
const VARIANTS := 60
const KILL_WINDOW_S := 10.0
## Ogni quanti passi di combattimento si prova a comprare: 2 secondi di gioco.
const SHOP_TICKS := 40
const NO_ARTIFACT := "none"

## Vuoto se l'artefatto lo sceglie chi gioca. Altrimenti NO_ARTIFACT, o quello che si ha dalla prima offerta.
static var artifact_choice := ""


func _initialize() -> void:
	var options := {"mode": "reasoned", "from": "0", "to": "0", "first-seed": "1", "runs": "", "artifact": ""}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		if parts.size() != 2 or (parts[0] != "set" and parts[0] not in options):
			push_error("opzione sconosciuta: " + arg)
			return
		if parts[0] == "set":
			var change := parts[1].split("=", true, 1)
			Db.override(change[0], JSON.parse_string(change[1]) if change.size() == 2 else null)
		else:
			options[parts[0]] = parts[1]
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


## Una partita intera. I boss arrivano nell'ordine dato, non in quello del seme.
@warning_ignore("shadowed_global_identifier")
static func play(c: RunController, seed: int, order: Array[StringName], bosses: Array[StringName],
		bot: RefCounted) -> Dictionary:
	c.start(seed)
	c.state.boss_order = bosses.duplicate()
	c.choose_order(order)
	var offers: Array = []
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
			c.choose_artifact(_pick_artifact(c.state, bot))
		bot.shop(c)
		c.set_light(bot.light(c.state))
		c.ignite()
		c.combat.record_events = false
		measures.begin(c.combat)
		while not c.combat.finished:
			c.combat.step()
			if c.combat.tick % SHOP_TICKS == 0 and not c.combat.finished:
				bot.shop(c)
			if gives_orders and not c.combat.finished:
				# Se intanto il nemico è morto l'ordine non fa nulla, come un tocco in ritardo.
				var action: Dictionary = bot.order(seen(c))
				if action.get("kind") == RunController.ARTIFACT:
					c.use_artifact()
				else:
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
	}


static func _pick_artifact(s: RunState, bot: RefCounted) -> StringName:
	if artifact_choice.is_empty():
		return bot.pick_artifact(s)
	if artifact_choice != NO_ARTIFACT:
		s.artifact = artifact_choice
	return &""


## Ciò che del combattimento vede chi gioca, per chi dà ordini: dei nemici al buio non c'è traccia, tranne quanti
## occhi raggiungerebbe l'artefatto. `artifact` è &"" anche quando è già stato usato.
static func seen(c: RunController) -> Dictionary:
	var attacks := c.combat.attacks
	var artifact := &"" if c.combat.artifact_used else c.state.artifact
	var target := attacks.ordered_target()
	return {
		tick = c.combat.tick,
		hero = c.state.active(),
		enemies = c.combat.enemies.filter(attacks.can_hit).map(func(e: Enemy) -> Dictionary:
			return {uid = e.uid, kind = e.kind, r = e.r, angle = e.angle}),
		order = {kind = &"target", uid = target.uid} if target != null else c.state.standing_order,
		fossa_ready = attacks.fossa_ready(),
		half_width = Abilities.beam_half_width_m(c.state),
		artifact = artifact,
		touched = [] if artifact == &"" else Artifacts.touched(c.combat).map(func(e: Enemy) -> Dictionary:
			return {boss = e.is_boss, r = e.r}),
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


## Un altro modo di giocare una partita persa con `order`: prima solo gli altri ordini, poi
## anche carte, acquisti e luce a caso. Restituisce {order, bot}.
@warning_ignore("shadowed_global_identifier")
static func variant(seed: int, order: Array[StringName], number: int) -> Dictionary:
	var orders := permutations(Db.ids(&"personaggi"))
	var bot := BotReasoned.new()
	if number >= orders.size() - 1:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, "variant", number])
		bot.ranking = RunState.shuffled(bot.ranking, rng)
		bot.rotation = RunState.shuffled(bot.rotation, rng)
		var upgrades := Db.ids(&"potenziamenti")
		for i in bot.plan.size():
			bot.plan[i] = upgrades[rng.randi_range(0, upgrades.size() - 1)]
		for id in Db.ids(&"personaggi"):
			bot.light_by_character[id] = Db.LIGHT_MODES[rng.randi_range(0, Db.LIGHT_MODES.size() - 1)]
		bot.light_by_card.clear()
	return {order = orders[(orders.find(order) + 1 + number) % orders.size()], bot = bot}


## Tutti gli ordini possibili, sempre nella stessa sequenza.
static func permutations(ids: Array[StringName]) -> Array[Array]:
	if ids.is_empty():
		return [[] as Array[StringName]]
	var result: Array[Array] = []
	for id in ids:
		for rest: Array[StringName] in permutations(ids.filter(func(other: StringName) -> bool: return other != id)):
			var whole: Array[StringName] = [id]
			whole.append_array(rest)
			result.append(whole)
	return result


## Ordine dei personaggi e dei boss della partita numero `number`.
static func _cell(number: int) -> Dictionary:
	var orders := permutations(Db.ids(&"personaggi"))
	var bosses := permutations(Db.ids(&"boss"))
	@warning_ignore("integer_division")
	return {
		order = orders[number / bosses.size() % orders.size()],
		bosses = bosses[number % bosses.size()],
	}


## Vero se il simulatore sa giocare così, vedi l'inizio del file.
static func is_mode(mode: String) -> bool:
	if ":" not in mode:
		return mode in ["reasoned", "attentive", "random", "saving", "cards", "defeats"]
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
	if mode == "attentive":
		return BotAttentive.new()
	if mode.begins_with("random:"):
		return BotOneRandom.new(mode.trim_prefix("random:"), seed)
	var bot := BotReasoned.new()
	if mode == "cards":
		# Con una graduatoria a caso ogni proposta ha la stessa probabilità di essere scelta.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, "ranking"])
		bot.ranking = RunState.shuffled(bot.ranking, rng)
	elif mode.begins_with("first:"):
		bot.always_first(mode.trim_prefix("first:"))
	elif mode.begins_with("never:"):
		bot.never_for_hero(mode.trim_prefix("never:"))
	elif mode.begins_with("hero_first:"):
		bot.hero_first = mode.trim_prefix("hero_first:")
	elif mode == "saving":
		bot.spend_eyes_from = SAVE_EYES_UNTIL
	return bot


## La partita numero `number`: stesso seme, stesso ordine e stessi boss in ogni modo.
static func run_record(mode: String, number: int, first_seed: int) -> Dictionary:
	var cell := _cell(number)
	@warning_ignore("shadowed_global_identifier")
	var seed := first_seed + number
	var record := play(RunController.new(), seed, cell.order, cell.bosses, _make_bot(mode, seed))
	record.merge({mode = mode, number = number, order = cell.order, bosses = cell.bosses})
	return record


## Rigioca una partita persa finché una variante vince. `winner` è -1 se non vince nessuna.
static func _print_defeat(number: int, first_seed: int) -> void:
	var cell := _cell(number)
	@warning_ignore("shadowed_global_identifier")
	var seed := first_seed + number
	var winner := -1
	for i in VARIANTS:
		var other := variant(seed, cell.order, i)
		if play(RunController.new(), seed, other.order, cell.bosses, other.bot).won:
			winner = i
			break
	print(JSON.stringify({mode = "defeats", number = number, winner = winner}))
