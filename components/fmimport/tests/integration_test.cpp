#include "fmimport/importer.hpp"

#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>

namespace {

void require(bool condition, const std::string& message) {
    if (!condition) throw std::runtime_error(message);
}

struct TempCache {
    std::filesystem::path path;
    ~TempCache() {
        std::error_code ignored;
        std::filesystem::remove_all(path, ignored);
    }
};

std::string read_text(const std::filesystem::path& path) {
    std::ifstream input(path, std::ios::binary);
    if (!input.is_open()) throw std::runtime_error("could not read text fixture");
    return std::string(std::istreambuf_iterator<char>(input),
                       std::istreambuf_iterator<char>());
}

void write_text(const std::filesystem::path& path, const std::string& text) {
    std::ofstream output(path, std::ios::binary | std::ios::trunc);
    if (!output.is_open()) throw std::runtime_error("could not write text fixture");
    output.write(text.data(), static_cast<std::streamsize>(text.size()));
    if (!output.good()) throw std::runtime_error("could not finish text fixture");
}

void replace_once(std::string& text,
                  const std::string& current,
                  const std::string& replacement) {
    const auto offset = text.find(current);
    if (offset == std::string::npos ||
        text.find(current, offset + current.size()) != std::string::npos) {
        throw std::runtime_error("retail UI predecessor fixture marker mismatch");
    }
    text.replace(offset, current.size(), replacement);
}

} // namespace

