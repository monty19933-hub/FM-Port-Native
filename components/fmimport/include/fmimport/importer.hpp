#pragma once

#include <cstdint>
#include <filesystem>
#include <stdexcept>
#include <string>
#include <vector>

namespace fmimport {

inline constexpr std::uint32_t kCacheVersion = 1;
inline constexpr std::uint32_t kRawSectorSize = 2352;
inline constexpr std::uint32_t kIsoLogicalSectorSize = 2048;
inline constexpr const char* kSupportedUsaBinSha256 =
    "6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c";
inline constexpr const char* kSupportedUsaNativePayloadSha256 =
    "189ac80f314998beebda402838476fa02806be6b88b7d50cf124bb7454380808";

class Error final : public std::runtime_error {
public:
    using std::runtime_error::runtime_error;
};

struct CueSheet {
    std::filesystem::path cue_path;
    std::filesystem::path bin_path;
    std::string bin_filename;
    std::string track_mode;
};

struct IsoFileEntry {
    std::string path;
    std::uint32_t lba = 0;
    std::uint64_t iso_size = 0;
    std::uint32_t sector_count = 0;
    std::uint32_t form1_sector_count = 0;
    std::uint32_t form2_sector_count = 0;
    std::string logical_sha256;
    bool raw_extent_preserved = false;
    std::string raw_extent_sha256;
};

struct DiscManifest {
    std::uint32_t cache_version = kCacheVersion;
    std::string cue_filename;
    std::string cue_sha256;
    std::string bin_filename;
    std::string bin_sha256;
    std::uint64_t bin_size = 0;
    std::uint64_t sector_count = 0;
    bool supported = false;
    std::vector<IsoFileEntry> files;
};

struct CardDefinition {
    std::uint16_t retail_id = 0;
    std::string name;
    std::string description;
    std::uint16_t attack = 0;
    std::uint16_t defense = 0;
    std::uint8_t guardian_star_1 = 0;
    std::uint8_t guardian_star_2 = 0;
    std::uint8_t type = 0;
    std::uint8_t level = 0;
    std::uint8_t attribute = 0;
    std::uint32_t starchip_cost = 0;
    std::string password;
};

struct DuelistDefinition {
    std::uint8_t retail_id = 0;
    std::string name;
    std::vector<std::uint16_t> deck_weights;
    std::vector<std::uint16_t> sa_pow_weights;
    std::vector<std::uint16_t> bcd_pow_weights;
    std::vector<std::uint16_t> sa_tec_weights;
};

struct FusionDefinition {
    std::uint16_t material_1 = 0;
    std::uint16_t material_2 = 0;
    std::uint16_t result = 0;
};

struct EquipDefinition {
    std::uint16_t equip_card = 0;
    std::vector<std::uint16_t> compatible_monsters;
};

struct RetailCatalog {
    std::vector<CardDefinition> cards;
    std::vector<DuelistDefinition> duelists;
    std::vector<FusionDefinition> fusions;
    std::vector<EquipDefinition> equips;
};

struct InspectResult {
    DiscManifest manifest;
    std::string json;
};

struct ImportResult {
    DiscManifest manifest;
    RetailCatalog catalog;
    std::filesystem::path cache_path;
    std::string normalized_payload_sha256;
    std::string native_content_sha256;
};

struct VerifyResult {
    bool ok = false;
    std::size_t verified_files = 0;
    std::size_t verified_assets = 0;
    std::string source_sha256;
    std::string normalized_payload_sha256;
    std::string native_content_sha256;
};

// Independently versioned presentation data is deliberately not counted as
// part of the legacy cache-v1/native-content-v1 contract. This result reports
// both the unchanged base verification and the retail UI extension.
struct RetailUiVerifyResult {
    bool ok = false;
    std::size_t verified_base_files = 0;
    std::size_t verified_base_assets = 0;
    std::size_t verified_ui_files = 0;
    std::size_t verified_ui_assets = 0;
    std::string source_sha256;
    std::string manifest_sha256;
};

// The parser intentionally accepts only the preservation baseline: one binary
// track, MODE2/2352, starting at 00:00:00.
CueSheet parse_cue(const std::filesystem::path& cue_path);

std::string sha256_file(const std::filesystem::path& path);
std::string sha256_string(const std::string& value);

InspectResult inspect_disc(const std::filesystem::path& cue_path);
ImportResult import_disc(const std::filesystem::path& cue_path,
                         const std::filesystem::path& cache_path);
VerifyResult verify_cache(const std::filesystem::path& cue_path,
                          const std::filesystem::path& cache_path);
// Verifies every legacy cache artifact against the exact disc, then atomically
// adds catalog/native_content.json. Existing extracted files are never rebuilt
// or replaced. An unexpected pre-existing native contract is rejected.
VerifyResult upgrade_native_content(const std::filesystem::path& cue_path,
                                    const std::filesystem::path& cache_path);
// Verifies the complete base cache before atomically adding the proven retail
// UI pages and exact title layout under presentation/retail-ui-v1. Existing
// content is accepted only when it is byte-identical to the current contract
// or the immediately preceding four-page contract eligible for safe promotion.
RetailUiVerifyResult upgrade_retail_ui(const std::filesystem::path& cue_path,
                                       const std::filesystem::path& cache_path);
RetailUiVerifyResult verify_retail_ui(const std::filesystem::path& cue_path,
                                      const std::filesystem::path& cache_path);
// Additive name-entry page/CLUT contract; authenticates v1 before reading or
// adding v2, and never overwrites unexpected pre-existing extension bytes.
RetailUiVerifyResult upgrade_retail_ui_v2(const std::filesystem::path& cue_path,
                                          const std::filesystem::path& cache_path);
RetailUiVerifyResult verify_retail_ui_v2(const std::filesystem::path& cue_path,
                                         const std::filesystem::path& cache_path);

RetailCatalog decode_retail_catalog(const std::filesystem::path& cue_path);

std::string disc_manifest_json(const DiscManifest& manifest, bool imported);
std::string cards_json(const std::vector<CardDefinition>& cards);
std::string duelists_json(const std::vector<DuelistDefinition>& duelists);
std::string fusions_json(const std::vector<FusionDefinition>& fusions);
std::string equips_json(const std::vector<EquipDefinition>& equips);

// Native Mode reads this versioned, deterministic document directly. The
// normalized payload hash is SHA-256 over the exact compact JSON returned by
// native_payload_json(); native_content.json embeds those bytes unchanged.
std::string native_payload_json(const RetailCatalog& catalog);
std::string native_payload_sha256(const RetailCatalog& catalog);
std::string native_content_json(const DiscManifest& manifest,
                                const RetailCatalog& catalog,
                                const std::string& assets_manifest);

} // namespace fmimport
