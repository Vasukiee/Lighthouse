extends PlayCase
## A ×4 suoni e lampi non sono più fitti che a ×2, in tempo vero. Fino a ×2 non cambia nulla.

const ROUNDS: Array[int] = [3, 5, 8, 10, 12, 14, 15]
const TEAM: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
## I boss di questi round: fissi, così un boss nuovo non cambia ciò che si confronta.
const BOSSES: Array[StringName] = [&"soffio", &"relitto", &"banco"]
## Il Cerusico combatte nei primi cinque round e poi aiuta.
const HIS_TEAM: Array[StringName] = [&"cerusico", &"veggente", &"becchino"]
## I segni luminosi. Terra e polvere non sono lampi.
const BRIGHT: Array[StringName] = [&"shovel", &"gaze", &"beam", &"burst", &"splinter", &"impact", &"wave",
		&"cut", &"thread"]
const ATTACKS: Array[StringName] = [&"shovel", &"gaze", &"beam", &"cut"]
const TOGETHER := "segni insieme"
## Quanto si deve accendere qualcosa, da un fotogramma all'altro, per essere un lampo.
const FLASH := 0.15


## Annota quando parte ogni suono. Le prove corrono più del tempo vero: ogni suono si ferma alla sua fine.
class ClockSfx extends Sfx:
	var now := 0.0
	## Id del suono → istanti.
	var started := {}
	var _ends: Dictionary[Voice, float] = {}

	func _process(_delta: float) -> void:
		pass

	func play(id: StringName, pan := 0.0, db := 0.0, pitch := 1.0) -> void:
		var before := _last_order
		super(id, pan, db)
		if _last_order == before:
			return
		started.get_or_add(id, []).append(now)
		for voice in _voices:
			if voice.order == _last_order:
				_ends[voice] = now + voice.player.stream.get_length() / voice.player.pitch_scale

	func advance(delta: float) -> void:
		super(delta)
		now += delta
		for voice: Voice in _ends.keys():
			if _ends[voice] <= now:
				voice.player.stop()
				_ends.erase(voice)


## Il massimo in un secondo vero, in qualunque momento di questi round.
func test_no_denser_than_at_double_speed() -> void:
	seed(1)
	# Si confrontano pochi round, e i lanci delle Polene sono rari: con un altro danno a ×2 se ne vede uno solo al
	# secondo per caso, non perché a ×4 il limite (uno ogni Pace.CROWD_GAP_S) sia cambiato.
	Db.override("personaggi.veggente.danno", 22)
	for gentle: bool in [false, true]:
		var usual := await _peaks(2, gentle)
		var fast := await _peaks(4, gentle)
		var checked := _compare(gentle, usual, fast)
		ok(checked > (15 if gentle else 18), "misurate %d cose" % checked)
		eq("faro acceso" in fast, not gentle)
	Db.reset()


## Nemmeno con la Nenia, che fa rialzare tanti insieme: il canto è uno, e chi si rialza non fa rumore.
func test_the_song_is_no_denser() -> void:
	seed(1)
	for gentle: bool in [false, true]:
		# In ogni blocco c'è lei: in un round solo le onde a ×2 capitano tutte lontane per caso.
		var usual := await _peaks(2, gentle, TEAM, [5, 10, 15], [Veil.SINGER, Veil.SINGER, Veil.SINGER])
		var fast := await _peaks(4, gentle, TEAM, [5, 10, 15], [Veil.SINGER, Veil.SINGER, Veil.SINGER])
		eq(fast.get("suono canto_1"), 1)
		_compare(gentle, usual, fast)


## Anche i tagli e i fili del Cerusico. Le toppe del Rattoppo non sono lampi: appaiono e spariscono sfumando.
func test_his_marks_are_no_denser() -> void:
	seed(1)
	# Il faro non cade e non è mai intero: c'è sempre da ricucire.
	Db.override("regole.faro.salute", 2e6)
	# I round contati sono questi, con i nemici robusti come sempre.
	Db.override("regole.mare.per_punto", 0.0)
	for gentle: bool in [false, true]:
		var usual := await _peaks(2, gentle, HIS_TEAM, [3, 5, 8])
		var fast := await _peaks(4, gentle, HIS_TEAM, [3, 5, 8])
		for id: String in ["segno cut", "segno thread", "suono colpo_veggente"]:
			ok(id in fast or id not in usual, id)
		ok("segno cut" in fast and "segno thread" in fast, str(fast))
		_compare(gentle, usual, fast)
	Db.reset()


## Fino a ×2 passa tutto, anche ciò che si ripete subito.
func test_nothing_is_dropped_up_to_double_speed() -> void:
	for speed: int in [1, 2, 4]:
		var pace := Pace.new()
		pace.speed = speed
		eq(pace.allows(&"a", 1.0), true)
		eq(pace.allows(&"a", 1.0), speed < 4, "×%d" % speed)
		eq(pace.allows(&"b", 1.0), true, "ognuno per conto suo")
		pace.advance(0.5)
		eq(pace.allows(&"a", 1.0), speed < 4)
		pace.advance(0.6)
		eq(pace.allows(&"a", 1.0), true)


## Tanti suoni diversi insieme: oltre ×2 quelli comuni tacciono, quelli importanti no.
func test_many_sounds_together() -> void:
	for speed: int in [2, 4]:
		var pace := Pace.new()
		pace.speed = speed
		for i in Pace.SOUNDS_PER_S:
			eq(pace.has_room(), true)
			pace.count_sound()
		eq(pace.has_room(), speed == 2, "×%d" % speed)
		pace.advance(1.1)
		eq(pace.has_room(), true)


