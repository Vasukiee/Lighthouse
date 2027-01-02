class_name Campaign
extends RefCounted
## I progressi della campagna: quali notti sono vinte, quante volte di fila si è perso e cosa si è già letto.
## `profile` è il risultato di SaveStore.profile(). Sotto `campagna` tiene {vinte, sconfitte, lette, finita, ossa, dette}:
##   vinte      difficoltà → {notte: vero se si è vinta solo con la scorta, che in Esperto non c'è}
##   sconfitte  notte → quante di fila
##   lette      notte → le parti della storia già lette, tra PARTS
##   finita     il seme dell'ultima notte annotata: chiudendo l'app prima che la partita si cancelli il round si
##              rifà, e senza questo segno una sconfitta conterebbe due volte
##   ossa       vero se il faro porta l'aspetto delle ossa, vedi has_bones()
##   dette      le cose aperte che si sono già annunciate, tra unlocks()

const PARTS: Array[StringName] = [&"prima", &"dopo"]
const NORMAL := &"normale"
const EXPERT := &"esperto"
## Il segno quando non c'è nessuna notte annotata: nessuna partita ha questo seme.
const NO_SEED := -1


## La parte valida di un profilo letto dal disco.
static func read(data: Dictionary) -> Dictionary:
	var saved := _dictionary(data.get("campagna"))
	var won := _dictionary(saved.get("vinte"))
	var won_normal := _dictionary(won.get(NORMAL))
	var won_expert := _dictionary(won.get(EXPERT))
	var defeats := _dictionary(saved.get("sconfitte"))
	var parts := _dictionary(saved.get("lette"))
	var result := {vinte = {NORMAL: {}, EXPERT: {}}, sconfitte = {}, lette = {}, finita = NO_SEED, ossa = false,
			dette = [] as Array[StringName]}
	for night in range(1, Nights.count() + 1):
		if won_normal.get(night) is bool:
			result.vinte[NORMAL][night] = won_normal[night]
		if won_expert.get(night) is bool:
			result.vinte[EXPERT][night] = false
		if defeats.get(night) is int and defeats[night] > 0:
			result.sconfitte[night] = defeats[night]
		var known: Variant = parts.get(night)
		var valid := PARTS.filter(func(part: StringName) -> bool:
			return known is Array and known.any(func(value: Variant) -> bool: return is_same(value, part)))
		if not valid.is_empty():
			result.lette[night] = valid
	if saved.get("finita") is int:
		result.finita = saved.finita
	result.ossa = is_same(saved.get("ossa"), true) and has_bones({campagna = result})
	var told: Variant = saved.get("dette")
	if told is Array:
		for id: Variant in told:
			if id is StringName and id not in result.dette:
				result.dette.append(id)
	return result


## Annota una notte finita, vinta o persa. Chiamarla di nuovo per la stessa partita non aggiunge sconfitte.
static func record_end(profile: Dictionary, s: RunState) -> void:
	var progress: Dictionary = profile.campagna
	if Expert.is_on(s.night):
		if s.phase == &"won":
			var had_bones := has_bones(profile)
			progress.vinte[EXPERT][Expert.base(s.night)] = false
			# Appena guadagnato si porta: toglierlo si può sempre.
			if has_bones(profile) and not had_bones:
				progress.ossa = true
	elif s.phase == &"won":
		var won: Dictionary = progress.vinte[NORMAL]
		# Vinta una volta senza scorta, il segno non torna più.
		won[s.night] = s.aid and won.get(s.night, true)
		progress.sconfitte.erase(s.night)
	elif progress.finita != s.seed:
		progress.sconfitte[s.night] = progress.sconfitte.get(s.night, 0) + 1
	progress.finita = s.seed


## Le notti in Esperto hanno i numeri di Expert, qui e sotto.
static func is_won(profile: Dictionary, night: int) -> bool:
	return Expert.base(night) in profile.campagna.vinte[EXPERT if Expert.is_on(night) else NORMAL]


