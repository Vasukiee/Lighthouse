class_name Abilities
extends RefCounted
## Quanto valgono adesso abilità, crescita e passive dei personaggi, carte e potenziamenti compresi.
## Le usano il combattimento e le schede: nessuno dei due rifà questi conti da solo.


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


## Entro quanti metri dal faro una morte vale per le Anime.
static func anime_radius_m(s: RunState) -> float:
	return Db.card(&"fame_di_terra").raggio_m if s.has_card(&"fame_di_terra") \
			else Db.character(&"becchino").crescita.raggio_m


## Quanto riempie la barra delle Anime ogni morte utile.
static func anime_per_death(s: RunState) -> float:
	return Db.character(&"becchino").crescita.per_morte \
			+ Db.hero_upgrade(&"anime_inquiete").per_morte * s.hero_level(&"anime_inquiete")


## Bonus al danno dato dai potenziamenti di chi è attivo.
static func hero_damage(s: RunState) -> float:
	var total := 0.0
	for id in Db.hero_upgrades_of(s.active()):
		total += Db.hero_upgrade(id).get("bonus_danno", 0.0) * s.hero_level(id)
	return total


## Bonus al danno dato dalla barra: 0.2 = +20%.
static func growth_damage(s: RunState, id: StringName) -> float:
	return Db.character(id).crescita.get("bonus_danno", 0.0) * s.growth[id]


## Bonus alla velocità d'attacco dato dalla barra.
static func growth_speed(s: RunState, id: StringName) -> float:
	return Db.character(id).crescita.get("bonus_velocita", 0.0) * s.growth[id]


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


## Bonus al danno di Fuoco stretto con la luce regolata.
static func narrow_light_damage(s: RunState) -> float:
	var ability: Dictionary = Db.character(&"guardiano").abilita
	var extra: float = Db.hero_upgrade(&"fuoco_vivo").bonus_max * s.hero_level(&"fuoco_vivo")
	if s.has_card(&"stoppino_corto"):
		var card := Db.card(&"stoppino_corto")
		return (card.bonus_danno + extra) * inverse_lerp(ability.luce_larga_m, card.luce_min_m, s.light)
	return (ability.bonus_danno + extra) * inverse_lerp(ability.luce_larga_m, ability.luce_stretta_m, s.light)


## Quanti nemici in fila colpisce al massimo il raggio del Guardiano.
static func beam_targets(s: RunState) -> int:
	var data := Db.character(&"guardiano")
	var count: int = data.nemici + floori(data.crescita.nemici_extra * s.growth[&"guardiano"])
	if s.has_card(&"cristallo"):
		count += Db.card(&"cristallo").nemici_extra
	return count + Db.hero_upgrade(&"raggio_lungo").nemici_extra * s.hero_level(&"raggio_lungo")


## Quanto sale la barra di Disciplina a fine round.
static func disciplina_per_round(s: RunState) -> float:
	return Db.card(&"turno_di_notte").per_round if s.has_card(&"turno_di_notte") \
			else Db.character(&"guardiano").crescita.per_round


## Rallentamento dato dalla passiva, entro il limite del gioco.
static func passive_slow(s: RunState, id: StringName) -> float:
	return minf(Db.rules().limiti.rallentamento, Db.character(id).passiva.rallentamento * s.passive_power(id))


## Danno in più subìto dato dalla passiva, entro il limite del gioco.
static func passive_vulnerability(s: RunState, id: StringName) -> float:
	return minf(Db.rules().limiti.danno_subito, Db.character(id).passiva.danno_subito * s.passive_power(id))