int main(int argc, char** argv) {
    if (argc != 2) {
        std::cerr << "usage: fmimport-integration-test <supported.cue>\n";
        return 64;
    }
    try {
        const std::filesystem::path cue = argv[1];
        const auto source = fmimport::parse_cue(cue);
        const auto before = fmimport::sha256_file(source.bin_path);
        require(before == fmimport::kSupportedUsaBinSha256, "supplied integration BIN hash mismatch");

        const auto inspection = fmimport::inspect_disc(cue);
        require(inspection.manifest.supported, "supported disc was not recognized");
        require(inspection.manifest.files.size() == 9, "expected 9 ISO files");
        const auto unique = std::chrono::high_resolution_clock::now().time_since_epoch().count();
        TempCache cache{std::filesystem::temp_directory_path() /
                        ("fmimport-private-integration-" + std::to_string(unique))};

        const auto imported = fmimport::import_disc(cue, cache.path);
        require(imported.catalog.cards.size() == 722, "card count mismatch");
        require(imported.catalog.duelists.size() == 39, "duelist count mismatch");
        require(imported.catalog.fusions.size() == 25131, "fusion count mismatch");
        require(imported.catalog.cards.front().name == "Blue-eyes White Dragon",
                "Blue-Eyes name mismatch");
        require(imported.catalog.cards.front().attack == 3000 &&
                    imported.catalog.cards.front().defense == 2500,
                "Blue-Eyes stats mismatch");
        require(imported.catalog.cards.front().password == "89631139" &&
                    imported.catalog.cards.front().starchip_cost == 999999,
                "Blue-Eyes shop data mismatch");
        require(std::filesystem::file_size(cache.path / "raw/DATA/MASTER.XA.raw2352") ==
                    2804ULL * 2352ULL,
                "MASTER.XA raw extent size mismatch");
        require(std::filesystem::file_size(cache.path / "raw/DATA/MOVIE.STR.raw2352") ==
                    17300ULL * 2352ULL,
                "MOVIE.STR raw extent size mismatch");
        require(std::filesystem::is_regular_file(cache.path / "images/full/0001.png"),
                "full-art PNG missing");
        require(std::filesystem::is_regular_file(cache.path / "images/thumbnails/0722.png"),
                "thumbnail PNG missing");

        const auto native_path = cache.path / "catalog/native_content.json";
        require(std::filesystem::is_regular_file(native_path), "native content contract missing");
        require(imported.normalized_payload_sha256 ==
                    fmimport::kSupportedUsaNativePayloadSha256,
                "native payload fingerprint mismatch");
        require(imported.native_content_sha256 == fmimport::sha256_file(native_path),
                "reported native content file hash mismatch");
        std::ifstream native_input(native_path, std::ios::binary);
        const std::string native_text((std::istreambuf_iterator<char>(native_input)),
                                      std::istreambuf_iterator<char>());
        require(native_text.find("\"schema\": \"fm.native-content.v1\"") != std::string::npos,
                "native content schema missing");
        require(native_text.find("\"guardian_star_1\":{\"id\":8,\"name\":\"sun\"}") !=
                    std::string::npos,
                "native guardian-star identifier is not normalized");
        require(native_text.find("\"deck_weights\":[") != std::string::npos &&
                    native_text.find("\"drop_pools\":{\"sa_pow\":[") != std::string::npos,
                "native duelist weight pools missing");

        // Exercise the non-destructive migration used for an existing legacy
        // cache. Only native_content.json is removed; representative legacy
        // hashes must remain byte-identical across the upgrade.
        const auto legacy_manifest_hash = fmimport::sha256_file(cache.path / "disc_manifest.json");
        const auto legacy_wa_hash = fmimport::sha256_file(cache.path / "files/DATA/WA_MRG.MRG");
        const auto legacy_art_hash = fmimport::sha256_file(cache.path / "images/full/0001.png");
        require(std::filesystem::remove(native_path), "could not create legacy-cache fixture");
        const auto upgraded = fmimport::upgrade_native_content(cue, cache.path);
        require(upgraded.ok && upgraded.verified_files == 19 && upgraded.verified_assets == 1444,
                "native cache upgrade verification count mismatch");
        require(fmimport::sha256_file(native_path) == imported.native_content_sha256,
                "upgraded native content differs from clean import");
        require(fmimport::sha256_file(cache.path / "disc_manifest.json") == legacy_manifest_hash &&
                    fmimport::sha256_file(cache.path / "files/DATA/WA_MRG.MRG") == legacy_wa_hash &&
                    fmimport::sha256_file(cache.path / "images/full/0001.png") == legacy_art_hash,
                "native upgrade changed a legacy cache artifact");

        const auto verified = fmimport::verify_cache(cue, cache.path);
        require(verified.ok, "cache verification did not pass");
        require(verified.verified_assets == 1444, "asset verification count mismatch");
        require(verified.verified_files == 19, "verified native cache file count mismatch");
        require(verified.normalized_payload_sha256 ==
                    fmimport::kSupportedUsaNativePayloadSha256,
                "verified native payload fingerprint mismatch");

        // The retail UI cache is an independent, additive contract. It must
        // not alter the version-1 cache or native gameplay payload.
        const auto base_manifest_before_ui =
            fmimport::sha256_file(cache.path / "disc_manifest.json");
        const auto base_wa_before_ui =
            fmimport::sha256_file(cache.path / "files/DATA/WA_MRG.MRG");
        const auto native_before_ui = fmimport::sha256_file(native_path);
        const auto ui_upgraded = fmimport::upgrade_retail_ui(cue, cache.path);
        require(ui_upgraded.ok && ui_upgraded.verified_base_files == 19 &&
                    ui_upgraded.verified_base_assets == 1444 &&
                    ui_upgraded.verified_ui_files == 11 &&
                    ui_upgraded.verified_ui_assets == 9,
                "retail UI cache upgrade verification counts mismatch");
        require(ui_upgraded.manifest_sha256 ==
                    "f0a179f361ea1c4e17e3927ea1cbfd972c31a3aa45865ca3aac17aad8d3e8efe",
                "retail UI manifest fingerprint mismatch");
        const auto ui_root = cache.path / "presentation/retail-ui-v1";
        const auto ui_manifest_text = read_text(ui_root / "manifest.json");
        require(ui_manifest_text.find(
                    "\"id\": \"main-menu-label-page\"") != std::string::npos &&
                    ui_manifest_text.find(
                        "\"page_offset\": \"0x00000000\", \"page_length\": 65536, \"page_sha256\": \"8ff6800b0847f7c8929abef97b3255bcfaf11c1494bcc8bfd11115ce16a1c5c4\"") != std::string::npos &&
                    ui_manifest_text.find(
                        "\"decoded_index_sha256\": \"c76f51359977c7cad847ff3c954ad855d71e352826e95bd910fe89796f6c736f\"") != std::string::npos &&
                    ui_manifest_text.find(
                        "\"palette_offset\": \"0x00030000\", \"palette_length\": 512, \"palette_entries\": 256, \"palette_sha256\": \"a830c7dd2ec7a1e157ef28eb5a95313724c167504347865269a29326cdc1a2c5\"") != std::string::npos,
                "main-menu source page/index/CLUT provenance mismatch");
        require(ui_manifest_text.find("layouts/main-menu") == std::string::npos,
                "untraced main-menu placement was promoted as an exact screen layout");
        require(fmimport::sha256_file(ui_root / "pages/story-panel-palette-0.png") ==
                    "494039aa68c05760ea0fbfc4ff822fd7b842a3354b0b5854e0e2e4399cd85377" &&
                    fmimport::sha256_file(ui_root / "pages/story-panel-palette-1.png") ==
                    "91867ee1fb01bdc5b9622a74f55daf4aae9eec8b063d542b58e2803ddd743521" &&
                    fmimport::sha256_file(ui_root / "pages/retail-font.png") ==
                    "e4c9fe7d1bc1ad99466f559d2526d22c54f0bd6d7c94fb733c4e96ebee6d4366" &&
                    fmimport::sha256_file(ui_root / "pages/general-ui-icons.png") ==
                    "2bf7ddf2ff768917acd5d6676e0d190c1c932b98c123bdd5e366913f3175d168" &&
                    fmimport::sha256_file(ui_root / "pages/title-background.png") ==
                    "dd578d7f6e46427667259519323a32b7e26fb3c2f3983a0be844078d18572e76" &&
                    fmimport::sha256_file(ui_root / "pages/title-logo.png") ==
                    "998f2a6b5a2e31df4270c51675adbf916441b26b2c3e18b03fb1d8b92c400ab4" &&
                    fmimport::sha256_file(ui_root / "pages/title-copyright.png") ==
                    "cae596381b1ff423d17ac2284801ca0f0c040d7c0d455a5cb6263c569885b419" &&
                    fmimport::sha256_file(ui_root / "pages/title-push-start.png") ==
                    "a75bb72dea78615a15ecbd825213079a9dfff2af7fb123a721eb63f0e0c1896d" &&
                    fmimport::sha256_file(ui_root / "pages/main-menu-labels.png") ==
                    "4656ec5483e9c90abace40c4471b85bae792d3efd0706923eeab946df0c97cb2" &&
                    fmimport::sha256_file(ui_root / "layouts/title-screen.json") ==
                    "a56ba1375dfe233124a0696a7a315e51a488008e4fe0ba0631f84d102b8dfc69",
                "retail UI PNG fingerprint mismatch");
        require(fmimport::sha256_file(cache.path / "disc_manifest.json") ==
                    base_manifest_before_ui &&
                    fmimport::sha256_file(cache.path / "files/DATA/WA_MRG.MRG") ==
                    base_wa_before_ui &&
                    fmimport::sha256_file(native_path) == native_before_ui,
                "retail UI upgrade changed a base cache/native payload artifact");

        const auto ui_idempotent = fmimport::upgrade_retail_ui(cue, cache.path);
        require(ui_idempotent.ok &&
                    ui_idempotent.verified_base_files == 19 &&
                    ui_idempotent.verified_base_assets == 1444 &&
                    ui_idempotent.manifest_sha256 == ui_upgraded.manifest_sha256,
                "second retail UI upgrade was not idempotent or changed legacy verification");

        const auto ui_tamper_path = ui_root / "pages/title-logo.png";
        char original_first_byte = 0;
        {
            std::fstream image(ui_tamper_path,
                               std::ios::binary | std::ios::in | std::ios::out);
            require(image.is_open(), "could not open retail UI tamper fixture");
            image.read(&original_first_byte, 1);
            require(image.good(), "could not read retail UI tamper fixture");
            image.seekp(0);
            const char replacement = 0;
            image.write(&replacement, 1);
            require(image.good(), "could not write retail UI tamper fixture");
        }
        bool unexpected_ui_rejected = false;
        try {
            (void)fmimport::upgrade_retail_ui(cue, cache.path);
        } catch (const fmimport::Error&) {
            unexpected_ui_rejected = true;
        }
        require(unexpected_ui_rejected,
                "retail UI upgrade accepted unexpected pre-existing bytes");
        require(fmimport::sha256_file(ui_tamper_path) !=
                    "998f2a6b5a2e31df4270c51675adbf916441b26b2c3e18b03fb1d8b92c400ab4",
                "retail UI upgrade overwrote the unexpected pre-existing file");
        {
            std::fstream image(ui_tamper_path,
                               std::ios::binary | std::ios::in | std::ios::out);
            require(image.is_open(), "could not reopen retail UI tamper fixture");
            image.write(&original_first_byte, 1);
            require(image.good(), "could not restore retail UI tamper fixture");
        }
        require(fmimport::sha256_file(ui_tamper_path) ==
                    "998f2a6b5a2e31df4270c51675adbf916441b26b2c3e18b03fb1d8b92c400ab4",
                "retail UI tamper fixture did not restore exactly");
        const auto ui_verified = fmimport::verify_retail_ui(cue, cache.path);
        require(ui_verified.ok && ui_verified.verified_ui_files == 11 &&
                    ui_verified.verified_ui_assets == 9 &&
                    ui_verified.manifest_sha256 == ui_upgraded.manifest_sha256,
                "retail UI verification failed");

        // Recreate the exact corrected eight-asset v0.5 extension from the
        // new deterministic manifest, then prove upgrade-ui authenticates and
        // atomically promotes that predecessor without touching the base cache.
        auto predecessor_manifest = read_text(ui_root / "manifest.json");
        const std::string menu_asset_marker =
            ",\n    {\"id\": \"main-menu-label-page\"";
        const auto menu_asset_begin = predecessor_manifest.find(menu_asset_marker);
        const auto assets_end = predecessor_manifest.find("\n  ],", menu_asset_begin);
        require(menu_asset_begin != std::string::npos &&
                    assets_end != std::string::npos,
                "could not isolate menu atlas in predecessor fixture");
        predecessor_manifest.erase(menu_asset_begin, assets_end - menu_asset_begin);
        replace_once(
            predecessor_manifest,
            "static source pages and CLUTs, deterministic decodes including the source-exact main-menu label atlas, plus the separately hashed exact title-screen GPU layout",
            "static source pages and CLUTs, deterministic decodes, plus the separately hashed exact title-screen GPU layout");
        replace_once(
            predecessor_manifest,
            "main-menu sprite crops, screen coordinates, draw order, runtime CLUT selection, animation or input timing; complete title pulse and transition timing",
            "untraced screen layouts, complete title pulse timing, runtime transitions or input timing");
        require(std::filesystem::remove(ui_root / "pages/main-menu-labels.png"),
                "could not remove menu atlas for predecessor fixture");
        write_text(ui_root / "manifest.json", predecessor_manifest);
        require(fmimport::sha256_file(ui_root / "manifest.json") ==
                    "83c8e475fc4c182f25ff0517e4c1afcfa2538c7865306267aeb7b6f501e19628",
                "generated predecessor fixture is not exact v0.5");
        const auto ui_migrated = fmimport::upgrade_retail_ui(cue, cache.path);
        require(ui_migrated.ok && ui_migrated.verified_ui_files == 11 &&
                    ui_migrated.verified_ui_assets == 9 &&
                    ui_migrated.manifest_sha256 == ui_upgraded.manifest_sha256 &&
                    fmimport::sha256_file(ui_root / "pages/main-menu-labels.png") ==
                        "4656ec5483e9c90abace40c4471b85bae792d3efd0706923eeab946df0c97cb2",
                "exact v0.5 retail UI cache did not migrate atomically");
        // Fresh imports include the additive name-entry extension. Existing
        // installations upgrade it independently, without changing v1.
        const auto v2_root = cache.path / "presentation/retail-ui-v2";
        const auto v1_before_v2 = fmimport::sha256_file(ui_root / "manifest.json");
        require(std::filesystem::is_regular_file(v2_root / "manifest.json"),
                "fresh import omitted the name-entry UI extension");
        const auto v2_verified = fmimport::verify_retail_ui_v2(cue, cache.path);
        require(v2_verified.ok && v2_verified.verified_ui_files == 5 &&
                    v2_verified.verified_ui_assets == 4 &&
                    v2_verified.manifest_sha256 ==
                        "41645f368f7682cbd903d386ea17600811fd1060d5c1db4b08487a96a831d6b7",
                "name-entry UI contract fingerprint or counts mismatch");
        const auto v2_document = read_text(v2_root / "manifest.json");
        require(v2_document.find("\"page_offset\":\"0x00F6F800\"") != std::string::npos &&
                    v2_document.find("\"palette_offset\":\"0x00F8FE00\"") != std::string::npos &&
                    v2_document.find("\"palette_offset\":\"0x00B610A0\"") != std::string::npos &&
                    v2_document.find("e47c55143a7c5a6f88f34f73dcf180b118d2c3fb78ef477b65e1cc59425779e9") != std::string::npos,
                "name-entry UI provenance is incomplete");
        require(fmimport::sha256_file(v2_root / "pages/name-entry-background-left.png") ==
                    "20ea5a09fcb5d60ff89baeafa471dd01ce6200a43167807f8fcf5e901a1b6771" &&
                    fmimport::sha256_file(v2_root / "pages/name-entry-background-right.png") ==
                        "22a8264de953da14093e4083a6e2c6b338932fc3754c6eb29c32d5552495f4e2" &&
                    fmimport::sha256_file(v2_root / "pages/name-entry-cursor.png") ==
                        "ab7c7f8aa7eeb5745287395cfa9d8e29caa2fbbbcac80874c3908f6375f4ee18" &&
                    fmimport::sha256_file(v2_root / "pages/retail-font-orange.png") ==
                        "af3b10840381456bef44f3d1c7998aa2f073136a9fff51ddfb533d55c0c00e42",
                "name-entry UI PNG fingerprint mismatch");
        const auto v2_idempotent = fmimport::upgrade_retail_ui_v2(cue, cache.path);
        require(v2_idempotent.ok && v2_idempotent.manifest_sha256 == v2_verified.manifest_sha256,
                "name-entry UI upgrade is not idempotent");
        write_text(v2_root / "manifest.json", v2_document + " ");
        const auto v2_tampered_hash = fmimport::sha256_file(v2_root / "manifest.json");
        bool v2_tamper_rejected = false;
        try {
            (void)fmimport::upgrade_retail_ui_v2(cue, cache.path);
        } catch (const fmimport::Error&) {
            v2_tamper_rejected = true;
        }
        require(v2_tamper_rejected &&
                    fmimport::sha256_file(v2_root / "manifest.json") == v2_tampered_hash,
                "name-entry UI upgrade accepted or overwrote unexpected bytes");
        write_text(v2_root / "manifest.json", v2_document);
        require(fmimport::sha256_file(ui_root / "manifest.json") == v1_before_v2 &&
                    fmimport::sha256_file(native_path) == native_before_ui &&
                    fmimport::sha256_file(cache.path / "files/DATA/WA_MRG.MRG") == base_wa_before_ui,
                "name-entry UI upgrade modified v1 or base-cache content");
        require(fmimport::sha256_file(source.bin_path) == before,
                "source BIN changed across import/verify");
        std::cout << "fmimport supported-disc integration test passed\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "fmimport integration test failure: " << error.what() << '\n';
        return 1;
    }
}
