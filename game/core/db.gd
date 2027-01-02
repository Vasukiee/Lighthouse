class_name Db
extends RefCounted
## Legge e verifica i dati di gioco (res://data/*.json).
## Tutto ciò che restituisce è in sola lettura. Le percentuali sono frazioni: 0.3 = 30%.

const DATA_DIR := "res://data"
const KINDS: Array[StringName] = [
	&"personaggi", &"nemici", &"boss", &"potenziamenti", &"potenziamenti_eroe", &"carte",
	&"artefatti", &"obiettivi",
]
## Quanti livelli hanno i potenziamenti del faro e quelli dell'eroe.
const COST_COUNT := 5
const HERO_COST_COUNT := 3
## Quanti personaggi riguarda ogni tipo di carta.
const CARD_MEMBERS := {&"personaggio": 1, &"sincronia": 2, &"patto": 0}

## JSON legge ogni numero come float: questi campi tornano int, tutti gli altri restano float.
const INT_FIELDS: Array[String] = [
	"salute", "danno", "danno_minimo", "corazza", "costi", "olio", "recupero", "iniziale", "fine_round",
	"round_totali", "round_per_blocco", "round_senza_olio", "dal_round", "dal_colpo", "peso", "numero",
	"nemici", "nemici_extra", "figli", "gruppi", "tipi_max", "nuovi_max", "colpi_di_seguito",
	"colpi_fissare", "ogni_uccisi", "ai_round", "proposte", "valore_occhi", "uccisioni", "uccisioni_boss",
	"round", "patti", "notti", "dopo_sconfitte", "lune", "dispensa", "niente_mura", "volte",
	"vinci", "pesanti", "boss_pesanti", "senza_riserva", "larga_finale", "nessuna_nave", "navi_grandi", "ami",
	"mai_prima_del_round", "fase", "oblo", "lati", "rematori", "calafati", "mappe_vinte",
	"punti", "vittorie", "occhi_max",
]
## Campi che contengono id o nomi fissi: diventano StringName.
const NAME_FIELDS: Array[String] = [
	"id", "tipo", "di", "eroe", "figlio", "bersaglio", "fascia", "anche", "solo_con", "forma", "dimensione", "movimento",
	"disposizione", "eroi", "premio", "obbligati", "turni_decisi", "boss", "insieme", "branco", "luce_fissa",
]

