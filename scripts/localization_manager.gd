extends Node
## Global autoload managing English/Tamil language state, persistence, and CSV translation fallback.

signal language_changed(locale: String)
signal text_scale_changed(scale_val: float)

const SETTINGS_PATH := "user://settings.cfg"
const TRANSLATIONS_CSV := "res://localization/translations.csv"
const GAME_THEME_PATH := "res://UI/game_theme.tres"
const SUPPORTED_LOCALES := ["en", "ta"]

var current_locale: String = "en"
var text_scale: float = 1.0
var _case_translations: Array[Translation] = []


func _ready() -> void:
	_ensure_csv_translations_loaded()
	_load_saved_language()
	apply_language(current_locale, false)
	apply_text_scale(text_scale, false)


func _ensure_csv_translations_loaded() -> void:
	# Always load CSV messages at startup so newly added keys work even before Godot re-imports .translation files.
	if not FileAccess.file_exists(TRANSLATIONS_CSV):
		push_warning("LocalizationManager: Missing %s" % TRANSLATIONS_CSV)
		return

	var file := FileAccess.open(TRANSLATIONS_CSV, FileAccess.READ)
	if file == null:
		return

	var header: PackedStringArray = file.get_csv_line()
	if header.size() < 3:
		return

	var translations_by_locale: Dictionary = {}
	for col in range(1, header.size()):
		var loc := header[col].strip_edges()
		if not loc.is_empty():
			var tr_obj := Translation.new()
			tr_obj.locale = loc
			translations_by_locale[col] = tr_obj

	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() < 2:
			continue
		var key := row[0].strip_edges()
		if key.is_empty():
			continue
		for col in translations_by_locale.keys():
			if col < row.size():
				(translations_by_locale[col] as Translation).add_message(key, row[col])

	for tr_obj in translations_by_locale.values():
		TranslationServer.add_translation(tr_obj)


func _load_saved_language() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved: String = str(cfg.get_value("localization", "locale", "en"))
		if saved in SUPPORTED_LOCALES:
			current_locale = saved
		text_scale = clampf(float(cfg.get_value("localization", "text_scale", 1.0)), 1.0, 1.35)


func apply_text_scale(scale_val: float, save_to_disk: bool = true) -> void:
	text_scale = clampf(scale_val, 1.0, 1.35)
	if ResourceLoader.exists(GAME_THEME_PATH):
		var th := ResourceLoader.load(GAME_THEME_PATH) as Theme
		if th:
			th.default_font_size = int(round(18.0 * text_scale))
	if save_to_disk:
		var cfg := ConfigFile.new()
		cfg.load(SETTINGS_PATH)
		cfg.set_value("localization", "text_scale", text_scale)
		cfg.save(SETTINGS_PATH)
	text_scale_changed.emit(text_scale)


func apply_language(locale: String, save_to_disk: bool = true) -> void:
	if not (locale in SUPPORTED_LOCALES):
		locale = "en"
	current_locale = locale
	TranslationServer.set_locale(current_locale)

	if save_to_disk:
		var cfg := ConfigFile.new()
		cfg.load(SETTINGS_PATH)
		cfg.set_value("localization", "locale", current_locale)
		cfg.save(SETTINGS_PATH)

	language_changed.emit(current_locale)


func toggle_language() -> String:
	var next_locale := "ta" if current_locale == "en" else "en"
	apply_language(next_locale, true)
	return current_locale


func load_case_translations(csv_path: String) -> void:
	unload_case_translations()
	if csv_path.is_empty() or not FileAccess.file_exists(csv_path):
		return

	var file := FileAccess.open(csv_path, FileAccess.READ)
	if file == null:
		return

	var header: PackedStringArray = file.get_csv_line()
	if header.size() < 3:
		return

	var by_col: Dictionary = {}
	for col in range(1, header.size()):
		var loc := header[col].strip_edges()
		if not loc.is_empty():
			var tr_obj := Translation.new()
			tr_obj.locale = loc
			by_col[col] = tr_obj

	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() < 2:
			continue
		var key := row[0].strip_edges()
		if key.is_empty():
			continue
		for col in by_col.keys():
			if col < row.size():
				(by_col[col] as Translation).add_message(key, row[col])

	for tr_obj in by_col.values():
		var t := tr_obj as Translation
		TranslationServer.add_translation(t)
		_case_translations.append(t)

	language_changed.emit(current_locale)


func unload_case_translations() -> void:
	for tr_obj in _case_translations:
		TranslationServer.remove_translation(tr_obj)
	_case_translations.clear()
