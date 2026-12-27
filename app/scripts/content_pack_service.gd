class_name FMContentPackService
extends RefCounted

const PACK_ID_PATTERN := "^(retail|mod):[a-z0-9][a-z0-9._-]*$"
const MOD_ID_PATTERN := "^mod:[a-z0-9._-]+:[a-z0-9._-]+$"
const STARS := ["sun", "moon", "venus", "mercury", "mars", "jupiter", "saturn", "uranus", "pluto", "neptune"]


func sample_card(pack_id: String = "fmport.studio") -> Dictionary:
	return {
		"id": "mod:%s:asterion-wayfinder" % pack_id,
		"name": "Asterion Wayfinder",
		"kind": "monster",
		"attack": 1450,
		"defense": 1200,
		"level": 4,
		"attribute": "starlight",
		"monster_type": "navigator",
		"guardian_stars": ["sun", "moon"],
		"artwork": null
	}


func build_manifest(pack_id: String, author: String, card: Dictionary, asset_licenses: Array = []) -> Dictionary:
	var manifest := {
		"schema_version": 1,
		"id": "mod:%s" % pack_id,
		"version": "0.1.0",
		"content_hash": "",
		"dependencies": [],
		"declares_retail_overrides": false,
		"cards": [card.duplicate(true)],
		"duelists": [],
		"fusions": [],
		"rulesets": [],
		"modes": [],
		"asset_licenses": asset_licenses.duplicate(true)
	}
	manifest["content_hash"] = compute_hash(manifest)
	return manifest


func compute_hash(manifest: Dictionary) -> String:
	var hashable := manifest.duplicate(true)
	hashable.erase("content_hash")
	return _canonical_json(hashable).sha256_text()


