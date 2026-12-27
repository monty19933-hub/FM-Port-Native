class_name FMNativeBridge
extends RefCounted

const CATALOG_SCHEMA := "fmcore.retail-catalog.v1"
const DUEL_SCHEMA := "fmcore.retail-duel.v1"
const CAMPAIGN_SCHEMA := "fmcore.retail-campaign.v1"
const TRADE_SCHEMA := "fmcore.retail-trade.v1"

var executable := ""


func _init(path: String = "") -> void:
	executable = path


func available() -> bool:
	return not executable.is_empty() and FileAccess.file_exists(executable)


func retail_catalog(cache_dir: String) -> Dictionary:
	return _run(PackedStringArray(["retail-catalog", cache_dir]), CATALOG_SCHEMA)


func new_duel(cache_dir: String, opponent_id: String, seed: int, session_file: String, player_template_id: String = "") -> Dictionary:
	var arguments := PackedStringArray([
		"retail-duel", "new", cache_dir, opponent_id, str(seed), session_file
	])
	if not player_template_id.is_empty():
		arguments.append(player_template_id)
	return _run(arguments, DUEL_SCHEMA)


func studio(operation: String, cache_dir: String, manifest: String, session: String = "", value: String = "", seed: int = 0, deck: Array = []) -> Dictionary:
	var args := PackedStringArray(["workshop-duel", operation, cache_dir, manifest])
	if operation != "validate":
		args.append(session)
	if operation in ["new", "action", "free"]:
		args.append(value)
	if operation == "free":
		args.append(str(seed))
		args.append_array(PackedStringArray(deck))
	return _run(args, "fmcore.workshop.v1" if operation == "validate" else DUEL_SCHEMA)


func duel_status(cache_dir: String, session_file: String) -> Dictionary:
	return _run(PackedStringArray(["retail-duel", "status", cache_dir, session_file]), DUEL_SCHEMA)


func load_duel(cache_dir: String, session_file: String) -> Dictionary:
	return _run(PackedStringArray(["retail-duel", "load", cache_dir, session_file]), DUEL_SCHEMA)


func save_duel(cache_dir: String, session_file: String, destination_file: String) -> Dictionary:
	return _run(PackedStringArray(["retail-duel", "save", cache_dir, session_file, destination_file]), DUEL_SCHEMA)


func apply_action(cache_dir: String, session_file: String, action_id: String) -> Dictionary:
	return _run(PackedStringArray(["retail-duel", "action", cache_dir, session_file, action_id]), DUEL_SCHEMA)


func autoplay(cache_dir: String, opponent_id: String, seed: int, session_file: String, player_template_id: String = "") -> Dictionary:
	var arguments := PackedStringArray([
		"retail-duel", "autoplay", cache_dir, opponent_id, str(seed), session_file
	])
	if not player_template_id.is_empty():
		arguments.append(player_template_id)
	return _run(arguments, DUEL_SCHEMA)


## `drops` is how many cards each won duel brings, 1 to 15.
func new_campaign(cache_dir: String, profile_name: String, seed: int, save_file: String, opening := false, drops := 1) -> Dictionary:
	return _run(PackedStringArray(["retail-campaign", "opening" if opening else "new", cache_dir, profile_name, str(seed), save_file, str(drops)]), CAMPAIGN_SCHEMA)


func pack_campaign(operation: String, cache_dir: String, manifest: String, save_file: String, args: Array = []) -> Dictionary:
	var command := PackedStringArray(["workshop-campaign", operation, cache_dir, manifest, save_file])
	command.append_array(PackedStringArray(args))
	return _run(command, CAMPAIGN_SCHEMA)


func equip_deck(cache_dir: String, save_file: String, revision: int, cards: Array, manifest := "") -> Dictionary:
	var payload := [str(revision)] + cards
	if not manifest.is_empty():
		return pack_campaign("deck",cache_dir,manifest,save_file,payload)
	return _run(PackedStringArray(["retail-campaign","deck",cache_dir,save_file]+payload), CAMPAIGN_SCHEMA)


