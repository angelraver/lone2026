extends Node

const SAVE_PATH = "user://progreso.json"

var data: Dictionary = {}

func _ready() -> void:
	load_progress()

func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_init_empty()
		save_to_disk()
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		_init_empty()
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		data = parsed
	else:
		_init_empty()
	_normalize()

func _init_empty() -> void:
	data = {
		"opciones": {
			"music_enabled": true,
			"sfx_enabled": true
		},
		"progress": {}
	}

func _normalize() -> void:
	if not data.has("opciones") or not (data["opciones"] is Dictionary):
		data["opciones"] = {}
	var opciones: Dictionary = data["opciones"]
	if not opciones.has("music_enabled"):
		opciones["music_enabled"] = true
	if not opciones.has("sfx_enabled"):
		opciones["sfx_enabled"] = true
	data["opciones"] = opciones
	if not data.has("progress") or not (data["progress"] is Dictionary):
		data["progress"] = {}
	save_to_disk()

func save_to_disk() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

func obtener_opcion_audio(clave: String, valor_defecto: bool = true) -> bool:
	var opciones: Dictionary = data.get("opciones", {})
	if opciones.has(clave):
		return bool(opciones[clave])
	return valor_defecto

func guardar_opcion_audio(clave: String, valor: bool) -> void:
	if not data.has("opciones") or not (data["opciones"] is Dictionary):
		data["opciones"] = {}
	(data["opciones"] as Dictionary)[clave] = valor
	save_to_disk()