const CREATURE_FIELDS: Array[String] = [
	"salute", "velocita", "danno", "intervallo_s", "olio", "valore_occhi", "occhi",
]
const REQUIRED := {
	&"personaggi": ["danno", "colpi_s", "bersaglio", "fascia", "abilita", "crescita", "passiva"],
	&"nemici": CREATURE_FIELDS,
	&"boss": CREATURE_FIELDS,
	&"potenziamenti": ["costi"],
	&"potenziamenti_eroe": ["eroe", "costi"],
	&"carte": ["tipo", "di"],
	&"artefatti": [],
	&"obiettivi": ["nascosto"],
}
const DUEL_FIELDS: Array[String] = [
	"luce_m", "silenzio_s", "fuori_momento", "salute_dopo_sconfitta", "recupero_veglia", "probabilita", "aumento", "rivincita", "olio",
	"valore_occhi", "suggerimento_dopo_s", "suggerimento_s", "suggerimento_chiaro_s",
]
## Le mosse dei boss, vedi BossMoves: ogni boss ne ha una.
const BOSS_MOVES := {
	"torna": ["sotto_salute", "da_m", "velocita", "lato_gradi"],
	"fiato": ["dura_s", "quota", "danno_subito"],
	"divide": ["volte", "apertura_gradi", "forza"],
	"affonda": ["sotto_salute", "oblo", "oblo_s", "largo_m"],
	"canta": ["ogni_s", "dura_s", "quota_salute", "si_alza_s", "dietro_m", "largo_m"],
}
## Ciò che serve al Relitto e ai suoi, vedi Wreck. Di ogni ondata, il numero dei suoi ha due valori: al secondo blocco e al terzo.
const WRECK_FIELDS := {
	"boss.relitto": ["mai_prima_del_round", "lato_gradi", "si_ferma_m", "ombra_mezza_m", "ombra_da_m", "dietro_m", "sparsi_m",
			"fianco_m", "escono_a_m", "a_bordo_m", "ondate"],
	"nemici.rematore.strappo": ["ciclo_s", "scatto_s"],
	"nemici.calafato.ripara": ["al_secondo", "tetto", "prua_m"],
}
const WAVE_FIELDS: Array[String] = ["fase", "rematori", "calafati"]
const EYE_FIELDS: Array[String] = ["colore", "forma", "numero", "dimensione", "movimento", "disposizione"]
## Servono solo ai nemici estratti nei round, non a quelli generati da altri.
const DRAWN_FIELDS: Array[String] = ["dal_round", "peso", "limitato", "garantito"]
const RULE_FIELDS := {
	"partita": ["round_totali", "round_per_blocco"],
	"faro": ["salute", "recupero"],
	"olio": ["iniziale", "fine_round"],
	"luce": ["comparsa_m", "bordo_m", "effettiva_min_m", "modi"],
	"fasce": ["cuore_m", "bordo_m", "bonus_danno", "spinta_m_s"],
	"crescita": ["bonus_per_round", "passiva_piena"],
	"limiti": [
		"moltiplicatore_colpo", "danno_subito", "rallentamento", "mani_s", "risacca_m", "risacca_fino_a_m",
		"riparazione", "rete_s", "rete_boss_s", "rete_salute", "rete_salute_boss", "dito_m",
	],
	"nemici": ["crescita_salute", "contatto_m"],
	"mare": ["per_punto", "pesi", "coppie", "vittorie", "altro_ordine", "occhi_max", "per_occhio"],
	"boss": ["moltiplicatori_salute"],
	"composizione": [
		"base", "per_round", "quota_con_boss", "gruppi", "pausa_gruppi_s", "durata_gruppo_s",
		"ventaglio_gradi", "tipi_max", "nuovi_max", "quota_limitati",
	],
	"marea": ["inizio_s", "danno_s", "aumento", "aumento_ogni_s"],
	"bestiario": ["uccisioni", "uccisioni_boss"],
	"artefatti": ["ai_round", "proposte", "sotto_salute", "lascia"],
	"campagna": ["notti", "scorta", "boss_insieme", "esperto"],
}
## Le luci tra cui si sceglie, dalla più stretta alla più larga, e cosa dice ognuna.
const LIGHT_MODES: Array[StringName] = [&"stretta", &"media", &"larga"]
const LIGHT_MODE_FIELDS: Array[String] = ["raggio_m", "forza"]
## I numeri di abilità, crescite e passive, per id.
const TRAIT_FIELDS := {
	"abilita": {
		&"fossa": ["attesa_s", "durata_s", "durata_boss_s", "nemici"],
		&"fissare": ["per_colpo", "bonus_max"],
		&"lama_di_luce": ["per_nemico"],
		&"sutura": ["ripara", "tetto"],
		&"amo": [
			"attesa_s", "attesa_min_s", "durata_s", "durata_boss_s", "a_vuoto_s", "a_vuoto_boss_s", "fiato_s", "appeso", "scatto_s",
			"tira_s", "fino_a_m", "dentro_m",
		],
		&"spegni": ["attesa_s", "durata_s"],
	},
	"crescita": {
		&"anime": ["per_morte", "bonus_danno", "attesa_s"],
		&"visioni": ["per_colpo", "dal_colpo", "per_morte", "bonus_danno"],
		&"veglia": ["per_morte", "bonus_danno", "nemici_extra"],
		&"quiete": ["al_secondo", "bonus_danno", "bonus_sutura"],
		&"pescata": ["per_scatto", "per_pescato", "per_colpo", "bonus_danno", "attesa_s"],
		&"silenzio": ["per_morte", "bonus_danno", "attesa_s", "stretta", "media", "larga"],
	},
	"passiva": {
		&"mani": ["durata_s", "durata_boss_s"],
		&"marchio": ["danno_subito"],
		&"risacca": ["spinta_m", "spinta_boss_m", "vicino_m"],
		&"rattoppo": ["al_secondo", "tetto"],
		&"rete": ["durata_s", "durata_boss_s", "quota_salute", "quota_salute_boss"],
		&"dito": ["oltre_luce_m"],
	},
}
const CARD_FIELDS := {
	&"doppia_pala": ["nemici_extra", "quota_danno"],
	&"fame_di_terra": ["anche"],
	&"fossa_comune": ["nemici", "durata_extra_s"],
	&"terzo_occhio": ["quota_mantenuta"],
	&"sguardo_lungo": ["per_colpo"],
	&"presagio": ["anche"],
	&"cristallo": ["nemici_extra", "moltiplicatore_larghezza"],
	&"stoppino_corto": ["anche"],
	&"turno_di_notte": ["moltiplicatore"],
	&"emostasi": ["moltiplicatore", "tetto_unico"],
	&"ricucire": ["anche"],
	&"mano_ferma": ["nemici_extra", "quota_danno"],
	&"epitaffio": ["colpi_di_seguito", "danno", "raggio_m"],
	&"nome_sulla_lapide": ["colpi_di_seguito", "barra"],
	&"fossa_luminosa": ["danno_subito"],
	&"ultimo_metro": ["rallentamento"],
	&"faro_puntato": ["colpi_fissare", "bonus_danno", "solo_chi_combatte"],
	&"occhio_nel_buio": ["oltre_luce_m", "solo_chi_combatte"],
	&"terra_di_sutura": ["ripara"],
	&"ossa_e_filo": [],
	&"diagnosi": ["colpi_di_seguito", "ripara"],
	&"sangue_amaro": ["sotto_salute", "danno_subito"],
	&"marea_calma": ["bonus_velocita", "solo_chi_combatte"],
	&"luce_pulita": ["rallentamento"],
	&"olio_nero": ["bonus_danno"],
	&"debito": ["olio", "round_senza_olio"],
	&"notte_corta": ["meno_salute", "piu_velocita"],
	&"voci_nella_nebbia": ["moltiplicatore_passive", "meno_danno"],
	&"vetro_incrinato": ["bonus_velocita", "meno_salute_max"],
	&"occhi_chiusi": ["salute", "ogni_uccisi"],
	&"falo": ["olio", "piu_nemici"],
	&"roba_altrui": ["olio", "valore_occhi", "salute", "cresce", "fortuna", "agguato", "piu_nemici"],
	&"fiocina_passante": ["quota"],
	&"due_ami": ["ami"],
	&"acque_basse": ["anche"],
	&"fondale_molle": ["durata_extra_s", "durata_extra_boss_s"],
	&"cimitero_di_mare": ["barra"],
	&"acque_ferme": ["rallentamento"],
	&"sangue_nell_acqua": ["sotto_salute", "danno_subito"],
	&"strappo": ["spinta_m", "spinta_boss_m"],
	&"acqua_nera": ["rallentamento", "oltre_luce_m"],
	&"pescato_fresco": ["ripara"],
	&"cima_di_salvataggio": ["durata_s", "durata_boss_s"],
	&"udito_fine": ["sente_m"],
	&"penombra": ["anche"],
	&"notte_lunga": ["durata_s"],
	&"sepolti_al_buio": ["barra"],
	&"passi_nel_fango": ["durata_s", "durata_boss_s"],
	&"sguardo_cieco": ["danno_subito"],
	&"voci_lontane": ["quota_salute", "quota_salute_boss"],
	&"lume_basso": ["stretta", "media"],
	&"prima_del_raggio": ["fino_a_m", "solo_con"],
	&"bende_nere": ["ripara"],
	&"notte_quieta": ["al_secondo", "tetto"],
	&"pesca_notturna": ["olio", "ogni_uccisi"],
	&"passi_in_corsa": ["danno_subito"],
}
const HERO_UPGRADE_FIELDS := {
	&"pala_affilata": ["bonus_danno"],
	&"fossa_profonda": ["durata_s", "nemici"],
	&"anime_inquiete": ["per_morte"],
	&"sguardo_ardente": ["bonus_danno"],
	&"pupilla_fissa": ["per_colpo"],
	&"memoria": ["quota_mantenuta", "quota_max"],
	&"lampada_rovente": ["bonus_danno"],
	&"raggio_lungo": ["nemici_extra", "mezza_larghezza_m"],
	&"fuoco_vivo": ["per_nemico"],
	&"bisturi_affilato": ["bonus_danno"],
	&"filo_doppio": ["ripara", "tetto"],
	&"sangue_freddo": ["al_secondo"],
	&"punta_dentata": ["bonus_danno"],
	&"lenza_corta": ["attesa_s"],
	&"mani_callose": ["per_scatto"],
	&"orecchio_teso": ["bonus_danno"],
	&"stoppino_bagnato": ["attesa_s"],
	&"abitudine": ["per_morte"],
}
const ARTIFACT_FIELDS := {
	&"campana": ["spinta_m", "spinta_boss_m"],
	&"razzo": ["durata_s", "oltre_luce_m"],
	&"cassa_di_sale": ["durata_s", "rallentamento"],
	&"lanterna_rossa": ["durata_s"],
	&"catrame": ["salute"],
	&"ampolla": ["durata_s", "raggio_m"],
}
## I numeri degli obiettivi che ne hanno.
const ACHIEVEMENT_FIELDS := {
	&"prima_campana": ["round"],
	&"tre_firme": ["patti"],
	&"filo_di_fumo": ["salute"],
	&"fila_indiana": ["nemici"],
	&"tutti_dentro": ["nemici"],
	&"mietitura": ["uccisioni", "secondi"],
}
const AID_FIELDS: Array[String] = ["salute", "olio", "dopo_sconfitte"]
const MAP_FIELDS: Array[String] = ["eroi", "boss", "da", "a", "regole", "sfide", "premio"]
const MAP_CHALLENGES: Array[String] = ["vinci", "pesanti", "boss_pesanti", "senza_riserva", "larga_finale", "nessuna_nave", "navi_grandi"]
## Le regole delle mappe: quelle che ci sono o non ci sono, e quelle con una quantità. In più valgono `branco` e `navi`.
const MAP_FLAGS: Array[String] = ["occhi_falsi", "centro_vicino"]
const MAP_AMOUNTS: Array[String] = ["due_ondate", "luce_a_pagamento"]
## Ciò che serve alle navi al largo, vedi Ships: quantità, e per ogni livello un valore.
const SHIP_AMOUNTS: Array[String] = ["olio", "valore_occhi", "salute", "cresce", "ultimo"]
const SHIP_LEVELS: Array[String] = ["bottino", "rematori", "agguato", "piu_nemici"]
const NIGHT_FIELDS: Array[String] = ["eroi", "boss", "da", "a", "esperto", "lune", "regole"]
## Le regole speciali di una notte che ci sono o non ci sono: valgono solo true. Quelle con un valore le conosce
## _is_rule_possible().
const NIGHT_FLAGS: Array[String] = [
	"niente_artefatti", "nebbia_fitta", "senza_patti", "un_solo_lato",
]
const NIGHT_RULES: Array[String] = [
	"branco", "luce_fissa", "niente_mura", "dispensa", "faro_ferito", "turni_decisi", "tutti_insieme",
]
const MAX_MOONS := 5
## Fin dove possono crescere i nemici comuni di una notte, in round della partita libera.
const MAX_LEVEL := 30
## Tra quanto e quanto può moltiplicare la salute dei nemici una squadra, o una partita, in Esperto.
const EXPERT_HEALTH := Vector2(0.4, 2.0)
const TEXTS := {
	&"personaggi": ["nome", "ruolo", "abilita", "crescita", "passiva"],
	&"nemici": ["nome", "aspetto", "comportamento", "storia"],
	&"boss": ["nome", "aspetto", "comportamento", "storia"],
	&"potenziamenti": ["nome", "effetto"],
	&"potenziamenti_eroe": ["nome", "effetto"],
	&"carte": ["nome", "effetto"],
	&"artefatti": ["nome", "effetto", "inutile"],
	&"obiettivi": ["nome", "come"],
}

