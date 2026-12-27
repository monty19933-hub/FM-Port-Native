class_name FMPrivateRetailAssets
extends RefCounted

const EXPECTED_SCHEMA := "fm.retail-ui-cache.v1"
const EXPECTED_PROFILE := "usa-slus-01411-retail-ui-v1"
const EXPECTED_SOURCE_HASH := "6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c"
const EXPECTED_MANIFEST_HASH := "f0a179f361ea1c4e17e3927ea1cbfd972c31a3aa45865ca3aac17aad8d3e8efe"
const PRESENTATION_ROOT := "presentation/retail-ui-v1"
const V2_PRESENTATION_ROOT := "presentation/retail-ui-v2"
const EXPECTED_V2_MANIFEST_HASH := "41645f368f7682cbd903d386ea17600811fd1060d5c1db4b08487a96a831d6b7"
const NAME_ENTRY_ASSETS := [
	"name-entry-background-left",
	"name-entry-background-right",
	"name-entry-cursor",
	"retail-font-orange",
]
const REQUIRED_STATIC_ASSETS := [
	"story-panel-page-palette-0",
	"story-panel-page-palette-1",
	"retail-font-page",
	"general-ui-icon-page",
]

var _root := ""
var _manifest_path := ""
var _manifest: Dictionary = {}
var _assets_by_id: Dictionary = {}
var _screens_by_id: Dictionary = {}
var _textures_by_hash: Dictionary = {}
var _status: Dictionary = {
	"ok": false,
	"error": "retail UI cache has not been opened",
}


var _cache_root := ""


func cache_root() -> String:
	return _cache_root