## Vero se finora si è vinta solo con la scorta.
static func has_aid_mark(profile: Dictionary, night: int) -> bool:
	return profile.campagna.vinte[NORMAL].get(night, false)


## Le notti si aprono una alla volta, e quelle vinte restano aperte. In Esperto anche, ma serve la campagna finita.
static func is_open(profile: Dictionary, night: int) -> bool:
	if Expert.is_on(night) and not is_expert_open(profile):
		return false
	return Expert.base(night) == 1 or is_won(profile, night) \
			or (Expert.base(night) <= Nights.count() and is_won(profile, night - 1))


## Vero se si può giocare in Esperto: serve la campagna finita.
static func is_expert_open(profile: Dictionary) -> bool:
	return current(profile) > Nights.total()


## Vero se il faro può portare l'aspetto delle ossa: sono vinte in Esperto tutte le notti della campagna.
static func has_bones(profile: Dictionary) -> bool:
	return profile.campagna.vinte[EXPERT].size() >= Nights.total()


## Mette o toglie l'aspetto delle ossa. Falso, senza effetti, se non si è guadagnato.
static func wear_bones(profile: Dictionary, on: bool) -> bool:
	if not has_bones(profile):
		return false
	profile.campagna.ossa = on
	return true


## Gli eroi arrivati a campagna finita: prima non si vedono, e niente ne parla. Qualcuno vuole anche delle mappe vinte,
## quali lo sceglie chi gioca.
static func late_heroes(profile: Dictionary) -> Array[StringName]:
	return Db.ids(&"personaggi").filter(func(id: StringName) -> bool:
		return Db.is_late(id) and is_expert_open(profile) and Maps.won_count(profile) >= Db.maps_for(id))


## Quelli a cui, finita la campagna, mancano ancora delle mappe.
static func waiting_heroes(profile: Dictionary) -> Array[StringName]:
	var here := late_heroes(profile)
	return Db.ids(&"personaggi").filter(func(id: StringName) -> bool:
		return Db.is_late(id) and is_expert_open(profile) and id not in here)


## Ciò che si apre a campagna finita e va annunciato: l'Esperto e gli eroi.
static func unlocks(profile: Dictionary) -> Array[StringName]:
	var result: Array[StringName] = []
	if is_expert_open(profile):
		result.append(EXPERT)
	result.append_array(late_heroes(profile))
	return result


## Quelli non ancora annunciati.
static func untold(profile: Dictionary) -> Array[StringName]:
	return unlocks(profile).filter(func(id: StringName) -> bool: return id not in profile.campagna.dette)


## La prima notte aperta non ancora vinta, Nights.count() + 1 se sono tutte vinte.
static func current(profile: Dictionary) -> int:
	var night := 1
	while is_won(profile, night):
		night += 1
	return night


## Come current(), ma in Esperto: un numero di partita.
static func current_expert(profile: Dictionary) -> int:
	var night := Expert.FIRST
	while is_won(profile, night):
		night += 1
	return night


## Vero se in questa notte si è perso abbastanza da poter chiedere la scorta.
static func may_have_aid(profile: Dictionary, night: int) -> bool:
	return profile.campagna.sconfitte.get(night, 0) >= Db.rules().campagna.scorta.dopo_sconfitte


## Va bene anche un profilo a cui mancano pezzi: vale come niente di letto.
static func is_read(profile: Dictionary, night: int, part: StringName) -> bool:
	return part in read(profile).lette.get(night, [])


## Segna come letta una parte della storia. Vero se qualcosa è cambiato.
static func mark_read(profile: Dictionary, night: int, part: StringName) -> bool:
	if is_read(profile, night, part):
		return false
	profile.campagna.lette.get_or_add(night, []).append(part)
	return true


## La prima notte vinta di cui non si è letto cosa succede dopo, 0 se non c'è.
static func unread_fragment(profile: Dictionary) -> int:
	for night in range(1, Nights.count() + 1):
		if is_won(profile, night) and not is_read(profile, night, &"dopo"):
			return night
	return 0


static func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}
