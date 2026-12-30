class_name Updates
extends RefCounted
## Riconosce una versione nuova nella risposta di GitHub. Qui non si usa la rete, vedi UpdateChecker.
## Ciò che arriva da fuori non è fidato: si tengono solo un numero di versione e un indirizzo, se scritti bene.

const REPOSITORY := "Vasukiee/Lighthouse"
## Dove GitHub racconta l'ultima versione pubblicata.
const LATEST_URL := "https://api.github.com/repos/" + REPOSITORY + "/releases/latest"
const RELEASES_URL := "https://github.com/" + REPOSITORY + "/releases/"


## La versione di questo gioco. Sta in project.godot, che si legge anche sul telefono.
static func current() -> String:
	return ProjectSettings.get_setting("application/config/version")


## I tre numeri di una versione come "0.8.10", vuoto se è scritta in un altro modo.
static func numbers(version: String) -> Array[int]:
	var found := RegEx.create_from_string("\\A([0-9]{1,3})\\.([0-9]{1,3})\\.([0-9]{1,3})\\z").search(version)
	var result: Array[int] = []
	if found != null:
		for i in 3:
			result.append(found.get_string(i + 1).to_int())
	return result


## Falso anche se una delle due non è una versione.
static func is_newer(version: String, than: String) -> bool:
	var a := numbers(version)
	var b := numbers(than)
	return not a.is_empty() and not b.is_empty() and a > b


## {version, url} dell'ultima versione pubblicata, {} se la risposta non è valida o non c'è un APK.
static func read_release(body: String) -> Dictionary:
	# Non parse_string: con una risposta rovinata scriverebbe un errore.
	var json := JSON.new()
	if json.parse(body) != OK or not json.data is Dictionary:
		return {}
	var tag: Variant = json.data.get("tag_name")
	var assets: Variant = json.data.get("assets")
	if not tag is String or not assets is Array:
		return {}
	for asset: Variant in assets:
		if asset is Dictionary:
			var release := {version = tag.trim_prefix("v"), url = asset.get("browser_download_url")}
			if tag.begins_with("v") and _is_valid(release):
				return release
	return {}


## Vero se `release` è {version, url}, e l'indirizzo è un APK di quella versione nel nostro repository.
static func _is_valid(release: Dictionary) -> bool:
	var version: Variant = release.get("version")
	var url: Variant = release.get("url")
	if not version is String or not url is String or numbers(version).is_empty():
		return false
	var start: String = RELEASES_URL + "download/v%s/" % version
	return url.begins_with(start) \
			and RegEx.create_from_string("\\A[A-Za-z0-9_-][A-Za-z0-9._-]*\\.apk\\z").search(url.trim_prefix(start)) != null


## La pagina da cui si scarica una versione: sul computer l'APK da solo non serve.
static func page(version: String) -> String:
	return RELEASES_URL + "tag/v" + version