func open(cache_path: String) -> Dictionary:
	_reset()
	var normalized_cache_root := cache_path.strip_edges()
	_cache_root = normalized_cache_root
	if normalized_cache_root.is_empty():
		return _fail("private cache path is empty")
	_root = normalized_cache_root.path_join(PRESENTATION_ROOT)
	_manifest_path = _root.path_join("manifest.json")
	if not FileAccess.file_exists(_manifest_path):
		return _fail("retail UI extension is not installed")

	var file := FileAccess.open(_manifest_path, FileAccess.READ)
	if file == null:
		return _fail("retail UI manifest could not be opened")
	var manifest_hash := FileAccess.get_sha256(_manifest_path).to_lower()
	if manifest_hash != EXPECTED_MANIFEST_HASH:
		return _fail("retail UI manifest is not the exact supported contract")
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return _fail("retail UI manifest is not valid JSON")
	_manifest = parsed
	if str(_manifest.get("schema", "")) != EXPECTED_SCHEMA:
		return _fail("retail UI schema is unsupported")
	if int(_manifest.get("contract_version", 0)) != 1:
		return _fail("retail UI contract version is unsupported")
	if str(_manifest.get("profile", "")) != EXPECTED_PROFILE:
		return _fail("retail UI profile is unsupported")
	if str(_manifest.get("path_base", "")) != "manifest-directory":
		return _fail("retail UI path base is unsafe")
	var source: Variant = _manifest.get("source", {})
	if typeof(source) != TYPE_DICTIONARY or str(source.get("bin_sha256", "")) != EXPECTED_SOURCE_HASH:
		return _fail("retail UI source disc does not match the supported USA image")

	var assets: Variant = _manifest.get("assets", [])
	if typeof(assets) != TYPE_ARRAY:
		return _fail("retail UI manifest assets are missing")
	var paths_seen: Dictionary = {}
	for asset_value: Variant in assets:
		if typeof(asset_value) != TYPE_DICTIONARY:
			return _fail("retail UI manifest contains a malformed asset")
		var asset: Dictionary = asset_value
		var asset_id := str(asset.get("id", ""))
		if asset_id.is_empty() or _assets_by_id.has(asset_id):
			return _fail("retail UI manifest contains an empty or duplicate asset ID")
		var png: Variant = asset.get("png", {})
		if typeof(png) != TYPE_DICTIONARY:
			return _fail("retail UI asset %s has no PNG contract" % asset_id)
		var relative_path := str(png.get("path", ""))
		if not _safe_relative_path(relative_path) or paths_seen.has(relative_path):
			return _fail("retail UI asset %s has an unsafe or duplicate path" % asset_id)
		var absolute_path := _root.path_join(relative_path)
		if not FileAccess.file_exists(absolute_path):
			return _fail("retail UI asset %s is missing" % asset_id)
		var expected_hash := str(png.get("sha256", "")).to_lower()
		if expected_hash.length() != 64 or FileAccess.get_sha256(absolute_path).to_lower() != expected_hash:
			return _fail("retail UI asset %s failed SHA-256 verification" % asset_id)
		var image := Image.new()
		if image.load(absolute_path) != OK or image.is_empty():
			return _fail("retail UI asset %s is not a readable image" % asset_id)
		if image.get_width() != int(png.get("width", -1)) or image.get_height() != int(png.get("height", -1)):
			return _fail("retail UI asset %s has unexpected dimensions" % asset_id)
		asset["_absolute_path"] = absolute_path
		_assets_by_id[asset_id] = asset
		paths_seen[relative_path] = true

	for required_id in REQUIRED_STATIC_ASSETS:
		if not _assets_by_id.has(required_id):
			return _fail("retail UI cache is missing required asset %s" % required_id)

	var screens: Variant = _manifest.get("screens", [])
	if typeof(screens) != TYPE_ARRAY:
		return _fail("retail UI screen contracts are malformed")
	for screen_value: Variant in screens:
		if typeof(screen_value) != TYPE_DICTIONARY:
			return _fail("retail UI manifest contains a malformed screen")
		var screen: Dictionary = screen_value
		var screen_id := str(screen.get("id", ""))
		var relative_path := str(screen.get("path", ""))
		if screen_id.is_empty() or _screens_by_id.has(screen_id):
			return _fail("retail UI manifest contains an empty or duplicate screen ID")
		if not _safe_relative_path(relative_path) or paths_seen.has(relative_path):
			return _fail("retail UI screen %s has an unsafe or duplicate path" % screen_id)
		var absolute_path := _root.path_join(relative_path)
		if not FileAccess.file_exists(absolute_path):
			return _fail("retail UI screen %s is missing" % screen_id)
		var expected_hash := str(screen.get("sha256", "")).to_lower()
		if expected_hash.length() != 64 or FileAccess.get_sha256(absolute_path).to_lower() != expected_hash:
			return _fail("retail UI screen %s failed SHA-256 verification" % screen_id)
		var layout_file := FileAccess.open(absolute_path, FileAccess.READ)
		var layout: Variant = JSON.parse_string(layout_file.get_as_text()) if layout_file != null else null
		if typeof(layout) != TYPE_DICTIONARY or str(layout.get("schema", "")) != str(screen.get("schema", "")) or str(layout.get("id", "")) != screen_id:
			return _fail("retail UI screen %s has an invalid layout contract" % screen_id)
		var viewport: Variant = layout.get("viewport", [])
		if typeof(viewport) != TYPE_ARRAY or viewport.size() != 4 or int(viewport[2]) != int(screen.get("width", -1)) or int(viewport[3]) != int(screen.get("height", -1)):
			return _fail("retail UI screen %s has unexpected dimensions" % screen_id)
		screen["_layout"] = layout
		_screens_by_id[screen_id] = screen
		paths_seen[relative_path] = true

	var name_entry_status := _open_optional_name_entry_cache(normalized_cache_root)
	_status = {
		"ok": true,
		"schema": EXPECTED_SCHEMA,
		"profile": EXPECTED_PROFILE,
		"source_bin_sha256": EXPECTED_SOURCE_HASH,
		"manifest_sha256": manifest_hash,
		"asset_count": _assets_by_id.size(),
		"screen_count": _screens_by_id.size(),
		"static_story_ui_ready": true,
		"exact_title_ready": _screens_by_id.has("title-screen"),
		"disc_main_menu_atlas_ready": _assets_by_id.has("main-menu-label-page"),
		"name_entry_ready": bool(name_entry_status.get("ok", false)),
		"name_entry_error": str(name_entry_status.get("error", "")),
		"name_entry_manifest_sha256": str(name_entry_status.get("manifest_sha256", "")),
		"cache_root": normalized_cache_root,
		"presentation_root": _root,
	}
	return _status.duplicate(true)


