class_name Abilities
extends RefCounted
## Quanto valgono adesso abilità, crescita e passive dei personaggi, carte e potenziamenti compresi.
## Le usano il combattimento e le schede: nessuno dei due rifà questi conti da solo.

## Le sincronie che riempiono le barre dei loro due, dovunque siano.
const BAR_CARDS: Array[StringName] = [&"nome_sulla_lapide", &"cimitero_di_mare", &"sepolti_al_buio"]


## Le fasce di un personaggio: la sua e, solo mentre combatte, quella che gli dà la carta. Chi ha il Centro ha anche
## quella che ne fa le veci, vedi Bands.stand_in().
static func home_bands(s: RunState, id: StringName) -> Array[StringName]:
	var bands: Array[StringName] = [Db.character(id).fascia]
	if id == s.active() and s.char_card != &"" and "anche" in Db.card(s.char_card):
		bands.append(Db.card(s.char_card).anche)
	if &"centro" in bands:
		var stand_in := Bands.stand_in(s)
		if stand_in != &"" and stand_in not in bands:
			bands.append(stand_in)
	return bands


## Bonus al danno di chi combatte contro chi si trova in questa fascia: 0.3 = +30%.
static func home_damage(s: RunState, band: StringName) -> float:
	return Db.rules().fasce.bonus_danno * s.light_strength() if band in home_bands(s, s.active()) else 0.0


## Vero se la barra di chi combatte non può salire: nessuna delle sue fasce è tra quelle accese, non c'è una carta che ai
## suoi due la riempie anche da fuori, e non è la Pescata, che sale con ogni scatto colto. Il buio c'è con ogni luce.
static func is_bar_still(s: RunState, lit: Array[StringName]) -> bool:
	if Db.character(s.active()).crescita.id == &"pescata":
		return false
	if Bands.DARK in home_bands(s, s.active()):
		return false
	return not BAR_CARDS.any(func(id: StringName) -> bool: return s.synergy_on(id) and s.active() in Db.card(id).di) \
			and not home_bands(s, s.active()).any(func(band: StringName) -> bool: return band in lit)


## Vero se il personaggio aiuta chi combatte: è di supporto, e la luce scelta accende la sua fascia, se non è il buio.
static func is_passive_on(s: RunState, id: StringName) -> bool:
	return id in s.char_order and id != s.active() \
			and (helping_band(s, id) == Bands.DARK or helping_band(s, id) in Bands.lit_in(s.light_mode))


## La fascia in cui un personaggio aiuta: la sua, o quella che ne fa le veci.
static func helping_band(s: RunState, id: StringName) -> StringName:
	var band: StringName = Db.character(id).fascia
	var stand_in := Bands.stand_in(s) if band == &"centro" else &""
	return band if stand_in == &"" else stand_in


## Ogni quanti secondi scatta la Fossa: la barra delle Anime accorcia l'attesa.
static func fossa_wait_s(s: RunState) -> float:
	var data := Db.character(&"becchino")
	return lerpf(data.abilita.attesa_s, data.crescita.attesa_s, s.growth[&"becchino"])


static func fossa_targets(s: RunState) -> int:
	var count: int = Db.card(&"fossa_comune").nemici if s.has_card(&"fossa_comune") \
			else Db.character(&"becchino").abilita.nemici
	return count + Db.hero_upgrade(&"fossa_profonda").nemici * s.hero_level(&"fossa_profonda")


static func fossa_duration_s(s: RunState, on_boss: bool) -> float:
	var ability: Dictionary = Db.character(&"becchino").abilita
	if on_boss:
		return ability.durata_boss_s
	return ability.durata_s + (Db.card(&"fossa_comune").durata_extra_s if s.has_card(&"fossa_comune") else 0.0) \
			+ Db.hero_upgrade(&"fossa_profonda").durata_s * s.hero_level(&"fossa_profonda")


## Quanto riempie la barra delle Anime ogni morte nella fascia del Becchino, con la forza della luce.
static func anime_per_death(s: RunState) -> float:
	return s.light_strength() * (Db.character(&"becchino").crescita.per_morte
			+ Db.hero_upgrade(&"anime_inquiete").per_morte * s.hero_level(&"anime_inquiete"))


## Quanto riempie la barra delle Visioni ogni colpo di seguito nella fascia della Veggente.
static func visioni_per_hit(s: RunState) -> float:
	return s.light_strength() * Db.character(&"veggente").crescita.per_colpo


## Quanto la riempie ogni morte nella fascia della Veggente di un nemico che lei ha colpito.
static func visioni_per_death(s: RunState) -> float:
	return s.light_strength() * Db.character(&"veggente").crescita.per_morte