static var _original: Dictionary = _load_all()
static var _data: Dictionary = _original
static var _ids: Dictionary = _collect_ids()
## Notti e boss come sono in Esperto, ricavati da `_expert_source`: finché i dati sono quelli non si rifanno.
static var _expert: Dictionary = {}
static var _expert_source: Dictionary = {}
## Le notti già cercate, da `_nights_source`: una partita le chiede a ogni passo.
static var _nights: Dictionary[int, Dictionary] = {}
static var _nights_source: Dictionary = {}
static var _placeholder := RegEx.create_from_string("\\{([^}%#]+)([%#]?)\\}")


static func rules() -> Dictionary:
	return _data[&"regole"]


static func character(id: StringName) -> Dictionary:
	return _entry(&"personaggi", id)


static func enemy(id: StringName) -> Dictionary:
	return _entry(&"nemici", id)


static func boss(id: StringName) -> Dictionary:
	return _entry(&"boss", id)


## Dove stanno i testi di un nemico, di un boss o di una Nemesi: "nemici.larva", "boss.banco", "nemesi.lungo".
static func creature_path(kind: StringName) -> String:
	if kind in nemesis_ids():
		return "nemesi.%s" % kind
	return "%s.%s" % [&"boss" if kind in ids(&"boss") else &"nemici", kind]


static func upgrade(id: StringName) -> Dictionary:
	return _entry(&"potenziamenti", id)


static func hero_upgrade(id: StringName) -> Dictionary:
	return _entry(&"potenziamenti_eroe", id)


## Vero se questo personaggio arriva solo a campagna finita: fino ad allora niente deve dire che c'è. Non ha una Nemesi.
static func is_late(character_id: StringName) -> bool:
	return character(character_id).get("dopo_campagna", false)


## Quante mappe diverse bisogna aver vinto perché arrivi, oltre alla campagna: 0 se basta quella.
static func maps_for(character_id: StringName) -> int:
	return character(character_id).get("mappe_vinte", 0)


## I personaggi che ci sono dall'inizio.
static func first_heroes() -> Array[StringName]:
	return ids(&"personaggi").filter(func(id: StringName) -> bool: return not is_late(id))


## I boss della campagna. Gli altri arrivano solo nella partita libera.
static func first_bosses() -> Array[StringName]:
	return ids(&"boss").filter(func(id: StringName) -> bool:
		return "mai_prima_del_round" not in boss(id) and not boss(id).get("solo_partita_libera", false))


## I potenziamenti di un personaggio, nell'ordine del file.
static func hero_upgrades_of(character_id: StringName) -> Array[StringName]:
	return ids(&"potenziamenti_eroe").filter(func(id: StringName) -> bool: return hero_upgrade(id).eroe == character_id)


static func card(id: StringName) -> Dictionary:
	return _entry(&"carte", id)


static func artifact(id: StringName) -> Dictionary:
	return _entry(&"artefatti", id)


static func achievement(id: StringName) -> Dictionary:
	return _entry(&"obiettivi", id)


## Una notte della campagna, da 1 in su, anche in Esperto, o la mappa con quel numero. Si legge attraverso Nights.
static func night(number: int) -> Dictionary:
	if not is_same(_nights_source, _data):
		_nights_source = _data
		_nights = {}
	if number not in _nights:
		_nights[number] = _find_night(number)
	return _nights[number]


static func _find_night(number: int) -> Dictionary:
	if Maps.is_map(number):
		return map(Maps.id_of(number))
	if Expert.is_on(number):
		return _as_expert(&"notti", StringName(str(Expert.base(number))))
	return _entry(&"notti", StringName(str(number)))


## Una Nemesi, vedi Duel. Non stanno tra i boss: cambierebbero semi, ordine dei boss e bestiario.
static func nemesis(id: StringName) -> Dictionary:
	return _entry(&"nemesi", id)