func validate_manifest(manifest: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	var referenced_assets := {}
	if typeof(manifest.get("schema_version")) not in [TYPE_INT, TYPE_FLOAT] or manifest.schema_version != 1:
		errors.append("schema_version must be 1")
	var pack_id := str(manifest.get("id", ""))
	var pack_regex := RegEx.new()
	pack_regex.compile(PACK_ID_PATTERN)
	if not pack_id.begins_with("mod:") or pack_regex.search(pack_id) == null:
		errors.append("Use a lowercase pack name with letters, digits, dots or hyphens.")
	if str(manifest.get("version", "")) != "0.1.0" and not _is_semver(str(manifest.get("version", ""))):
		errors.append("version must use semantic x.y.z form")
	if bool(manifest.get("declares_retail_overrides", false)):
		errors.append("workshop export cannot enable retail overrides")
	if typeof(manifest.get("dependencies", null)) != TYPE_ARRAY:
		errors.append("dependencies must be an array")
	if typeof(manifest.get("cards", null)) != TYPE_ARRAY:
		errors.append("cards must be an array")
	else:
		var id_regex := RegEx.new()
		id_regex.compile(MOD_ID_PATTERN)
		var seen_ids := {}
		for index in range(manifest["cards"].size()):
			var card: Variant = manifest["cards"][index]
			if typeof(card) != TYPE_DICTIONARY:
				errors.append("card %d is not an object" % (index + 1))
				continue
			for key in ["id", "name", "kind", "description", "attribute", "monster_type"]:
				if not card.get(key, "") is String:
					errors.append("Invalid %s in card %d." % [key, index + 1])
			var card_id := str(card.get("id", ""))
			if seen_ids.has(card_id):
				errors.append("card %d duplicates id %s" % [index + 1, card_id])
			seen_ids[card_id] = true
			if id_regex.search(card_id) == null:
				errors.append("card %d requires a mod:namespace:id identifier" % (index + 1))
			if not card_id.begins_with("%s:" % pack_id):
				errors.append("card %d must use this pack's namespace" % (index + 1))
			if str(card.get("name", "")).strip_edges().is_empty():
				errors.append("card %d requires a name" % (index + 1))
			if str(card.get("kind")) != "monster":
				errors.append("Studio supports monsters only.")
			for key in ["attack", "defense", "level"]:
				var number: Variant = card.get(key, 1 if key == "level" else -1)
				if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(number) or number != int(number) or number < (1 if key == "level" else 0) or number > (12 if key == "level" else 9999):
					errors.append("Invalid %s for card %d." % [key, index + 1])
			var stars: Variant = card.get("guardian_stars", [])
			if typeof(stars) != TYPE_ARRAY or stars.size() != 2:
				errors.append("card %d requires exactly two guardian stars" % (index + 1))
			elif stars[0] not in STARS or stars[1] not in STARS or stars[0] == stars[1]:
				errors.append("Choose two different guardian stars for card %d." % (index + 1))
			var artwork: Variant = card.get("artwork", null)
			if typeof(artwork) != TYPE_NIL:
				if typeof(artwork) != TYPE_STRING or str(artwork).is_empty() or not _is_safe_archive_path(str(artwork)):
					errors.append("card %d artwork must be a safe relative archive path or null" % (index + 1))
				else:
					referenced_assets[str(artwork)] = true
		var cards := seen_ids.duplicate()
		var pairs := {}
		if manifest.get("fusions") is Array:
			for recipe in manifest.fusions:
				if not recipe is Dictionary:
					errors.append("Invalid fusion record.")
					continue
				var id := str(recipe.get("id", ""))
				if not id.begins_with(pack_id + ":") or id_regex.search(id) == null or seen_ids.has(id):
					errors.append("Invalid or duplicate fusion ID: " + id)
				seen_ids[id] = true
				var ingredients := PackedStringArray()
				for key in ["left_card_id", "right_card_id", "result_card_id"]:
					var ref := str(recipe.get(key, ""))
					var num := ref.trim_prefix("retail:").to_int()
					if not cards.has(ref) and (num < 1 or num > 722 or ref != "retail:%04d" % num):
						errors.append("Unknown card in fusion: " + ref)
					if key != "result_card_id":
						ingredients.append(ref)
				ingredients.sort()
				var pair := "+".join(ingredients)
				if pairs.has(pair):
					errors.append("These materials already have a recipe in this pack.")
				pairs[pair] = true
		if manifest.get("duelists") is Array:
			for item in manifest.duelists:
				if not item is Dictionary or not item.get("deck") is Array or item.deck.size() != 40:
					errors.append("Each deck and opponent requires exactly 40 cards.")
					continue
				var id := str(item.get("id", ""))
				if not id.begins_with(pack_id + ":") or id_regex.search(id) == null or seen_ids.has(id):
					errors.append("Invalid or duplicate roster ID: " + id)
				seen_ids[id] = true
				if not item.get("name") is String or item.name.strip_edges().is_empty() or item.name.to_utf8_buffer().size() > 128:
					errors.append("Give each deck and opponent a short name.")
				var level: Variant = item.get("ai_level")
				if typeof(level) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(level) or level != int(level) or int(level) not in [0,1,2]:
					errors.append("Select a player deck or a supported opponent strategy.")
				for ref in item.deck:
					var num := str(ref).trim_prefix("retail:").to_int()
					if not cards.has(ref) and (num < 1 or num > 722 or ref != "retail:%04d" % num):
						errors.append("Unknown card in deck: " + str(ref))
						break
	if typeof(manifest.get("modes", null)) != TYPE_ARRAY:
		errors.append("modes must be an array")
	for collection in ["duelists", "fusions", "rulesets"]:
		if typeof(manifest.get(collection, null)) != TYPE_ARRAY:
			errors.append("%s must be an array" % collection)
	var licensed_assets := {}
	if typeof(manifest.get("asset_licenses", null)) != TYPE_ARRAY:
		errors.append("asset_licenses must be an array")
	else:
		for index in range(manifest["asset_licenses"].size()):
			var license_entry: Variant = manifest["asset_licenses"][index]
			if typeof(license_entry) != TYPE_DICTIONARY:
				errors.append("asset license %d is not an object" % (index + 1))
				continue
			var asset_path := str(license_entry.get("path", ""))
			if not _is_safe_archive_path(asset_path):
				errors.append("asset license %d requires a safe relative path" % (index + 1))
			elif licensed_assets.has(asset_path):
				errors.append("asset license %d duplicates path %s" % [index + 1, asset_path])
			else:
				licensed_assets[asset_path] = true
			if str(license_entry.get("license", "")).strip_edges().is_empty():
				errors.append("asset license %d requires a license identifier" % (index + 1))
			if str(license_entry.get("author", "")).strip_edges().is_empty():
				errors.append("asset license %d requires an author" % (index + 1))
			var asset_sha256 := str(license_entry.get("sha256", ""))
			if not _is_sha256(asset_sha256):
				errors.append("asset license %d requires the asset's lowercase SHA-256" % (index + 1))
	for asset_path in referenced_assets:
		if not licensed_assets.has(asset_path):
			errors.append("artwork %s requires an asset_licenses entry" % asset_path)
	var expected_hash := compute_hash(manifest)
	if str(manifest.get("content_hash", "")) != expected_hash:
		errors.append("content_hash does not match the manifest payload")
	return errors


func manifest_text(manifest: Dictionary) -> String:
	return _canonical_json(manifest) + "\n"


func _asset_bytes(source: Variant) -> PackedByteArray:
	return source if source is PackedByteArray else FileAccess.get_file_as_bytes(str(source))


func export_pack(path: String, manifest: Dictionary, author: String, asset_sources: Dictionary = {}) -> Dictionary:
	var errors := validate_manifest(manifest)
	if not errors.is_empty():
		return {"ok": false, "errors": errors, "path": path}
	var licensed_paths := {}
	for license_entry in manifest.get("asset_licenses", []):
		if typeof(license_entry) == TYPE_DICTIONARY:
			licensed_paths[str(license_entry.get("path", ""))] = true
	for asset_path in licensed_paths:
		if not asset_sources.has(asset_path):
			errors.append("licensed asset %s has no selected source file" % asset_path)
		elif not asset_sources[asset_path] is PackedByteArray and not FileAccess.file_exists(str(asset_sources[asset_path])):
			errors.append("asset source does not exist for %s" % asset_path)
		else:
			var declared_sha := ""
			for license_entry in manifest.get("asset_licenses", []):
				if typeof(license_entry) == TYPE_DICTIONARY and str(license_entry.get("path", "")) == asset_path:
					declared_sha = str(license_entry.get("sha256", ""))
					break
			var source_sha := _sha256_bytes(_asset_bytes(asset_sources[asset_path]))
			if source_sha != declared_sha:
				errors.append("asset source SHA-256 does not match the manifest for %s" % asset_path)
	for asset_path in asset_sources:
		if not licensed_paths.has(str(asset_path)):
			errors.append("asset source %s has no asset_licenses entry" % asset_path)
	if not errors.is_empty():
		return {"ok": false, "errors": errors, "path": path}
	var target := path
	if not target.to_lower().ends_with(".fmpack"):
		target += ".fmpack"
	var parent := target.get_base_dir()
	if not parent.is_empty() and not DirAccess.dir_exists_absolute(parent):
		var mkdir_error := DirAccess.make_dir_recursive_absolute(parent)
		if mkdir_error != OK:
			return {"ok": false, "errors": PackedStringArray(["Cannot create export folder"]), "path": target}
	var staging := target + "." + Crypto.new().generate_random_bytes(8).hex_encode() + ".tmp"
	var packer := ZIPPacker.new()
	var open_error := packer.open(staging, ZIPPacker.APPEND_CREATE)
	if open_error != OK:
		return {"ok": false, "errors": PackedStringArray(["Cannot open ZIP for writing (%d)" % open_error]), "path": target}
	var result := packer.start_file("manifest.json")
	if result == OK:
		result = packer.write_file(manifest_text(manifest).to_utf8_buffer())
	packer.close_file()
	if result == OK:
		result = packer.start_file("README.txt")
	if result == OK:
		var readme := "FM Port content pack\n\nAuthor: %s\nThis pack contains authored content only and no retail assets.\n" % author
		result = packer.write_file(readme.to_utf8_buffer())
	packer.close_file()
	if result == OK:
		var asset_paths: Array = asset_sources.keys()
		asset_paths.sort()
		for asset_path in asset_paths:
			result = packer.start_file(str(asset_path))
			if result != OK:
				break
			result = packer.write_file(_asset_bytes(asset_sources[asset_path]))
			packer.close_file()
			if result != OK:
				break
	var closed := packer.close()
	if result == OK:
		result = closed
	if result != OK:
		DirAccess.remove_absolute(staging)
		return {"ok": false, "errors": PackedStringArray(["ZIP write failed (%d)" % result]), "path": target}
	var validation := validate_pack(staging)
	if not validation.ok or DirAccess.rename_absolute(staging, target) != OK:
		DirAccess.remove_absolute(staging)
		if validation.ok:
			return {"ok": false, "errors": PackedStringArray(["Cannot install the verified pack. Choose a new filename."]), "path": target}
	validation["path"] = target
	return validation


func validate_pack(path: String) -> Dictionary:
	var reader := ZIPReader.new()
	var error := reader.open(path)
	if error != OK:
		return {"ok": false, "errors": PackedStringArray(["Not a readable ZIP archive (%d)" % error]), "path": path}
	var files := reader.get_files()
	var unique := {}
	for entry in files:
		if unique.has(entry) or (entry not in ["manifest.json", "README.txt"] and not _is_safe_archive_path(entry)):
			reader.close()
			return {"ok": false, "errors": PackedStringArray(["Duplicate or unsafe archive path."]), "path": path}
		unique[entry] = true
	if not files.has("manifest.json"):
		reader.close()
		return {"ok": false, "errors": PackedStringArray(["Archive is missing manifest.json"]), "path": path}
	var bytes := reader.read_file("manifest.json")
	var manifest_text := bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(manifest_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		reader.close()
		return {"ok": false, "errors": PackedStringArray(["manifest.json is not valid JSON"]), "path": path}
	var errors := validate_manifest(parsed)
	if not errors.is_empty():
		reader.close()
		return {"ok": false, "errors": errors, "path": path}
	var assets := {}
	var licensed_paths := {}
	for license_entry in parsed.get("asset_licenses", []):
		if typeof(license_entry) == TYPE_DICTIONARY:
			var asset_path := str(license_entry.get("path", ""))
			licensed_paths[asset_path] = true
			if not files.has(asset_path):
				errors.append("archive is missing licensed asset %s" % asset_path)
			else:
				assets[asset_path] = reader.read_file(asset_path)
				if _sha256_bytes(assets[asset_path]) != str(license_entry.get("sha256", "")):
					errors.append("archive asset SHA-256 does not match the manifest for %s" % asset_path)
	for archive_path in files:
		if archive_path not in ["manifest.json", "README.txt"] and not licensed_paths.has(archive_path):
			errors.append("archive asset %s has no asset_licenses entry" % archive_path)
	reader.close()
	return {"ok": errors.is_empty(), "errors": errors, "manifest": parsed, "manifest_text": manifest_text, "files": files, "assets": assets, "path": path}


func _is_semver(value: String) -> bool:
	var regex := RegEx.new()
	regex.compile("^[0-9]+\\.[0-9]+\\.[0-9]+$")
	return regex.search(value) != null


func _is_sha256(value: String) -> bool:
	var regex := RegEx.new()
	regex.compile("^[0-9a-f]{64}$")
	return regex.search(value) != null


func file_sha256(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return _sha256_bytes(FileAccess.get_file_as_bytes(path))


func _sha256_bytes(bytes: PackedByteArray) -> String:
	var hashing := HashingContext.new()
	if hashing.start(HashingContext.HASH_SHA256) != OK:
		return ""
	hashing.update(bytes)
	return hashing.finish().hex_encode()


func _is_safe_archive_path(value: String) -> bool:
	if value.is_empty() or value.begins_with("/") or value.contains("\\") or value.contains(":"):
		return false
	for part in value.split("/"):
		if part.is_empty() or part in [".", ".."]:
			return false
	return value not in ["manifest.json", "README.txt"]


func _canonical_json(value: Variant) -> String:
	match typeof(value):
		TYPE_DICTIONARY:
			var keys: Array = value.keys()
			keys.sort_custom(func(left: Variant, right: Variant) -> bool: return str(left) < str(right))
			var fields := PackedStringArray()
			for key: Variant in keys:
				fields.append("%s:%s" % [JSON.stringify(str(key)), _canonical_json(value[key])])
			return "{%s}" % ",".join(fields)
		TYPE_ARRAY:
			var items := PackedStringArray()
			for item: Variant in value:
				items.append(_canonical_json(item))
			return "[%s]" % ",".join(items)
		TYPE_FLOAT:
			var number: float = value
			if number == floor(number):
				return str(int(number))
			return JSON.stringify(number, "", false)
		_:
			return JSON.stringify(value, "", false)