## Quanto riempie la barra di Veglia ogni morte nella fascia del Guardiano.
static func veglia_per_death(s: RunState) -> float:
	var by_card: float = Db.card(&"turno_di_notte").moltiplicatore if s.has_card(&"turno_di_notte") else 1.0
	return s.light_strength() * Db.character(&"guardiano").crescita.per_morte * by_card


## Quanta salute ripara la Sutura per ogni nemico ucciso: la barra la porta fino al doppio.
static func suture_repair(s: RunState) -> float:
	var data := Db.character(&"cerusico")
	return (data.abilita.ripara + Db.hero_upgrade(&"filo_doppio").ripara * s.hero_level(&"filo_doppio")) \
			* (1.0 + data.crescita.bonus_sutura * s.growth[&"cerusico"])


## Quanta ne ripara al massimo in un round.
static func suture_cap(s: RunState) -> float:
	var cap: float = Db.character(&"cerusico").abilita.tetto \
			+ Db.hero_upgrade(&"filo_doppio").tetto * s.hero_level(&"filo_doppio")
	return cap * (Db.card(&"emostasi").moltiplicatore if s.has_card(&"emostasi") else 1.0)


## Quanto si riempie al secondo la barra di Quiete, finché nel Cuore non c'è nessuno.
static func quiete_per_s(s: RunState) -> float:
	return s.light_strength() * (Db.character(&"cerusico").crescita.al_secondo
			+ Db.hero_upgrade(&"sangue_freddo").al_secondo * s.hero_level(&"sangue_freddo"))


## Quanta salute al secondo ripara il Rattoppo, finché nel Cuore non c'è nessuno.
static func patch_per_s(s: RunState) -> float:
	return Db.character(&"cerusico").passiva.al_secondo * passive_multiplier(s, &"cerusico")


## Quanta ne ripara al massimo in un round. Voci nella nebbia alza anche il tetto.
static func patch_cap(s: RunState) -> float:
	return Db.character(&"cerusico").passiva.tetto \
			* (Db.card(&"voci_nella_nebbia").moltiplicatore_passive if s.has_card(&"voci_nella_nebbia") else 1.0)


## Il tetto di tutte le riparazioni in combattimento di un round, messe insieme.
static func repair_cap(s: RunState) -> float:
	return Db.card(&"emostasi").tetto_unico if s.has_card(&"emostasi") else Db.rules().limiti.riparazione


## Ogni quanti secondi si ricarica l'amo: la barra della Pescata accorcia l'attesa.
static func hook_wait_s(s: RunState) -> float:
	var data := Db.character(&"pescatore")
	return maxf(data.abilita.attesa_min_s,
			data.abilita.attesa_s + (data.crescita.attesa_s - data.abilita.attesa_s) * s.growth[&"pescatore"]
			- Db.hero_upgrade(&"lenza_corta").attesa_s * s.hero_level(&"lenza_corta"))


static func hook_count(s: RunState) -> int:
	return Db.card(&"due_ami").ami if s.has_card(&"due_ami") else 1


## Per quanto l'amo tiene un nemico, `caught` se l'ha colto mentre scattava.
static func hook_s(s: RunState, on_boss: bool, caught: bool) -> float:
	var ability: Dictionary = Db.character(&"pescatore").abilita
	return ability[("durata" if caught else "a_vuoto") + ("_boss_s" if on_boss else "_s")] + longer_hold_s(s, on_boss)


## Fin dove l'amo tira chi pesca nel buio, in metri dal faro: appena dentro la luce, se è più corta.
static func hook_to_m(light: float) -> float:
	var ability: Dictionary = Db.character(&"pescatore").abilita
	return minf(ability.fino_a_m, light - ability.dentro_m)


## Quanto riempie la barra della Pescata ogni creatura tirata fuori dal buio.
static func pescata_per_catch(s: RunState) -> float:
	return s.light_strength() * Db.character(&"pescatore").crescita.per_pescato


## Quanto dura in più ogni blocco con Fondale molle.
static func longer_hold_s(s: RunState, on_boss: bool) -> float:
	if not s.has_card(&"fondale_molle") or not s.synergy_on(&"fondale_molle"):
		return 0.0
	return Db.card(&"fondale_molle").durata_extra_boss_s if on_boss else Db.card(&"fondale_molle").durata_extra_s