## Le regole comuni a tutti i duelli.
static func duel_rules() -> Dictionary:
	return _entry(&"nemesi", &"regole")


## Ciò che una notte ha solo in Esperto, vedi Expert.health() ed Expert.draw(): {squadre, partite}.
static func expert_night(number: int) -> Dictionary:
	return _data[&"esperto"][str(number)]


static func expert_boss(id: StringName) -> Dictionary:
	return _as_expert(&"boss", id)


## Una voce con sopra ciò che ha scritto sotto `esperto`.
static func _as_expert(kind: StringName, id: StringName) -> Dictionary:
	if not is_same(_expert_source, _data):
		_expert_source = _data
		_expert = {}
	var key := "%s.%s" % [kind, id]
	if key not in _expert:
		var entry := _entry(kind, id).duplicate(true)
		_overlay(entry, entry.get("esperto", {}))
		_freeze(entry)
		_expert[key] = entry
	return _expert[key]


static func _overlay(entry: Dictionary, changes: Dictionary) -> void:
	for field: String in changes:
		if changes[field] is Dictionary:
			_overlay(entry[field], changes[field])
		else:
			entry[field] = changes[field]


static func map(id: StringName) -> Dictionary:
	return _entry(&"mappe", id)


static func map_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: String in _data[&"mappe"]:
		result.append(StringName(id))
	return result


static func nemesis_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: String in _data[&"nemesi"]:
		if id != "regole":
			result.append(StringName(id))
	return result


## Quelle della Veglia: solo le Nemesi dei primi eroi. Chi arriva dopo non la richiude a chi l'ha già aperta.
static func vigil_ids() -> Array[StringName]:
	return nemesis_ids().filter(func(id: StringName) -> bool: return not is_late(nemesis(id).eroe))


## La Nemesi di un eroe, &"" se non ce l'ha ancora.
static func nemesis_of(hero: StringName) -> StringName:
	for id in nemesis_ids():
		if nemesis(id).eroe == hero:
			return id
	return &""


static func night_count() -> int:
	return _data[&"notti"].size()


## Gli id di un gruppo di dati (vedi KINDS), nell'ordine del file.
static func ids(kind: StringName) -> Array[StringName]:
	return _ids[kind]


## Vero se questo testo c'è: per quelli che ha solo qualcuno.
static func has_text(key: String) -> bool:
	return key in _data[&"testi"]


## Un testo di testi.json. I segnaposto prendono il valore dai dati: {epitaffio.danno} diventa 10,
## {becchino.crescita.bonus_danno%} diventa 40%. Con # al posto di % il segno non si scrive: serve per i
## punti percentuali.
static func text(key: String) -> String:
	var texts: Dictionary = _data[&"testi"]
	if key not in texts:
		push_error("testo mancante: " + key)
		return key
	var result: String = texts[key]
	for found in _placeholder.search_all(result):
		result = result.replace(found.get_string(), _placeholder_value(found.get_string(1), found.get_string(2)))
	return result


## Tutto ciò che fa una carta, compreso il prezzo dei patti.
static func card_effect(id: StringName) -> String:
	var effect := text("carte.%s.effetto" % id)
	return effect + " " + text("carte.%s.prezzo" % id) if card(id).tipo == &"patto" else effect


## Un numero come si scrive in italiano: 0.5 diventa 0,5 e 10.0 diventa 10. Al massimo due decimali.
static func number(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".").replace(".", ",")


## Elenca i problemi trovati nei dati. Vuoto se è tutto a posto.
static func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	for section: String in RULE_FIELDS:
		var values: Dictionary = rules().get(section, {})
		if values.is_empty():
			problems.append("regole.%s: nessun valore" % section)
		_check_fields(values, RULE_FIELDS[section], "regole." + section, problems)
	_check_integers(rules(), "regole", problems)
	_check_light_modes(problems)
	for kind in KINDS:
		if ids(kind).is_empty():
			problems.append("%s: nessuna voce" % kind)
		for id in ids(kind):
			var entry := _entry(kind, id)
			var path := "%s.%s" % [kind, id]
			_check_fields(entry, REQUIRED[kind], path, problems)
			_check_integers(entry, path, problems)
			for field: String in TEXTS[kind]:
				if "%s.%s" % [path, field] not in _data[&"testi"]:
					problems.append("testi: manca %s.%s" % [path, field])
			if "occhi" in entry:
				_check_fields(entry.occhi, EYE_FIELDS, path + ".occhi", problems)
			if "figlio" in entry and entry.figlio not in ids(&"nemici"):
				problems.append("%s: nemico sconosciuto: %s" % [path, entry.figlio])
			if "arresto_m" in entry:
				_check_fields(entry, ["attesa_s"], path, problems)
	_check_boss_moves(problems)
	_check_wreck(problems)
	_check_drawn_enemies(problems)
	_check_traits(problems)
	_check_costs(problems)
	_check_cards(problems)
	_check_artifacts(problems)
	_check_nights(problems)
	_check_expert(problems)
	_check_maps(problems)
	_check_nemeses(problems)
	for id in ids(&"obiettivi"):
		_check_fields(achievement(id), ACHIEVEMENT_FIELDS.get(id, []), "obiettivi.%s" % id, problems)
	# Prova le squadre, quindi vuole che il resto sia a posto.
	if problems.is_empty():
		_check_sea(problems)
	return problems


## Cambia un valore fino al prossimo reset(). Esempio: "personaggi.becchino.danno".
static func override(path: String, value: Variant) -> void:
	var keys := path.split(".")
	var changed := _data.duplicate(true)
	var parent: Variant = changed
	for i in keys.size() - 1:
		parent = parent.get(keys[i]) if parent is Dictionary else null
	var field := keys[-1]
	if keys.size() < 2 or not parent is Dictionary or field not in parent:
		push_error("percorso sconosciuto: " + path)
		return
	var converted: Variant = _convert(value, field)
	if not _same_type(converted, parent[field]):
		push_error("tipo non valido: %s = %s" % [path, value])
		return
	parent[field] = converted
	_freeze(changed)
	_data = changed


## Torna ai valori dei file.
static func reset() -> void:
	_data = _original


## `path` comincia con l'id di una voce, senza il gruppo: gli id sono tutti diversi.
static func _placeholder_value(path: String, unit: String) -> String:
	var keys := path.split(".")
	var value: Variant = null
	for kind in KINDS:
		value = _data[kind].get(keys[0], value)
	for key in keys.slice(1):
		value = value.get(key) if value is Dictionary else null
	if not value is int and not value is float:
		push_error("segnaposto sconosciuto: " + path)
		return path
	return number(value * (1.0 if unit.is_empty() else 100.0)) + unit.trim_suffix("#")


