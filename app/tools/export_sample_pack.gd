extends SceneTree


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 2 or arguments[0] != "--output":
		push_error("Usage: export_sample_pack.gd --output /absolute/path/Asterion-Wayfinder.fmpack")
		quit(64)
		return
	var output := arguments[1]
	var service := FMContentPackService.new()
	var card := service.sample_card("fmport.sample")
	var artwork_source := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir().path_join("samples/assets/asterion-wayfinder.png")
	var artwork_archive_path := "art/asterion-wayfinder.png"
	card["artwork"] = artwork_archive_path
	var asset_licenses := [{
		"path": artwork_archive_path,
		"license": "CC-BY-4.0",
		"author": "FM Port contributors with OpenAI image generation",
		"sha256": service.file_sha256(artwork_source)
	}]
	var manifest := service.build_manifest("fmport.sample", "FM Port contributors", card, asset_licenses)
	var result := service.export_pack(output, manifest, "FM Port contributors", {artwork_archive_path: artwork_source})
	if not bool(result.get("ok", false)):
		push_error("Sample pack export failed: %s" % " · ".join(result.get("errors", PackedStringArray())))
		quit(1)
		return
	print("FM_PORT_SAMPLE_PACK_OK " + JSON.stringify({
		"path": result.get("path", output),
		"id": manifest.get("id", ""),
		"content_hash": manifest.get("content_hash", ""),
		"card_id": card.get("id", ""),
		"artwork": artwork_archive_path
	}, "", false))
	quit(0)