## Quanto riempie la barra della Pescata ogni scatto colto dall'amo.
static func pescata_per_snap(s: RunState) -> float:
	return s.light_strength() * (Db.character(&"pescatore").crescita.per_scatto
			+ Db.hero_upgrade(&"mani_callose").per_scatto * s.hero_level(&"mani_callose"))


## Quanto la riempie ogni colpo di fiocina nella fascia del Pescatore.
static func pescata_per_hit(s: RunState) -> float:
	return s.light_strength() * Db.character(&"pescatore").crescita.per_colpo


## Per quanto la Rete tiene chi entra nella sua fascia, entro il limite del gioco.
static func net_s(s: RunState, on_boss: bool) -> float:
	var passive: Dictionary = Db.character(&"pescatore").passiva
	var limits: Dictionary = Db.rules().limiti
	return minf(limits.rete_boss_s if on_boss else limits.rete_s,
			(passive.durata_boss_s if on_boss else passive.durata_s) * passive_multiplier(s, &"pescatore"))


## La parte della salute massima che la Rete toglie, entro il limite del gioco.
static func net_share(s: RunState, on_boss: bool) -> float:
	var passive: Dictionary = Db.character(&"pescatore").passiva
	var limits: Dictionary = Db.rules().limiti
	return minf(limits.rete_salute_boss if on_boss else limits.rete_salute,
			(passive.quota_salute_boss if on_boss else passive.quota_salute) * passive_multiplier(s, &"pescatore"))


## Quanto resta spenta la lampada quando il Cieco la spegne.
static func lamp_off_s(s: RunState) -> float:
	return Db.character(&"cieco").abilita.durata_s + (Db.card(&"notte_lunga").durata_s if s.has_card(&"notte_lunga") else 0.0)


## Quanto deve restare accesa prima che si possa rispegnere: la barra del Silenzio accorcia l'attesa.
static func lamp_wait_s(s: RunState) -> float:
	var data := Db.character(&"cieco")
	return data.abilita.attesa_s + (data.crescita.attesa_s - data.abilita.attesa_s) * s.growth[&"cieco"] \
			- Db.hero_upgrade(&"stoppino_bagnato").attesa_s * s.hero_level(&"stoppino_bagnato")


## Fino a quanti metri dal faro sente il Cieco. Oltre la luce sente sempre un po', anche quando la luce arriva lontano:
## senza, con la Larga e la Lente non gli resterebbe buio.
static func hearing_m(s: RunState, light: float) -> float:
	var data := Db.character(&"cieco")
	var ear: float = maxf(data.sente_m, light + data.oltre_luce_m if light > 0.0 else 0.0)
	return ear + (Db.card(&"udito_fine").sente_m if s.has_card(&"udito_fine") else 0.0)


## Per quanto la luce scelta moltiplica il Silenzio: al contrario di tutte le altre barre, più luce più in fretta.
static func silence_by_light(s: RunState) -> float:
	return Db.character(&"cieco").crescita[s.light_mode]


## Quanto riempie la barra del Silenzio ogni morte nel buio.
static func silence_per_death(s: RunState) -> float:
	return silence_by_light(s) * (Db.character(&"cieco").crescita.per_morte
			+ Db.hero_upgrade(&"abitudine").per_morte * s.hero_level(&"abitudine"))


## Di quanti metri oltre la luce fa colpire chi combatte il Cieco che aiuta, entro il limite del gioco.
static func pointing_m(s: RunState) -> float:
	return minf(Db.rules().limiti.dito_m, Db.character(&"cieco").passiva.oltre_luce_m * passive_multiplier(s, &"cieco"))


## Bonus al danno dato dai potenziamenti di chi è attivo.
static func hero_damage(s: RunState) -> float:
	var total := 0.0
	for id in Db.hero_upgrades_of(s.active()):
		total += Db.hero_upgrade(id).get("bonus_danno", 0.0) * s.hero_level(id)
	return total


## Bonus al danno dato dalla barra: 0.2 = +20%.
static func growth_damage(s: RunState, id: StringName) -> float:
	return Db.character(id).crescita.bonus_danno * s.growth[id]


## Bonus al danno per ogni colpo di seguito di Fissare.
static func focus_per_hit(s: RunState) -> float:
	var per_hit: float = Db.card(&"sguardo_lungo").per_colpo if s.has_card(&"sguardo_lungo") \
			else Db.character(&"veggente").abilita.per_colpo
	return per_hit + Db.hero_upgrade(&"pupilla_fissa").per_colpo * s.hero_level(&"pupilla_fissa")


## Quota del bonus di Fissare che resta cambiando bersaglio, con il livello che Memoria ha adesso.
static func focus_kept(s: RunState) -> float:
	return focus_kept_at(s, s.hero_level(&"memoria"))