static func _entry(kind: StringName, id: StringName) -> Dictionary:
	var table: Dictionary = _data[kind]
	if id not in table:
		push_error("%s: id sconosciuto: %s" % [kind, id])
		return {}
	return table[id]


static func _load_all() -> Dictionary:
	var all := {}
	for file: StringName in [&"regole", &"testi", &"notti", &"mappe", &"nemesi", &"esperto"] + KINDS:
		all[file] = _convert(_read(DATA_DIR.path_join(file + ".json")), "")
	# Il Relitto e i suoi stanno in un file loro, perché si misurano insieme.
	var crew: Dictionary = _convert(_read(DATA_DIR.path_join("relitto.json")), "")
	for id: String in crew:
		all[&"boss" if id == Wreck.SHIP else &"nemici"][id] = crew[id]
	_freeze(all)
	return all


static func _read(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		push_error("%s: non contiene un oggetto" % path)
		return {}
	return json.data


static func _collect_ids() -> Dictionary:
	var all := {}
	for kind in KINDS:
		var list: Array[StringName] = []
		for id: String in _original[kind]:
			list.append(StringName(id))
		list.make_read_only()
		all[kind] = list
	return all


## Dà a un valore il tipo previsto dal nome del suo campo.
static func _convert(value: Variant, field: String) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var result := {}
			for key: String in value:
				result[key] = _convert(value[key], key)
			return result
		TYPE_ARRAY:
			return _convert_array(value, field)
		TYPE_INT, TYPE_FLOAT:
			if field in INT_FIELDS:
				return int(value) if value == floorf(value) else value
			return float(value)
		TYPE_STRING:
			return StringName(value) if field in NAME_FIELDS else value
	return value


static func _convert_array(values: Array, field: String) -> Array:
	var items := values.map(func(item: Variant) -> Variant: return _convert(item, field))
	if field in NAME_FIELDS:
		return Array(items, TYPE_STRING_NAME, &"", null)
	if items.is_empty():
		return items
	# Un array con tipi misti resta senza tipo: sarà validate() a segnalarlo.
	var type := typeof(items[0])
	if items.all(func(item: Variant) -> bool: return typeof(item) == type):
		return Array(items, type, &"", null)
	return items


static func _same_type(a: Variant, b: Variant) -> bool:
	const NUMBERS := [TYPE_INT, TYPE_FLOAT]
	return typeof(a) == typeof(b) or (typeof(a) in NUMBERS and typeof(b) in NUMBERS)


static func _freeze(value: Variant) -> void:
	if value is Dictionary:
		for key: Variant in value:
			_freeze(value[key])
		value.make_read_only()
	elif value is Array:
		value.make_read_only()


static func _check_fields(entry: Dictionary, fields: Array, path: String, problems: PackedStringArray) -> void:
	for field: String in fields:
		if field not in entry:
			problems.append("%s: manca %s" % [path, field])


## Segnala i campi interi che contengono un numero con la virgola. Degli elenchi si occupa _check_costs().
static func _check_integers(entry: Dictionary, path: String, problems: PackedStringArray) -> void:
	for field: String in entry:
		var field_path := "%s.%s" % [path, field]
		if entry[field] is Dictionary:
			_check_integers(entry[field], field_path, problems)
		elif field in INT_FIELDS and entry[field] is float:
			problems.append(field_path + ": deve essere intero")


static func _check_light_modes(problems: PackedStringArray) -> void:
	var modes: Dictionary = rules().get("luce", {}).get("modi", {})
	for mode in LIGHT_MODES:
		_check_fields(modes.get(mode, {}), LIGHT_MODE_FIELDS, "regole.luce.modi.%s" % mode, problems)
	for mode: String in modes:
		if StringName(mode) not in LIGHT_MODES:
			problems.append("regole.luce.modi: luce sconosciuta: %s" % mode)


## `entry` ha la fascia nel campo `field`, se c'è.
static func _check_band(entry: Dictionary, field: String, path: String, problems: PackedStringArray) -> void:
	if field in entry and entry[field] not in Bands.ALL and (field != "fascia" or entry[field] != Bands.DARK):
		problems.append("%s: fascia sconosciuta: %s" % [path, entry[field]])


static func _check_traits(problems: PackedStringArray) -> void:
	for id in ids(&"personaggi"):
		_check_band(character(id), "fascia", "personaggi.%s" % id, problems)
		if character(id).get("fascia") == Bands.DARK:
			_check_fields(character(id), ["sente_m", "oltre_luce_m"], "personaggi.%s" % id, problems)
		for part: String in TRAIT_FIELDS:
			var entry: Dictionary = character(id).get(part, {})
			var path := "personaggi.%s.%s" % [id, part]
			var trait_id: StringName = entry.get("id", &"")
			if trait_id in TRAIT_FIELDS[part]:
				_check_fields(entry, TRAIT_FIELDS[part][trait_id], path, problems)
			else:
				problems.append("%s: id sconosciuto: %s" % [path, trait_id])


static func _check_boss_moves(problems: PackedStringArray) -> void:
	for id in ids(&"boss"):
		_check_boss_move(boss(id), "boss.%s" % id, problems)
		if id not in first_bosses() and "esperto" not in boss(id):
			continue
		var changes: Variant = boss(id).get("esperto")
		if not changes is Dictionary or not _fits(boss(id), changes):
			problems.append("boss.%s.esperto: cambia ciò che non c'è" % id)
		else:
			_check_boss_move(expert_boss(id), "boss.%s.esperto" % id, problems)


static func _check_boss_move(data: Dictionary, path: String, problems: PackedStringArray) -> void:
	var moves := BOSS_MOVES.keys().filter(func(move: String) -> bool: return move in data)
	if moves.size() != 1:
		problems.append("%s: serve una mossa sola tra %s" % [path, ", ".join(BOSS_MOVES.keys())])
		return
	var entry: Dictionary = data[moves[0]]
	_check_fields(entry, BOSS_MOVES[moves[0]], "%s.%s" % [path, moves[0]], problems)
	if moves[0] == "fiato":
		_check_fields(data, ["accorcia_m", "accorcia_ogni_s", "accorcia_durata_s"], path, problems)
	elif moves[0] == "torna" and entry.get("lato_gradi", []).size() != 2:
		problems.append("%s.torna.lato_gradi: servono due angoli" % path)
	elif moves[0] == "canta" and entry.get("dietro_m", []).size() != 2:
		problems.append("%s.canta.dietro_m: servono due distanze" % path)
	elif moves[0] == "divide":
		_check_fields(data, ["figlio", "figli"], path, problems)
		if entry.get("apertura_gradi", []).size() != entry.get("volte", 0):
			problems.append("%s.divide.apertura_gradi: serve un angolo per ogni volta" % path)


static func _check_wreck(problems: PackedStringArray) -> void:
	for path: String in WRECK_FIELDS:
		var entry: Variant = _data
		for key in path.split("."):
			entry = entry.get(key) if entry is Dictionary else null
		if entry is Dictionary:
			_check_fields(entry, WRECK_FIELDS[path], path, problems)
		else:
			problems.append("manca " + path)
	var waves: Variant = boss(Wreck.SHIP).get("ondate")
	for i in waves.size() if waves is Array else 0:
		var path := "boss.relitto.ondate[%d]" % i
		_check_fields(waves[i], WAVE_FIELDS, path, problems)
		if waves[i].get("fase") not in [Wreck.COMING, Wreck.AWAY, Wreck.BACK]:
			problems.append(path + ".fase: non esiste")
		elif waves[i].fase != Wreck.BACK:
			_check_fields(waves[i], ["a_m" if waves[i].fase == Wreck.COMING else "oblo"], path, problems)
		for crew: String in ["rematori", "calafati"]:
			var counts: Variant = waves[i].get(crew)
			if not counts is Array or counts.size() != 2 or not counts.all(func(count: Variant) -> bool: return count is int and count >= 0):
				problems.append("%s.%s: servono due numeri" % [path, crew])


## Vero se ogni campo di `changes` c'è già in `entry`: così un nome sbagliato non passa per nuovo.
static func _fits(entry: Dictionary, changes: Dictionary) -> bool:
	return changes.keys().all(func(field: String) -> bool:
		return field in entry and (not changes[field] is Dictionary \
				or entry[field] is Dictionary and _fits(entry[field], changes[field])))


static func _check_drawn_enemies(problems: PackedStringArray) -> void:
	# I suoi li manda il Relitto.
	var spawned: Array[StringName] = [Wreck.ROWER, Wreck.CAULKER]
	for table: Dictionary in [_data[&"nemici"], _data[&"boss"]]:
		for entry: Dictionary in table.values():
			if "figlio" in entry:
				spawned.append(entry.figlio)
	for id in ids(&"nemici"):
		if id not in spawned:
			_check_fields(enemy(id), DRAWN_FIELDS, "nemici.%s" % id, problems)


static func _check_costs(problems: PackedStringArray) -> void:
	for id in ids(&"potenziamenti"):
		_check_cost_list(upgrade(id), "potenziamenti.%s" % id, COST_COUNT, problems)
	for id in ids(&"potenziamenti_eroe"):
		var entry := hero_upgrade(id)
		var path := "potenziamenti_eroe.%s" % id
		_check_cost_list(entry, path, HERO_COST_COUNT, problems)
		_check_fields(entry, HERO_UPGRADE_FIELDS.get(id, []), path, problems)
		if entry.get("eroe") not in ids(&"personaggi"):
			problems.append("%s: personaggio sconosciuto: %s" % [path, entry.get("eroe")])


static func _check_cost_list(entry: Dictionary, path: String, count: int, problems: PackedStringArray) -> void:
	var costs: Array = entry.get("costi", [])
	var valid := func(cost: Variant) -> bool: return cost is int and cost > 0
	if costs.size() != count or not costs.all(valid):
		problems.append("%s: servono %d costi interi e positivi" % [path, count])


static func _check_cards(problems: PackedStringArray) -> void:
	for id in ids(&"carte"):
		var entry := card(id)
		var path := "carte.%s" % id
		var members: Array = entry.get("di", [])
		_check_fields(entry, CARD_FIELDS.get(id, []), path, problems)
		_check_band(entry, "anche", path, problems)
		for member: StringName in members:
			if member not in ids(&"personaggi"):
				problems.append("%s: personaggio sconosciuto: %s" % [path, member])
		if "tipo" not in entry:
			continue
		if "solo_chi_combatte" in entry and (entry.solo_chi_combatte is not bool or entry.tipo != &"sincronia"):
			problems.append("%s.solo_chi_combatte: vero o falso, e solo nelle sincronie" % path)
		if "solo_con" in entry and (entry.tipo != &"sincronia" or entry.solo_con not in members):
			problems.append("%s.solo_con: uno dei suoi due, e solo nelle sincronie" % path)
		if entry.tipo == &"patto" and path + ".prezzo" not in _data[&"testi"]:
			problems.append("testi: manca %s.prezzo" % path)
		if entry.tipo not in CARD_MEMBERS:
			problems.append("%s: tipo sconosciuto: %s" % [path, entry.tipo])
		elif members.size() != CARD_MEMBERS[entry.tipo]:
			problems.append("%s: numero di personaggi sbagliato" % path)
		if id not in CARD_FIELDS:
			problems.append("%s: valori sconosciuti" % path)


## L'offerta arriva solo in preparazione: mai nel round in cui entra un personaggio, che comincia dalla carta.
static func _check_artifacts(problems: PackedStringArray) -> void:
	for id in ids(&"artefatti"):
		_check_fields(artifact(id), ARTIFACT_FIELDS.get(id, []), "artefatti.%s" % id, problems)
	var rules: Dictionary = Db.rules().get("partita", {})
	var rounds: Variant = Db.rules().get("artefatti", {}).get("ai_round")
	if rounds is Array and "round_per_blocco" in rules and not rounds.all(func(number: Variant) -> bool:
			return number is int and number > 1 and (number - 1) % rules.round_per_blocco != 0):
		problems.append("regole.artefatti.ai_round: round impossibili")
	# Ciò che riceve chi li lascia tutti: una quantità per ogni offerta.
	var left: Variant = Db.rules().get("artefatti", {}).get("lascia")
	if rounds is Array and left != null and not (left is Dictionary and left.size() == 2 and ["salute", "olio"].all(func(loot: String) -> bool:
			return left.get(loot) is Array and left[loot].size() == rounds.size() and left[loot].all(func(amount: Variant) -> bool:
				return amount is int and amount > 0))):
		problems.append("regole.artefatti.lascia: quantità impossibili")


## Ogni eroe ha una Nemesi e una sola, tranne chi arriva a campagna finita. Ciò che serve a ognuna lo sanno i suoi test.
static func _check_nemeses(problems: PackedStringArray) -> void:
	_check_fields(duel_rules(), DUEL_FIELDS, "nemesi.regole", problems)
	_check_integers(_data[&"nemesi"], "nemesi", problems)
	for id in nemesis_ids():
		_check_fields(nemesis(id), ["eroe", "momenti", "occhi"], "nemesi.%s" % id, problems)
		for field: String in ["nome", "suggerimento", "suggerimento.chiaro"]:
			if "nemesi.%s.%s" % [id, field] not in _data[&"testi"]:
				problems.append("testi: manca nemesi.%s.%s" % [id, field])
	for hero in ids(&"personaggi"):
		var count := nemesis_ids().filter(func(id: StringName) -> bool: return nemesis(id).get("eroe") == hero).size()
		if count > 1 or (count == 0 and not is_late(hero)):
			problems.append("nemesi: %s %s" % [hero, "deve averne una" if count == 0 else "ne ha più di una"])


## Ogni eroe ha un peso intero per ogni posto, le coppie sono di due eroi diversi, e nessuna squadra azzera i nemici.
static func _check_sea(problems: PackedStringArray) -> void:
	var sea: Dictionary = rules().get("mare", {})
	var places: int = Nights.places(0)
	var is_whole := func(value: Variant) -> bool: return (value is int or value is float) and value == floorf(value)
	var weights: Variant = sea.get("pesi")
	var pairs: Variant = sea.get("coppie")
	var are_right: bool = weights is Dictionary and weights.size() == ids(&"personaggi").size() \
			and ids(&"personaggi").all(func(id: StringName) -> bool:
				return weights.get(id) is Array and weights[id].size() == places and weights[id].all(is_whole)) \
			and pairs is Array and pairs.all(func(pair: Variant) -> bool:
				return pair is Dictionary and is_whole.call(pair.get("punti")) and pair.get("di") is Array and pair.di.size() == 2 \
						and pair.di[0] != pair.di[1] and pair.di.all(func(id: Variant) -> bool: return id in ids(&"personaggi")))
	if not are_right:
		problems.append("regole.mare: pesi o coppie impossibili")
	elif not Nights.teams(0).all(func(team: Array) -> bool:
			return rules().nemici.crescita_salute.libera + sea.per_punto * SeaMood.points(team) > 0.0):
		problems.append("regole.mare: una squadra azzera i nemici")
	for field: String in ["vittorie", "altro_ordine", "occhi_max", "per_occhio", "per_punto"]:
		if not (sea.get(field) is int or sea.get(field) is float) or sea[field] <= 0:
			problems.append("regole.mare.%s: valore impossibile" % field)


static func _check_nights(problems: PackedStringArray) -> void:
	for path: Array in [["nemici", "crescita_salute"], ["composizione", "per_round"]]:
		_check_fields(rules().get(path[0], {}).get(path[1], {}), ["libera", "campagna"], "regole.%s.%s" % path, problems)
	var campaign: Dictionary = rules().get("campagna", {})
	_check_fields(campaign.get("scorta", {}), AID_FIELDS, "regole.campagna.scorta", problems)
	if not campaign.get("boss_insieme", {}).values().all(func(share: Variant) -> bool:
			return share is float and share > 0.0 and share <= 1.0):
		problems.append("regole.campagna.boss_insieme: quote impossibili")
	var total: int = campaign.get("notti", 0)
	if night_count() == 0:
		problems.append("notti: nessuna notte")
	if night_count() > total or not range(1, night_count() + 1).all(func(number: int) -> bool:
			return str(number) in _data[&"notti"]):
		problems.append("notti: devono andare da 1 a %d" % total)
	for id: String in _data[&"notti"]:
		_check_night(_data[&"notti"][id], "notti.%s" % id, problems)


static func _check_night(entry: Variant, path: String, problems: PackedStringArray) -> void:
	if not entry is Dictionary:
		problems.append(path + ": non è un oggetto")
		return
	_check_fields(entry, NIGHT_FIELDS, path, problems)
	_check_integers(entry, path, problems)
	# La salute dei boss è scritta blocco per blocco.
	var blocks: int = rules().get("boss", {}).get("moltiplicatori_salute", []).size()
	var bosses: Variant = entry.get("boss")
	var are_bosses: bool = _are_known(bosses, &"boss") and bosses.size() <= blocks
	if not are_bosses:
		problems.append(path + ": boss impossibili")
	elif "insieme" in entry and not _are_together(bosses[-1], entry.insieme):
		problems.append(path + ".insieme: boss impossibili")
	# Ogni eroe combatte per un blocco, e un boss chiude ogni blocco.
	var heroes: Variant = entry.get("eroi")
	var are_heroes: bool = _are_different(heroes, ids(&"personaggi")) \
			and not (bosses is Array and heroes.size() < bosses.size())
	if not are_heroes:
		problems.append(path + ": eroi impossibili")
	elif are_bosses:
		_check_team(entry, path, problems)
	_check_levels(entry, path, problems)
	if entry.get("esperto") is Dictionary and entry.esperto.keys() == ["da", "a"]:
		_check_levels(entry.esperto, path + ".esperto", problems)
	else:
		problems.append(path + ".esperto: servono da e a")
	if not entry.get("lune") is int or entry.lune < 1 or entry.lune > MAX_MOONS:
		problems.append(path + ".lune: valore impossibile")
	if entry.get("regole") is Dictionary:
		_check_night_rules(entry.regole, path + ".regole", problems)
	else:
		problems.append(path + ".regole: non è un oggetto")


static func _check_levels(entry: Dictionary, path: String, problems: PackedStringArray) -> void:
	if not _is_level(entry.get("da")) or entry.da < 1:
		problems.append(path + ".da: valore impossibile")
	elif not _is_level(entry.get("a")) or entry.a < entry.da or entry.a > MAX_LEVEL:
		problems.append(path + ".a: valore impossibile")


static func _is_expert_health(share: Variant) -> bool:
	return share is float and share >= EXPERT_HEALTH.x and share <= EXPERT_HEALTH.y


## Di ogni notte servono tutte le squadre. Nessuna partita vuol dire che non si sceglie.
static func _check_expert(problems: PackedStringArray) -> void:
	# Con le notti sbagliate non si sa quali squadre servono.
	if not problems.is_empty():
		return
	var nights: Dictionary = _data[&"esperto"]
	if nights.keys() != range(1, night_count() + 1).map(func(number: int) -> String: return str(number)):
		problems.append("esperto: servono tutte le notti, in ordine")
		return
	for number in range(1, night_count() + 1):
		var path := "esperto.%d" % number
		var entry: Variant = nights[str(number)]
		if not entry is Dictionary or entry.keys() != ["squadre", "partite"]:
			problems.append(path + ": servono squadre e partite")
			continue
		var teams := Nights.teams(number).map(Expert.team_key)
		var shares: Variant = entry.squadre
		if not shares is Dictionary or shares.size() != teams.size() or not shares.has_all(teams):
			problems.append(path + ".squadre: servono tutte quelle permesse")
		elif not shares.values().all(_is_expert_health):
			problems.append(path + ".squadre: valore impossibile")
		var draws: Variant = entry.partite
		if not draws is Dictionary or not draws.keys().all(func(draw: String) -> bool:
				return draw.is_valid_int() and draws[draw] is float and _is_expert_health(draws[draw])):
			problems.append(path + ".partite: valore impossibile")


static func _check_maps(problems: PackedStringArray) -> void:
	for id in map_ids():
		var path := "mappe.%s" % id
		var entry: Variant = _data[&"mappe"][String(id)]
		if not entry is Dictionary:
			problems.append(path + ": non è un oggetto")
			continue
		_check_fields(entry, MAP_FIELDS, path, problems)
		if not _are_known(entry.get("boss"), &"boss") or entry.boss.size() > rules().boss.moltiplicatori_salute.size():
			problems.append(path + ": boss impossibili")
		elif not _are_different(entry.get("eroi"), ids(&"personaggi")) or entry.eroi.size() < entry.boss.size():
			problems.append(path + ": eroi impossibili")
		if not _is_level(entry.get("da")) or not _is_level(entry.get("a")) or entry.da < 1 or entry.a < entry.da or entry.a > MAX_LEVEL:
			problems.append(path + ": livelli impossibili")
		if not entry.get("premio") is StringName or entry.premio not in ids(&"carte") + ids(&"artefatti"):
			problems.append(path + ".premio: non esiste")
		if not entry.get("sfide") is Dictionary or entry.sfide.keys() != entry.sfide.keys().filter(func(key: String) -> bool:
				return key in MAP_CHALLENGES and entry.sfide[key] is int) or "vinci" not in entry.sfide:
			problems.append(path + ".sfide: valori impossibili")
		if not entry.get("regole") is Dictionary or not entry.regole.keys().all(func(key: String) -> bool:
				return key in MAP_FLAGS and is_same(entry.regole[key], true) \
						or key in MAP_AMOUNTS and entry.regole[key] is float and entry.regole[key] > 0.0 \
						or key == "branco" and _is_pack(entry.regole[key]) or key == "navi" and _are_ships(entry.regole[key])):
			problems.append(path + ".regole: valori impossibili")


static func _are_ships(value: Variant) -> bool:
	if not value is Dictionary or value.size() != SHIP_AMOUNTS.size() + SHIP_LEVELS.size() + 2:
		return false
	var are_positive := func(list: Variant, size: int) -> bool:
		return list is Array and list.size() == size and list.all(func(each: Variant) -> bool:
			return (each is int or each is float) and each > 0)
	return SHIP_AMOUNTS.all(func(field: String) -> bool: return are_positive.call([value.get(field)], 1)) \
			and SHIP_LEVELS.all(func(field: String) -> bool: return are_positive.call(value.get(field), Ships.LEVELS)) \
			and are_positive.call(value.get("fortuna"), 2) and value.fortuna[0] <= value.fortuna[1] \
			and value.rematori.all(func(each: Variant) -> bool: return each is int) \
			and value.agguato.all(func(share: float) -> bool: return share < 1.0) and _is_dark(value.get("buio"))


## Il buio comincia a un oblò del Relitto, e anche con una nave per round finisce prima che lui torni.
static func _is_dark(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 2 or not value.get("oblo") is int or not _is_level(value.get("secondi")):
		return false
	var away: Dictionary = boss(Wreck.SHIP).affonda
	return value.oblo > 0 and value.secondi > 0.0 and value.oblo * away.oblo_s + 9 * value.secondi < away.oblo * away.oblo_s


static func _is_level(value: Variant) -> bool:
	return value is int or value is float


## Controlla chi deve esserci per forza. Eroi e boss della notte sono già a posto.
static func _check_team(entry: Dictionary, path: String, problems: PackedStringArray) -> void:
	var places: int = entry.boss.size()
	var required: Variant = entry.get("obbligati", [])
	if "obbligati" in entry and (not _are_different(required, entry.eroi) or required.size() > places):
		problems.append(path + ".obbligati: eroi impossibili")
		return
	var turns: Variant = entry.regole.get("turni_decisi", []) if entry.get("regole") is Dictionary else []
	if _are_different(turns, ids(&"personaggi")) and (turns.size() != places or not _are_different(turns, entry.eroi)
			or not required.all(func(hero: StringName) -> bool: return hero in turns)):
		problems.append(path + ".regole.turni_decisi: non sono una squadra")


## Vero se questi boss possono arrivare insieme a quello del blocco: tutti diversi, e tanti da avere una quota di salute.
static func _are_together(boss_of_block: StringName, others: Variant) -> bool:
	return _are_different(others, ids(&"boss")) and boss_of_block not in others \
			and str(others.size() + 1) in rules().campagna.get("boss_insieme", {})


## Vero se è un elenco, non vuoto, di nomi tra quelli ammessi, una volta ciascuno.
static func _are_different(list: Variant, allowed: Array[StringName]) -> bool:
	return list is Array and not list.is_empty() and list.all(func(id: Variant) -> bool:
		return id is StringName and id in allowed and list.count(id) == 1)


## Vero se è un elenco, non vuoto, di id di questo gruppo.
static func _are_known(list: Variant, kind: StringName) -> bool:
	return list is Array and not list.is_empty() and list.all(func(id: Variant) -> bool:
		return id is StringName and id in ids(kind))


static func _check_night_rules(night_rules: Dictionary, path: String, problems: PackedStringArray) -> void:
	for id: String in night_rules:
		if id in NIGHT_FLAGS:
			if not is_same(night_rules[id], true):
				problems.append("%s.%s: può essere solo true" % [path, id])
		elif id not in NIGHT_RULES:
			problems.append("%s: regola sconosciuta: %s" % [path, id])
		elif not _is_rule_possible(id, night_rules[id]):
			problems.append("%s.%s: %s" % [path, id, "creature impossibili" if id == "branco" else "valore impossibile"])


static func _is_rule_possible(id: String, value: Variant) -> bool:
	match id:
		"branco":
			return _is_pack(value)
		"luce_fissa":
			return _are_different(value, LIGHT_MODES)
		"turni_decisi":
			return _are_different(value, ids(&"personaggi"))
		"dispensa", "niente_mura":
			return value is int and value > 0
		"faro_ferito":
			return value is float and value > 0.0 and value < 1.0
		"tutti_insieme":
			# Un gruppo comincia quando quello prima è già tutto in campo: Combat li mette in fila così.
			return value is float and value >= rules().composizione.durata_gruppo_s
	return false


## Vero se con queste creature si può riempire ogni round: serve chi c'è dal primo e non ha limiti.
static func _is_pack(pack: Variant) -> bool:
	return pack is Array and RoundGen.FALLBACK in pack and pack.all(func(id: Variant) -> bool:
		return id is StringName and id in ids(&"nemici") and "dal_round" in enemy(id))
