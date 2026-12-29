extends PlayCase
## A ×4 suoni e lampi non sono più fitti che a ×2, in tempo vero. Fino a ×2 non cambia nulla.

const ROUNDS: Array[int] = [3, 5, 8, 10, 12, 14, 15]
const TEAM: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
## Il Cerusico combatte nei primi cinque round e poi aiuta.
const HIS_TEAM: Array[StringName] = [&"cerusico", &"veggente", &"becchino"]
## I segni luminosi. Terra e polvere non sono lampi.
const BRIGHT: Array[StringName] = [&"shovel", &"gaze", &"beam", &"burst", &"splinter", &"impact", &"wave",
		&"cut", &"thread"]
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

	func play(id: StringName, pan := 0.0, db := 0.0) -> void:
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
	for gentle: bool in [false, true]:
		var usual := await _peaks(2, gentle)
		var fast := await _peaks(4, gentle)
		var checked := 0
		for id: String in fast:
			checked += 1
			ok(fast[id] <= usual.get(id, 0), "meno lampi %s, %s: %d al secondo a ×4, %d a ×2" % [
					gentle, id, fast[id], usual.get(id, 0)])
		ok(checked > (15 if gentle else 18), "misurate %d cose" % checked)
		eq("faro acceso" in fast, not gentle)


## Anche i tagli e i fili del Cerusico. Le toppe del Rattoppo non sono lampi: appaiono e spariscono sfumando.
func test_his_marks_are_no_denser() -> void:
	seed(1)
	# Il faro non cade e non è mai intero: c'è sempre da ricucire.
	Db.override("regole.faro.salute", 2e6)
	for gentle: bool in [false, true]:
		var usual := await _peaks(2, gentle, HIS_TEAM, [3, 5, 8])
		var fast := await _peaks(4, gentle, HIS_TEAM, [3, 5, 8])
		for id: String in ["segno cut", "segno thread", "suono colpo_veggente"]:
			ok(id in fast or id not in usual, id)
		ok("segno cut" in fast and "segno thread" in fast, str(fast))
		for id: String in fast:
			ok(fast[id] <= usual.get(id, 0), "meno lampi %s, %s: %d al secondo a ×4, %d a ×2" % [
					gentle, id, fast[id], usual.get(id, 0)])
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


## Cosa succede → quante volte, al massimo, in un secondo vero.
func _peaks(speed: int, gentle: bool, team := TEAM, rounds := ROUNDS) -> Dictionary:
	var result := {}
	for number in rounds:
		var times := {}
		var play := await _play_with(Play.debug_controller(number, team))
		var sfx := ClockSfx.new()
		_viewport.add_child(sfx)
		play.sfx = sfx
		play.arena.gentle = gentle
		play.controller.state.hp = 1e6
		play.ticker.speed = speed
		_ignite(play)
		var tower := 1.0
		var bodies := {}
		while play.controller.state.phase == &"combat":
			sfx.advance(FRAME_S)
			play.advance(FRAME_S)
			var new_marks := {}
			for mark in play.arena.effects._marks:
				if mark.kind in BRIGHT and mark.age <= FRAME_S * 1.01:
					new_marks[mark.kind] = true
			# Più segni uguali nello stesso istante sono un lampo solo.
			for kind: String in new_marks:
				times.get_or_add("segno " + kind, []).append(sfx.now)
			if play.arena.tower.modulate.r > tower + FLASH:
				times.get_or_add("faro acceso", []).append(sfx.now)
			tower = play.arena.tower.modulate.r
			for uid in play.arena.views:
				var lit: float = play.arena.views[uid].body.modulate.r
				if lit > bodies.get(uid, 1.0) + FLASH:
					times.get_or_add("corpo %d" % uid, []).append(sfx.now)
				bodies[uid] = lit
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
