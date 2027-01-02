class_name FastController
extends RunController
## La partita di sempre con un combattimento che non rifà i conti inutili: stesso risultato, molto meno tempo.
## Lo usa solo il simulatore, e un test confronta le sue partite con quelle vere.


## In un combattimento carte, eroe e luce scelta non cambiano: ciò che dipende solo da loro si chiede una volta.
class FastCombat extends Combat:
	const ALL_BANDS := 3

	var _slowing_card: bool
	## Vero con Acqua nera: rallenta anche chi è al buio.
	var _slows_in_dark: bool
	var _passives: Dictionary[StringName, bool] = {}
	var _ignores_stuck: bool
	var _speed: float
	var _heart_m: float = Db.rules().fasce.cuore_m
	var _contact_m: float = Db.rules().nemici.contatto_m
	var _tide_s: float = Db.rules().marea.inizio_s
	var _last_help: float = Db.rules().artefatti.sotto_salute
	## Vero se è comparso qualcuno che può accorciare la luce.
	var _can_shorten := false
	## La salute massima con le Mura di quel livello: durante il combattimento si possono comprare solo loro.
	var _max_hp: float
	var _walls := -1

	func _init(s: RunState, round_def: Dictionary) -> void:
		super(s, round_def)
		_slowing_card = s.synergy_on(&"ultimo_metro") or s.synergy_on(&"luce_pulita") or s.synergy_on(&"acque_ferme")
		_slows_in_dark = s.synergy_on(&"acqua_nera")
		_ignores_stuck = s.synergy_on(&"ossa_e_filo")
		_speed = super._speed_multiplier()

	func step() -> void:
		if finished:
			return
		tick += 1
		if veil != null and veil.is_hushed():
			_hush()
			return
		if wreck != null:
			wreck.step()
		if veil != null:
			veil.step()
		if not _queue.is_empty():
			_spawn_due()
		_update_light()
		_enter_bands()
		_hear_voices()
		_rest_in_silence()
		_bury()
		_look_at_heart()
		if t + EPSILON >= _tide_s:
			_apply_tide()
		for e in enemies:
			_step_enemy(e)
		_bury()
		if state.hp <= 0.0:
			finished = true
			return
		_patch()
		if attackers_enabled:
			attacks.step()
			_bury()
		artifact_ticks = maxi(0, artifact_ticks - 1)
		t += TICK
		if enemies.is_empty() and _queue.is_empty():
			finished = true
			won = true
			return
		if not artifact_used and state.artifact != &"" and state.hp < _last_help * _whole():
			_use_artifact(true)

	func spawn(kind: StringName, angle: float, r: float) -> Enemy:
		var e := super(kind, angle, r)
		_can_shorten = _can_shorten or "accorcia_m" in e.data
		return e

	func _whole() -> float:
		if state.upgrades[&"mura"] != _walls:
			_walls = state.upgrades[&"mura"]
			_max_hp = state.max_hp()
		return _max_hp

	func _has_passive(id: StringName) -> bool:
		if id not in _passives:
			_passives[id] = super(id)
		return _passives[id]

	func _shortened_light() -> float:
		return super() if _can_shorten else maxf(Db.rules().luce.effettiva_min_m, state.light)

	## Chi è già stato in ogni fascia non ne può trovare di nuove.
	func _enter_bands() -> void:
		for e in enemies:
			if e.r <= _own_light and e.bands_entered.size() < ALL_BANDS:
				super()
				return

	func _look_at_heart() -> void:
		heart_empty = light > 0.0
		heart_calm = light > 0.0
		for e in enemies:
			if e.r <= _heart_m and e.r <= light and not is_shaded(e):
				heart_empty = false
				if not _ignores_stuck or not is_stuck(e):
					heart_calm = false
					return

	func walking_speed() -> float:
		return _speed

	func _step_enemy(e: Enemy) -> void:
		var is_off := attacks.is_lamp_off()
		if is_off and (e.is_hiding or e.kind == Wreck.SHIP):
			super(e)
			return
		if wreck != null and wreck.holds(e):
			return
		var data := e.data
		if e.r != e.prev_r and "attesa_s" in data:
			e.attack_t = maxf(e.attack_t, data.attesa_s)
		e.prev_r = e.r
		e.prev_angle = e.angle
		# Al buio rallenta solo Acqua nera, e alla luce solo il Sale, una sincronia o un artefatto.
		if not _slows_in_dark and (e.r > light or (artifact_ticks == 0 and not _slowing_card and state.upgrades[&"sale"] == 0)):
			e.slow = 0.0
		else:
			e.slow = _slow(e)
		if e.is_boss:
			BossMoves.step(self, e)
		if _loosen(e) or attacks.pull(e):
			return
		if wreck != null:
			wreck.look_at_stroke(e)
		var is_stunned := e.stun_t > EPSILON
		if is_stunned:
			e.stun_t -= TICK
		var is_rising := e.rise_t > EPSILON
		if is_rising:
			e.rise_t -= TICK
		if e.push_left_m > 0.0:
			_push(e)
			return
		if is_stunned or is_rising:
			return
		if veil != null and veil.holds(e):
			return
		if is_off:
			e.r = minf(Db.rules().luce.comparsa_m, e.r + data.velocita * _speed * TICK)
			return
		if wreck != null and e.kind == Wreck.CAULKER:
			wreck.mend(e)
			return
		if wreck != null and wreck.rounds(e):
			return
		var stop: float = maxf(_contact_m, light - data.arresto_m) if "arresto_m" in data else data.get("si_ferma_m", _contact_m)
		if e.r > stop:
			e.r = maxf(stop, e.r - _pace(e) * e.pace * _speed * (1.0 - e.slow) * TICK)
			if e.r <= stop + EPSILON and _is_stopped(e):
				return
		var was_waiting := e.attack_t <= EPSILON
		e.attack_t -= TICK
		if e.attack_t > EPSILON:
			return
		if e.r <= stop + EPSILON:
			e.attack_t = next_wait(e.attack_t, data.intervallo_s, was_waiting)
			_hit_tower(e)
		else:
			e.attack_t = 0.0


func _make_combat() -> Combat:
	return super() if state.duel != &"" else FastCombat.new(state, RoundGen.generate(state))
