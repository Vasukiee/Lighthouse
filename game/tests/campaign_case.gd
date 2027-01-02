class_name CampaignCase
extends FlowCase
## Base dei test della campagna. I titoli delle notti sono storia: nei messaggi non compaiono mai.


func _init() -> void:
	_hide_texts = true


## Il profilo di chi ha vinto le prime `won` notti e ne ha letto tutto. `aided`: quelle vinte solo con la scorta.
func _progress(profile: Dictionary, won: int, aided: Array[int] = []) -> Dictionary:
	profile.campagna = Campaign.read({})
	for night in range(1, won + 1):
		profile.campagna.vinte[Campaign.NORMAL][night] = night in aided
		profile.campagna.lette[night] = Campaign.PARTS.duplicate()
	profile.campagna.dette = Campaign.unlocks(profile)
	# Dopo qualche notte le creature si sono viste tutte.
	if won > 0:
		for kind in Bestiary.ids():
			profile.bestiary[kind] = {seen = 1, kills = 0, read = 1}
	return profile


## La campagna con le prime `count` notti e nessun'altra, fino a Db.reset(). Quelle che non ci sono ancora copiano le
## altre, da capo.
func _set_nights(count: int) -> void:
	var nights := {}
	for night in range(1, count + 1):
		nights[str(night)] = Db.night((night - 1) % Nights.count() + 1)
	nights.make_read_only()
	var data := Db._data.duplicate()
	data[&"notti"] = nights
	data.make_read_only()
	Db._data = data


func _lose(profile: Dictionary, night: int, times: int) -> void:
	profile.campagna.sconfitte[night] = times


func _aid_after() -> int:
	return Db.rules().campagna.scorta.dopo_sconfitte


## L'app aperta con questi progressi.
func _open_with(won: int, aided: Array[int] = []) -> void:
	var store := SaveStore.new(temp_dir())
	store.save_profile(_progress(store.profile(), won, aided))
	await _open()


func _step(night: int) -> StairStep:
	return _main.screen.get_node("%Stair").steps[night]


func _easy() -> void:
	_set_enemy_health(1)
	Db.override("regole.faro.salute", 300)


## Una cartella di salvataggi vuota, per provare più volte nello stesso test.
func _start_clean() -> void:
	for file in DirAccess.get_files_at(temp_dir()):
		DirAccess.remove_absolute(temp_dir().path_join(file))


## Un tocco per pagina, fino in fondo.
func _read_story() -> void:
	var story := _main.screen
	for i in Story.pages(story.night, story.part).size():
		await _tap_on(story.get_node("%Tap"))
	ok(_main.screen != story, "letta fino in fondo")


## I titoli di coda, saltati con due tocchi.
func _pass_credits() -> void:
	ok(_main.screen is CreditsScreen, "i titoli di coda")
	for i in 2:
		await _tap_on(_main.screen.get_node("%Tap"))


## Cosa si è aperto: si legge e si va avanti.
func _pass_unlocks() -> void:
	ok(_main.screen is UnlocksScreen, "cosa si è aperto")
	await _tap_on(_main.screen.get_node("%Close"))