func _open_optional_name_entry_cache(cache_root: String) -> Dictionary:
	var extension_root := cache_root.path_join(V2_PRESENTATION_ROOT)
	var manifest_path := extension_root.path_join("manifest.json")
	if not FileAccess.file_exists(manifest_path):
		return {"ok": false, "error": "name entry UI extension is not installed"}
	var manifest_hash := FileAccess.get_sha256(manifest_path).to_lower()
	if manifest_hash != EXPECTED_V2_MANIFEST_HASH:
		return {"ok": false, "error": "name entry UI manifest is not the supported contract"}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "name entry UI manifest is malformed"}
	if str(parsed.get("schema", "")) != "fm.retail-ui-cache.v2" or int(parsed.get("contract_version", 0)) != 2 or str(parsed.get("profile", "")) != "usa-slus-01411-retail-ui-v2" or str(parsed.get("path_base", "")) != "manifest-directory":
		return {"ok": false, "error": "name entry UI contract is unsupported"}
	var source: Variant = parsed.get("source", {})
	var requires: Variant = parsed.get("requires", {})
	if typeof(source) != TYPE_DICTIONARY or str(source.get("bin_sha256", "")) != EXPECTED_SOURCE_HASH or typeof(requires) != TYPE_DICTIONARY or str(requires.get("manifest_sha256", "")) != EXPECTED_MANIFEST_HASH:
		return {"ok": false, "error": "name entry UI source or dependency mismatch"}
	var assets: Variant = parsed.get("assets", [])
	if typeof(assets) != TYPE_ARRAY or assets.size() != NAME_ENTRY_ASSETS.size():
		return {"ok": false, "error": "name entry UI asset set is incomplete"}
	var pending: Dictionary = {}
	var paths: Dictionary = {}
	for asset_value: Variant in assets:
		if typeof(asset_value) != TYPE_DICTIONARY:
			return {"ok": false, "error": "name entry UI asset is malformed"}
		var asset: Dictionary = asset_value
		var asset_id := str(asset.get("id", ""))
		if asset_id not in NAME_ENTRY_ASSETS or pending.has(asset_id) or _assets_by_id.has(asset_id):
			return {"ok": false, "error": "name entry UI asset ID is invalid"}
		var png: Variant = asset.get("png", {})
		if typeof(png) != TYPE_DICTIONARY:
			return {"ok": false, "error": "name entry UI asset lacks a PNG contract"}
		var relative_path := str(png.get("path", ""))
		if not _safe_relative_path(relative_path) or paths.has(relative_path):
			return {"ok": false, "error": "name entry UI asset path is unsafe"}
		var path := extension_root.path_join(relative_path)
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path).to_lower() != str(png.get("sha256", "")).to_lower():
			return {"ok": false, "error": "name entry UI asset failed SHA-256 verification: " + asset_id}
		var image := Image.new()
		if image.load(path) != OK or image.is_empty() or image.get_width() != int(png.get("width", -1)) or image.get_height() != int(png.get("height", -1)):
			return {"ok": false, "error": "name entry UI asset image is invalid: " + asset_id}
		asset["_absolute_path"] = path
		pending[asset_id] = asset
		paths[relative_path] = true
	# Publish the optional assets atomically only after all four validate.
	for asset_id: String in NAME_ENTRY_ASSETS:
		_assets_by_id[asset_id] = pending[asset_id]
	return {"ok": true, "manifest_sha256": manifest_hash}


func ready() -> bool:
	return bool(_status.get("ok", false))


func has_asset(asset_id: String) -> bool:
	return ready() and _assets_by_id.has(asset_id)


func has_exact_screen(screen_id: String) -> bool:
	return ready() and _screens_by_id.has(screen_id)


func texture(asset_id: String) -> Texture2D:
	if not has_asset(asset_id):
		return null
	var asset: Dictionary = _assets_by_id[asset_id]
	var png: Dictionary = asset.get("png", {})
	var cache_key := str(png.get("sha256", ""))
	if _textures_by_hash.has(cache_key):
		return _textures_by_hash[cache_key]
	var image := Image.new()
	if image.load(str(asset.get("_absolute_path", ""))) != OK or image.is_empty():
		return null
	var result := ImageTexture.create_from_image(image)
	_textures_by_hash[cache_key] = result
	return result


func asset(asset_id: String) -> Dictionary:
	if not has_asset(asset_id):
		return {}
	var result: Dictionary = _assets_by_id[asset_id].duplicate(true)
	result.erase("_absolute_path")
	return result


## The import cache that holds the archives these pages came from.
func cache_folder() -> String:
	return _root.trim_suffix("/"+PRESENTATION_ROOT)


func screen_layout(screen_id: String) -> Dictionary:
	if not has_exact_screen(screen_id):
		return {}
	return _screens_by_id[screen_id].get("_layout", {}).duplicate(true)


func validation_status() -> Dictionary:
	return _status.duplicate(true)


func _safe_relative_path(value: String) -> bool:
	if value.is_empty() or value.is_absolute_path() or value.contains("\\"):
		return false
	for component in value.split("/", false):
		if component.is_empty() or component == "." or component == "..":
			return false
	return true


func _reset() -> void:
	_root = ""
	_manifest_path = ""
	_manifest = {}
	_assets_by_id = {}
	_screens_by_id = {}
	_textures_by_hash = {}
	_status = {"ok": false, "error": "retail UI cache has not been opened"}


func _fail(message: String) -> Dictionary:
	_status = {"ok": false, "error": message, "presentation_root": _root}
	return _status.duplicate(true)
