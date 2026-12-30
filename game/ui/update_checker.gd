class_name UpdateChecker
extends Node
## Una volta a ogni apertura del gioco chiede a GitHub se c'è una versione nuova. Se qualcosa va storto tace: si
## riprova alla prossima apertura.

## È arrivata una risposta valida: `available()` può essere cambiato.
signal updated

const TIMEOUT_S := 10.0
const MAX_BYTES := 512 * 1024
## GitHub vuole un nome: questo non dice niente di chi gioca.
const HEADERS: PackedStringArray = ["User-Agent: update-check", "Accept: application/vnd.github+json"]

## Chiede `url` e poi chiama _receive(). Le prove ne mettono uno finto: non usano mai la rete.
var fetch := _fetch
## Apre un indirizzo nel browser.
var open := func(url: String) -> void: OS.shell_open(url)
var on_phone := OS.has_feature("android")

## Vero se da quando il gioco è aperto si è già chiesto.
var _asked := false
## L'ultima versione pubblicata, vedi Updates.read_release().
var _release := {}
var _request: HTTPRequest


## La versione nuova da proporre, "" se non c'è.
func available() -> String:
	return _release.version if not _release.is_empty() and Updates.is_newer(_release.version, Updates.current()) else ""


## Chiede, se non si è ancora chiesto. Non aspetta la risposta.
func check() -> void:
	if not _asked:
		_asked = true
		fetch.call(Updates.LATEST_URL)


## Lascia perdere la domanda in corso.
func cancel() -> void:
	if _request != null:
		_request.queue_free()
		_request = null


## Sul telefono scarica l'APK, sul computer apre la pagina.
func download() -> void:
	if not available().is_empty():
		open.call(_release.url if on_phone else Updates.page(_release.version))


func _fetch(url: String) -> void:
	_request = HTTPRequest.new()
	_request.timeout = TIMEOUT_S
	_request.body_size_limit = MAX_BYTES
	_request.max_redirects = 0
	_request.request_completed.connect(_receive)
	add_child(_request)
	if _request.request(url, HEADERS) != OK:
		cancel()


func _receive(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	cancel()
	if result == HTTPRequest.RESULT_SUCCESS and code == HTTPClient.RESPONSE_OK:
		_release = Updates.read_release(body.get_string_from_utf8())
		updated.emit()