## La stessa quota con Memoria a un altro livello.
static func focus_kept_at(s: RunState, level: int) -> float:
	var memory := Db.hero_upgrade(&"memoria")
	var by_card: float = Db.card(&"terzo_occhio").quota_mantenuta if s.has_card(&"terzo_occhio") else 0.0
	return minf(memory.quota_max, by_card + memory.quota_mantenuta * level)


## Bonus al danno di Lama di luce per ognuno dei nemici in fila, quando sono `in_line`.
static func blade_damage(s: RunState, in_line: int) -> float:
	var per_enemy: float = Db.character(&"guardiano").abilita.per_nemico \
			+ Db.hero_upgrade(&"fuoco_vivo").per_nemico * s.hero_level(&"fuoco_vivo")
	return per_enemy * maxi(0, in_line - 1)


## Quanto è largo per lato il raggio del Guardiano.
static func beam_half_width_m(s: RunState) -> float:
	var half: float = Db.character(&"guardiano").mezza_larghezza_m \
			+ Db.hero_upgrade(&"raggio_lungo").mezza_larghezza_m * s.hero_level(&"raggio_lungo")
	return half * (Db.card(&"cristallo").moltiplicatore_larghezza if s.has_card(&"cristallo") else 1.0)


## Quanti nemici in fila colpisce al massimo il raggio del Guardiano.
static func beam_targets(s: RunState) -> int:
	var data := Db.character(&"guardiano")
	var count: int = data.nemici + floori(data.crescita.nemici_extra * s.growth[&"guardiano"])
	if s.has_card(&"cristallo"):
		count += Db.card(&"cristallo").nemici_extra
	return count + Db.hero_upgrade(&"raggio_lungo").nemici_extra * s.hero_level(&"raggio_lungo")


## Per quanto le Mani dalla terra tengono chi entra nella loro fascia, entro il limite del gioco.
static func hands_s(s: RunState, on_boss: bool) -> float:
	var passive: Dictionary = Db.character(&"becchino").passiva
	return minf(Db.rules().limiti.mani_s,
			(passive.durata_boss_s if on_boss else passive.durata_s) * passive_multiplier(s, &"becchino"))


## Di quanto la Risacca spinge via chi entra nella sua fascia, entro il limite del gioco.
static func push_m(s: RunState, on_boss: bool) -> float:
	var passive: Dictionary = Db.character(&"guardiano").passiva
	return minf(Db.rules().limiti.risacca_m,
			(passive.spinta_boss_m if on_boss else passive.spinta_m) * passive_multiplier(s, &"guardiano"))


## Danno in più subìto dato dalla passiva, entro il limite del gioco.
static func passive_vulnerability(s: RunState, id: StringName) -> float:
	return minf(Db.rules().limiti.danno_subito, Db.character(id).passiva.danno_subito * passive_multiplier(s, id))


## Vero se la passiva è arrivata al limite del gioco: rafforzarla ancora non cambia nulla.
static func is_passive_capped(s: RunState, id: StringName, on_boss: bool) -> bool:
	var limits: Dictionary = Db.rules().limiti
	match id:
		&"becchino":
			return hands_s(s, on_boss) >= limits.mani_s - Combat.EPSILON
		&"guardiano":
			return push_m(s, on_boss) >= limits.risacca_m - Combat.EPSILON
		&"cerusico":
			# Il suo limite è quanto ripara in un round, non quanto in fretta.
			return false
		&"pescatore":
			return net_s(s, on_boss) >= (limits.rete_boss_s if on_boss else limits.rete_s) - Combat.EPSILON
		&"cieco":
			return pointing_m(s) >= limits.dito_m - Combat.EPSILON
	return passive_vulnerability(s, id) >= limits.danno_subito - Combat.EPSILON


## Rallentamento di Ultimo metro nel Cuore.
static func last_metre_slow(s: RunState) -> float:
	return Db.card(&"ultimo_metro").rallentamento * s.light_strength()


## Rallentamento di Luce pulita sul Bordo.
static func clean_light_slow(s: RunState) -> float:
	return Db.card(&"luce_pulita").rallentamento * s.light_strength()


## Rallentamento di Acque ferme nel Centro.
static func still_water_slow(s: RunState) -> float:
	return Db.card(&"acque_ferme").rallentamento * s.light_strength()


## Quanto è rafforzata una passiva: la barra e le carte, per la forza della luce.
static func passive_multiplier(s: RunState, id: StringName) -> float:
	return s.passive_power(id) * s.light_strength()