## Il faro colpito di continuo: nei round provati qui sopra succede troppo di rado per accorgersene.
func test_tower_hits_are_thinned() -> void:
	for speed: int in [2, 4]:
		var play := await _play(8)
		_ignite(play)
		var sfx := ClockSfx.new()
		_viewport.add_child(sfx)
		sfx.pace.speed = speed
		# Un colpo ogni 0,5 s di gioco, per 4 secondi veri.
		var every := 0.5 / speed
		for i in roundi(4.0 / every):
			sfx.react([{type = &"tower_hit", uid = 1}] as Array[Dictionary], play.controller.combat)
			sfx.advance(every)
		var starts: Array = sfx.started[&"faro_colpito"]
		var shortest := INF
		for i in range(1, starts.size()):
			shortest = minf(shortest, starts[i] - starts[i - 1])
		ok(starts.size() > 5, "si sente comunque: %d volte" % starts.size())
		eq(shortest >= Pace.CROWD_GAP_S - 0.001, speed == 4, "×%d: %.3f s tra due" % [speed, shortest])
		_free()


## Di chi è apparso o morto si sa comunque: si perde solo il lampo, non il danno né il bersaglio.
func test_the_fight_does_not_change() -> void:
	var states: Array[Dictionary] = []
	for speed: int in [1, 4]:
		var play := await _play(8)
		_ignite(play)
		play.ticker.speed = speed
		while play.controller.state.phase == &"combat":
			_run(play, FRAME_S)
		eq(play.arena.views.size(), 0)
		states.append(play.controller.state.to_dict())
		_free()
	eq(states[1], states[0])


## Nulla è più fitto a ×4 che a ×2. Più fitto vuol dire più istanti: a ×4 il colpo taciuto si vede con il prossimo,
## e in quell'istante i segni sono di più, al massimo il doppio. Restituisce quante cose ha confrontato.
func _compare(gentle: bool, usual: Dictionary, fast: Dictionary) -> int:
	ok(fast[TOGETHER] <= 2 * usual[TOGETHER], "meno lampi %s: %d segni di attacco insieme a ×4, %d a ×2" % [
			gentle, fast[TOGETHER], usual[TOGETHER]])
	for id: String in fast:
		if id != TOGETHER:
			ok(fast[id] <= usual.get(id, 0), "meno lampi %s, %s: %d al secondo a ×4, %d a ×2" % [
					gentle, id, fast[id], usual.get(id, 0)])
	return fast.size() - 1


## Cosa succede → quante volte, al massimo, in un secondo vero. TOGETHER invece è quanti segni di attacco partono al
## massimo nello stesso istante.
func _peaks(speed: int, gentle: bool, team := TEAM, rounds := ROUNDS, bosses := BOSSES) -> Dictionary:
	var result := {TOGETHER: 0}
	for number in rounds:
		var times := {}
		var controller := Play.debug_controller(number, team)
		controller.state.boss_order = bosses.duplicate()
		var play := await _play_with(controller)
		var sfx := ClockSfx.new()
		_viewport.add_child(sfx)
		play.sfx = sfx
		play.arena.gentle = gentle
		play.controller.state.hp = 1e6
		play.ticker.speed = speed
		_ignite(play)
		var tower := 1.0
		# EnemyView → quanto era acceso.
		var bodies := {}
		while play.controller.state.phase == &"combat":
			sfx.advance(FRAME_S)
			play.advance(FRAME_S)
			var new_marks := {}
			for mark in play.arena.effects._marks:
				if mark.kind in BRIGHT and "seen" not in mark:
					mark.seen = true
					new_marks[mark.kind] = new_marks.get(mark.kind, 0) + 1
			# Più segni uguali nello stesso istante sono un lampo solo.
			var attacked := false
			for kind: StringName in new_marks:
				times.get_or_add("segno " + kind, []).append(sfx.now)
				if kind in ATTACKS:
					attacked = true
					result[TOGETHER] = maxi(result[TOGETHER], new_marks[kind])
			if play.arena.tower.modulate.r > tower + FLASH:
				times.get_or_add("faro acceso", []).append(sfx.now)
			tower = play.arena.tower.modulate.r
			for view: EnemyView in play.arena.views.values() + play.arena._dying:
				var lit := view.body.modulate.r
				if lit > bodies.get(view, 1.0) + FLASH:
					times.get_or_add("corpo %d" % view.get_instance_id(), []).append(sfx.now)
					attacked = true
				bodies[view] = lit
			if attacked:
				times.get_or_add("colpi in tutto", []).append(sfx.now)
		for id: StringName in sfx.started:
			times["suono " + id] = sfx.started[id]
			times.get_or_add("suoni in tutto", []).append_array(sfx.started[id])
		times.get("suoni in tutto", []).sort()
		for id: String in times:
			var name := "corpo di un nemico" if id.begins_with("corpo ") else id
			result[name] = maxi(result.get(name, 0), _most_in_a_second(times[id]))
		_free()
	return result


func _most_in_a_second(times: Array) -> int:
	var best := 0
	var first := 0
	for last in times.size():
		while times[last] - times[first] >= 1.0 - FRAME_S / 2.0:
			first += 1
		best = maxi(best, last - first + 1)
	return best