func prepare_duel(cache_dir: String, save_file: String, revision: int, choice: String, cards: Array, manifest := "") -> Dictionary:
	var payload := [str(revision),choice] + cards
	if not manifest.is_empty():
		return pack_campaign("prepare",cache_dir,manifest,save_file,payload)
	return _run(PackedStringArray(["retail-campaign","prepare",cache_dir,save_file]+payload), CAMPAIGN_SCHEMA)


func exchange(cache_dir: String, save_file: String, revision: int, code: String, manifest := "") -> Dictionary:
	if not manifest.is_empty():
		return pack_campaign("exchange",cache_dir,manifest,save_file,[str(revision),code])
	return _run(PackedStringArray(["retail-campaign","exchange",cache_dir,save_file,str(revision),code]), CAMPAIGN_SCHEMA)


func profile_duel(cache_dir: String, save_file: String, revision: int, operation: String, value := "") -> Dictionary:
	var command := PackedStringArray(["retail-campaign",operation,cache_dir,save_file,str(revision)])
	if operation!="leave":
		command.append(value)
	return _run(command,CAMPAIGN_SCHEMA)


func campaign_status(cache_dir: String, save_file: String) -> Dictionary:
	return _run(PackedStringArray(["retail-campaign", "status", cache_dir, save_file]), CAMPAIGN_SCHEMA)


func choose_campaign(cache_dir: String, save_file: String, choice_id: String) -> Dictionary:
	return _run(PackedStringArray(["retail-campaign", "choose", cache_dir, save_file, choice_id]), CAMPAIGN_SCHEMA)


func apply_campaign_action(cache_dir: String, save_file: String, action_id: String) -> Dictionary:
	return _run(PackedStringArray(["retail-campaign", "action", cache_dir, save_file, action_id]), CAMPAIGN_SCHEMA)


func autoplay_campaign(cache_dir: String, save_file: String) -> Dictionary:
	return _run(PackedStringArray(["retail-campaign", "autoplay", cache_dir, save_file]), CAMPAIGN_SCHEMA)


## Changes both saves, or neither of them.
func trade(cache_dir: String, first: String, second: String, revision: int, other: int, given: Array, received: Array) -> Dictionary:
	return _run(PackedStringArray(["retail-trade",cache_dir,first,second,str(revision),str(other),str(given.size())]+given+received),TRADE_SCHEMA)


func new_versus(cache_dir: String, first: String, second: String, points: Array, seed: int, session_file: String) -> Dictionary:
	return _run(PackedStringArray(["versus-duel","new",cache_dir,first,second,str(points[0]),str(points[1]),str(seed),session_file]),DUEL_SCHEMA)


func versus_action(cache_dir: String, session_file: String, action_id: String) -> Dictionary:
	return _run(PackedStringArray(["versus-duel","action",cache_dir,session_file,action_id]),DUEL_SCHEMA)


func _run(arguments: PackedStringArray, expected_schema: String) -> Dictionary:
	if not available():
		return _failure("bridge_missing", "The native fmcore bridge executable was not found.")
	var output: Array = []
	var code := OS.execute(executable, arguments, output, true, false)
	var raw := ""
	for chunk: Variant in output:
		raw += str(chunk)
	var normalized := raw.strip_edges()
	if not normalized.begins_with("{"):
		return _failure("invalid_bridge_json", "fmcore returned invalid JSON (exit %d)." % code, raw)
	var parsed: Variant = JSON.parse_string(normalized)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _failure("invalid_bridge_json", "fmcore returned invalid JSON (exit %d)." % code, raw)
	var value: Dictionary = parsed
	if code != 0 or not bool(value.get("ok", false)):
		value["process_exit_code"] = code
		value["raw_output"] = raw
		return value
	if str(value.get("schema", "")) != expected_schema:
		return _failure("unexpected_schema", "Expected %s, received %s." % [expected_schema, value.get("schema", "missing")], raw)
	value["process_exit_code"] = code
	return value


func _failure(code: String, message: String, raw: String = "") -> Dictionary:
	return {
		"schema": "fmcore.bridge-error.v1",
		"ok": false,
		"error": {"code": code, "message": message},
		"raw_output": raw
	}
