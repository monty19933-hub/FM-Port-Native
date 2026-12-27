#include "fmcore/fmcore.hpp"

#include <algorithm>
#include <charconv>
#include <iomanip>
#include <limits>
#include <set>
#include <sstream>
#include <tuple>
#include <type_traits>

namespace fmcore {
namespace {

constexpr std::size_t kMaximumWireItems = 1'000'000;

class StableHasher {
public:
    void add(std::string_view value) noexcept {
        add_number(value.size());
        for (const char raw_ch : value) {
            const auto ch = static_cast<unsigned char>(raw_ch);
            hash_ ^= ch;
            hash_ *= 1099511628211ULL;
        }
    }

    template <typename T>
    void add_number(T value) noexcept {
        auto bits = static_cast<std::uint64_t>(value);
        for (std::size_t i = 0; i < sizeof(bits); ++i) {
            hash_ ^= static_cast<std::uint8_t>(bits & 0xffU);
            hash_ *= 1099511628211ULL;
            bits >>= 8U;
        }
    }

    [[nodiscard]] std::string finish() const {
        std::ostringstream out;
        out << "fnv1a64:" << std::hex << std::setfill('0') << std::setw(16) << hash_;
        return out.str();
    }

private:
    std::uint64_t hash_ = 14695981039346656037ULL;
};

template <typename T, typename Getter>
std::vector<const T*> sorted_by_id(const std::vector<T>& values, Getter getter) {
    std::vector<const T*> result;
    result.reserve(values.size());
    for (const auto& value : values) {
        result.push_back(&value);
    }
    std::sort(result.begin(), result.end(), [&](const T* left, const T* right) {
        return getter(*left) < getter(*right);
    });
    return result;
}

void hash_strings(StableHasher& hash, const std::vector<std::string>& values) {
    hash.add_number(values.size());
    for (const auto& value : values) {
        hash.add(value);
    }
}

std::string hash_registry_locks(const std::vector<PackLock>& locks) {
    StableHasher hash;
    hash.add("fmcore-registry-v1");
    hash.add_number(locks.size());
    for (const auto& lock : locks) {
        hash.add(lock.id);
        hash.add(lock.version);
        hash.add(lock.content_hash);
    }
    return hash.finish();
}

bool valid_schema(std::uint32_t schema) noexcept {
    return schema == kSchemaVersion;
}

bool valid_lower_sha256(std::string_view hash) noexcept {
    return hash.size() == 64U && std::all_of(hash.begin(), hash.end(), [](char value) {
        return (value >= '0' && value <= '9') || (value >= 'a' && value <= 'f');
    });
}

void add_error(std::vector<Error>& errors, std::string code, std::string message) {
    errors.push_back({std::move(code), std::move(message)});
}

template <typename Map, typename Definition>
void insert_definition(
    Map& target,
    const Definition& definition,
    const ContentPack& pack,
    const LoadOptions& options,
    std::string_view kind,
    std::vector<Error>& errors) {
    const auto existing = target.find(definition.id);
    if (existing == target.end()) {
        if (is_retail_id(definition.id) && !pack.retail_base) {
            add_error(
                errors,
                "missing_retail_override_target",
                "Pack '" + pack.id + "' tries to override unknown retail " + std::string(kind) + " '" + definition.id + "'");
            return;
        }
        target.emplace(definition.id, definition);
        return;
    }

    const bool allowed_retail_override = is_retail_id(definition.id) &&
        !pack.retail_base && pack.declares_retail_overrides && options.allow_retail_overrides;
    if (!allowed_retail_override) {
        add_error(
            errors,
            "duplicate_id",
            "Duplicate " + std::string(kind) + " id '" + definition.id + "' in pack '" + pack.id + "'");
        return;
    }
    existing->second = definition;
}

template <typename Map>
auto find_ptr(const Map& map, std::string_view id) noexcept -> const typename Map::mapped_type* {
    const auto found = map.find(id);
    return found == map.end() ? nullptr : &found->second;
}

std::string hex_encode(std::string_view value) {
    if (value.empty()) return "-";
    constexpr char digits[] = "0123456789abcdef";
    std::string result;
    result.reserve(value.size() * 2);
    for (const char raw_byte : value) {
        const auto byte = static_cast<unsigned char>(raw_byte);
        result.push_back(digits[byte >> 4U]);
        result.push_back(digits[byte & 0x0fU]);
    }
    return result;
}

std::optional<std::string> hex_decode(std::string_view value) {
    if (value == "-") return std::string{};
    if ((value.size() % 2U) != 0U || value.size() > kMaximumWireItems * 2U) {
        return std::nullopt;
    }
    auto nibble = [](char ch) -> int {
        if (ch >= '0' && ch <= '9') return ch - '0';
        if (ch >= 'a' && ch <= 'f') return ch - 'a' + 10;
        if (ch >= 'A' && ch <= 'F') return ch - 'A' + 10;
        return -1;
    };
    std::string result;
    result.reserve(value.size() / 2U);
    for (std::size_t i = 0; i < value.size(); i += 2U) {
        const int high = nibble(value[i]);
        const int low = nibble(value[i + 1U]);
        if (high < 0 || low < 0) {
            return std::nullopt;
        }
        result.push_back(static_cast<char>((high << 4) | low));
    }
    return result;
}

class TokenReader {
public:
    explicit TokenReader(std::string_view bytes) : input_(std::string(bytes)) {}

    bool label(std::string_view expected) {
        std::string actual;
        return static_cast<bool>(input_ >> actual) && actual == expected;
    }

    template <typename T>
    bool number(T& value) {
        return static_cast<bool>(input_ >> value);
    }

    bool text(std::string& value) {
        std::string encoded;
        if (!(input_ >> encoded)) return false;
        auto decoded = hex_decode(encoded);
        if (!decoded) return false;
        value = std::move(*decoded);
        return true;
    }

    bool count(std::size_t& value) {
        return number(value) && value <= kMaximumWireItems;
    }

    bool finished() {
        std::string trailing;
        return !(input_ >> trailing);
    }

private:
    std::istringstream input_;
};

template <typename T>
Result<T> wire_error(std::string message) {
    Result<T> result;
    result.errors.push_back({"invalid_wire_format", std::move(message)});
    return result;
}

void write_pack_locks(std::ostringstream& out, const std::vector<PackLock>& locks) {
    out << "packs " << locks.size() << '\n';
    for (const auto& lock : locks) {
        out << "pack " << hex_encode(lock.id) << ' ' << hex_encode(lock.version) << ' '
            << hex_encode(lock.content_hash) << '\n';
    }
}

bool read_pack_locks(TokenReader& reader, std::vector<PackLock>& locks) {
    std::size_t count = 0;
    if (!reader.label("packs") || !reader.count(count)) return false;
    locks.clear();
    locks.reserve(count);
    for (std::size_t i = 0; i < count; ++i) {
        PackLock lock;
        if (!reader.label("pack") || !reader.text(lock.id) || !reader.text(lock.version) ||
            !reader.text(lock.content_hash)) {
            return false;
        }
        locks.push_back(std::move(lock));
    }
    return true;
}

void write_string_vector(std::ostringstream& out, std::string_view label, const std::vector<std::string>& values) {
    out << label << ' ' << values.size();
    for (const auto& value : values) {
        out << ' ' << hex_encode(value);
    }
    out << '\n';
}

bool read_string_vector(TokenReader& reader, std::string_view label, std::vector<std::string>& values) {
    std::size_t count = 0;
    if (!reader.label(label) || !reader.count(count)) return false;
    values.clear();
    values.reserve(count);
    for (std::size_t i = 0; i < count; ++i) {
        std::string value;
        if (!reader.text(value)) return false;
        values.push_back(std::move(value));
    }
    return true;
}

void update_rng(DraftProgress& draft, const PsxRng& rng) {
    draft.rng_state = rng.state();
    draft.rng_calls = rng.calls();
}

std::uint32_t next_match_seed(PsxRng& rng) {
    return (static_cast<std::uint32_t>(rng.rand15()) << 16U) |
        static_cast<std::uint32_t>(rng.rand15());
}

void generate_offer(
    DraftProgress& draft,
    const std::vector<std::string>& pool,
    std::size_t count,
    bool reward) {
    PsxRng rng(draft.rng_state, draft.rng_calls);
    auto choices = pool;
    rng.shuffle_deterministic(choices);
    choices.resize(count);
    if (reward) {
        draft.reward_offer = std::move(choices);
    } else {
        draft.current_offer = std::move(choices);
    }
    update_rng(draft, rng);
}

Status validate_draft_references(const ContentRegistry& content, const DraftProgress& draft) {
    Status status;
    if (!valid_schema(draft.schema_version)) {
        add_error(status.errors, "unsupported_schema", "Draft schema is not supported");
    }
    const auto* mode = content.mode(draft.mode_id);
    if (!mode) {
        add_error(status.errors, "missing_mode", "Draft mode '" + draft.mode_id + "' is not loaded");
        return status;
    }
    if (draft.current_pack > mode->draft_pack_count || draft.encounter_index > mode->encounter_ids.size()) {
        add_error(status.errors, "invalid_draft_progress", "Draft counters are outside mode bounds");
    }
    const auto check_cards = [&](const std::vector<std::string>& ids, std::string_view field) {
        for (const auto& id : ids) {
            if (!content.card(id)) {
                add_error(status.errors, "missing_card", std::string(field) + " references missing card '" + id + "'");
            }
        }
    };
    check_cards(draft.deck, "Draft deck");
    check_cards(draft.current_offer, "Draft offer");
    check_cards(draft.reward_offer, "Reward offer");
    const auto completed_deck_size = mode->draft_pack_count * mode->draft_picks_per_pack;
    if (draft.stage == DraftStage::Drafting) {
        if (draft.current_pack >= mode->draft_pack_count ||
            draft.deck.size() != draft.current_pack * mode->draft_picks_per_pack ||
            draft.current_offer.size() != mode->draft_pack_size || !draft.reward_offer.empty()) {
            add_error(status.errors, "invalid_draft_progress", "Drafting state has inconsistent pack, deck, or offer data");
        }
    } else if (draft.deck.size() != completed_deck_size) {
        add_error(status.errors, "invalid_draft_deck", "Completed draft deck does not have the configured size");
    }
    if (draft.stage == DraftStage::ReadyForEncounter &&
        (draft.current_pack != mode->draft_pack_count || draft.encounter_index >= mode->encounter_ids.size() ||
         !draft.current_offer.empty() || !draft.reward_offer.empty())) {
        add_error(status.errors, "invalid_draft_progress", "Encounter-ready draft has inconsistent counters or offers");
    }
    if (draft.stage == DraftStage::AwaitingReward &&
        (draft.current_pack != mode->draft_pack_count || draft.encounter_index + 1U >= mode->encounter_ids.size() ||
         !draft.current_offer.empty() || draft.reward_offer.size() != mode->reward_choice_count)) {
        add_error(status.errors, "invalid_draft_progress", "Reward state has inconsistent counters or offers");
    }
    if (draft.stage == DraftStage::Complete && draft.encounter_index != mode->encounter_ids.size()) {
        add_error(status.errors, "invalid_draft_progress", "Completed draft does not record all encounters");
    }
    return status;
}

}  // namespace

bool is_namespaced_id(std::string_view id) noexcept {
    if (id.empty() || id.front() == ':' || id.back() == ':') {
        return false;
    }
    bool saw_separator = false;
    bool segment_has_character = false;
    for (const char ch : id) {
        if (ch == ':') {
            if (!segment_has_character) return false;
            saw_separator = true;
            segment_has_character = false;
            continue;
        }
        const bool allowed = (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') ||
            (ch >= '0' && ch <= '9') || ch == '-' || ch == '_' || ch == '.';
        if (!allowed) return false;
        segment_has_character = true;
    }
    return saw_separator && segment_has_character;
}

bool is_retail_id(std::string_view id) noexcept {
    return id.starts_with("retail:") && is_namespaced_id(id);
}

bool guardian_advantage(GuardianStar attacker, GuardianStar defender) noexcept {
    switch (attacker) {
        case GuardianStar::Sun: return defender == GuardianStar::Moon;
        case GuardianStar::Moon: return defender == GuardianStar::Venus;
        case GuardianStar::Venus: return defender == GuardianStar::Mercury;
        case GuardianStar::Mercury: return defender == GuardianStar::Sun;
        case GuardianStar::Mars: return defender == GuardianStar::Jupiter;
        case GuardianStar::Jupiter: return defender == GuardianStar::Saturn;
        case GuardianStar::Saturn: return defender == GuardianStar::Uranus;
        case GuardianStar::Uranus: return defender == GuardianStar::Pluto;
        case GuardianStar::Pluto: return defender == GuardianStar::Neptune;
        case GuardianStar::Neptune: return defender == GuardianStar::Mars;
        case GuardianStar::None: return false;
    }
    return false;
}

const CardDefinition* ContentRegistry::card(std::string_view id) const noexcept { return find_ptr(cards_, id); }
const DuelistDefinition* ContentRegistry::duelist(std::string_view id) const noexcept { return find_ptr(duelists_, id); }
const FusionRule* ContentRegistry::fusion(std::string_view id) const noexcept { return find_ptr(fusions_, id); }

const CardDefinition* ContentRegistry::fusion_result(std::string_view left, std::string_view right) const {
    if (right < left) std::swap(left, right);
    const auto it = fusion_pairs_.find({std::string(left), std::string(right)});
    return it == fusion_pairs_.end() ? nullptr : card(it->second);
}
const RulesetDefinition* ContentRegistry::ruleset(std::string_view id) const noexcept { return find_ptr(rulesets_, id); }
const ModeDefinition* ContentRegistry::mode(std::string_view id) const noexcept { return find_ptr(modes_, id); }

Status ContentRegistry::verify_pack_locks(const std::vector<PackLock>& expected) const {
    Status status;
    std::map<std::string, PackLock, std::less<>> actual_by_id;
    std::map<std::string, PackLock, std::less<>> expected_by_id;
    for (const auto& lock : pack_locks_) actual_by_id.emplace(lock.id, lock);
    for (const auto& lock : expected) {
        if (!expected_by_id.emplace(lock.id, lock).second) {
            add_error(status.errors, "duplicate_pack_lock", "Saved lock set repeats pack '" + lock.id + "'");
        }
    }
    for (const auto& [id, lock] : expected_by_id) {
        const auto found = actual_by_id.find(id);
        if (found == actual_by_id.end()) {
            add_error(status.errors, "missing_pack", "Required pack '" + id + "' is not loaded");
        } else if (found->second.version != lock.version || found->second.content_hash != lock.content_hash) {
            add_error(status.errors, "changed_pack", "Required pack '" + id + "' has a different version or content hash");
        }
    }
    for (const auto& [id, unused] : actual_by_id) {
        if (!expected_by_id.contains(id)) {
            add_error(status.errors, "unexpected_pack", "Loaded pack '" + id + "' was not enabled in the saved lock set");
        }
    }
    return status;
}

std::string compute_pack_hash(const ContentPack& pack) {
    StableHasher hash;
    hash.add("fmcore-content-pack-v1");
    hash.add_number(pack.schema_version);
    hash.add(pack.id);
    hash.add(pack.version);
    hash.add_number(pack.retail_base);
    hash.add_number(pack.declares_retail_overrides);
    if (!pack.source_manifest_hash.empty()) {
        // Keep legacy/programmatic packs with no provenance stable while making
        // every verified Workshop manifest byte-level identity change visible.
        hash.add("source-manifest-sha256");
        hash.add(pack.source_manifest_hash);
    }

    const auto dependencies = sorted_by_id(pack.dependencies, [](const PackDependency& value) { return value.id; });
    hash.add_number(dependencies.size());
    for (const auto* dependency : dependencies) {
        hash.add(dependency->id);
        hash.add(dependency->version);
        hash.add(dependency->content_hash);
    }

    const auto cards = sorted_by_id(pack.cards, [](const CardDefinition& value) { return value.id; });
    hash.add_number(cards.size());
    for (const auto* card : cards) {
        hash.add_number(card->schema_version);
        hash.add(card->id);
        hash.add(card->name);
        hash.add(card->description);
        hash.add_number(card->kind);
        hash.add_number(card->attack);
        hash.add_number(card->defense);
        hash.add_number(card->guardian_primary);
        hash.add_number(card->guardian_secondary);
        hash_strings(hash, card->tags);
    }

    const auto duelists = sorted_by_id(pack.duelists, [](const DuelistDefinition& value) { return value.id; });
    hash.add_number(duelists.size());
    for (const auto* duelist : duelists) {
        hash.add_number(duelist->schema_version);
        hash.add(duelist->id);
        hash.add(duelist->name);
        hash_strings(hash, duelist->deck);
        hash.add_number(duelist->ai_level);
    }

    const auto fusions = sorted_by_id(pack.fusions, [](const FusionRule& value) { return value.id; });
    hash.add_number(fusions.size());
    for (const auto* fusion : fusions) {
        hash.add_number(fusion->schema_version);
        hash.add(fusion->id);
        hash.add(fusion->left_card_id);
        hash.add(fusion->right_card_id);
        hash.add(fusion->result_card_id);
    }

    const auto rulesets = sorted_by_id(pack.rulesets, [](const RulesetDefinition& value) { return value.id; });
    hash.add_number(rulesets.size());
    for (const auto* ruleset : rulesets) {
        hash.add_number(ruleset->schema_version);
        hash.add(ruleset->id);
        hash.add(ruleset->name);
        hash.add_number(ruleset->starting_life_points);
        hash.add_number(ruleset->deck_size);
        hash.add_number(ruleset->opening_hand_size);
        hash.add_number(ruleset->draw_to_hand_size);
        hash.add_number(ruleset->field_slots);
        hash.add_number(ruleset->guardian_bonus);
        hash_strings(hash, ruleset->implemented_mechanics);
        hash_strings(hash, ruleset->unimplemented_retail_mechanics);
    }

    const auto modes = sorted_by_id(pack.modes, [](const ModeDefinition& value) { return value.id; });
    hash.add_number(modes.size());
    for (const auto* mode : modes) {
        hash.add_number(mode->schema_version);
        hash.add(mode->id);
        hash.add(mode->name);
        hash.add(mode->ruleset_id);
        hash_strings(hash, mode->encounter_ids);
        hash_strings(hash, mode->draft_pool);
        hash_strings(hash, mode->reward_pool);
        hash.add_number(mode->draft_pack_count);
        hash.add_number(mode->draft_pack_size);
        hash.add_number(mode->draft_picks_per_pack);
        hash.add_number(mode->reward_choice_count);
    }
    return hash.finish();
}

Result<ContentRegistry> load_content(std::vector<ContentPack> packs, const LoadOptions& options) {
    Result<ContentRegistry> result;
    std::map<std::string, std::size_t, std::less<>> pack_indexes;
    for (std::size_t i = 0; i < packs.size(); ++i) {
        auto& pack = packs[i];
        if (!valid_schema(pack.schema_version)) {
            add_error(result.errors, "unsupported_schema", "Pack '" + pack.id + "' has an unsupported schema");
        }
        if (!is_namespaced_id(pack.id)) {
            add_error(result.errors, "invalid_id", "Pack id '" + pack.id + "' is not namespaced");
        }
        if (pack.version.empty()) {
            add_error(result.errors, "invalid_version", "Pack '" + pack.id + "' has an empty version");
        }
        if (!pack.source_manifest_hash.empty() && !valid_lower_sha256(pack.source_manifest_hash)) {
            add_error(
                result.errors,
                "invalid_source_manifest_hash",
                "Pack '" + pack.id + "' has an invalid source manifest SHA-256");
        }
        if (!pack_indexes.emplace(pack.id, i).second) {
            add_error(result.errors, "duplicate_pack", "Content pack id '" + pack.id + "' is repeated");
        }
        std::set<std::string> dependency_ids;
        for (const auto& dependency : pack.dependencies) {
            if (!is_namespaced_id(dependency.id)) {
                add_error(result.errors, "invalid_id", "Dependency id '" + dependency.id + "' in pack '" + pack.id + "' is not namespaced");
            }
            if (!dependency_ids.insert(dependency.id).second) {
                add_error(result.errors, "duplicate_dependency", "Pack '" + pack.id + "' repeats dependency '" + dependency.id + "'");
            }
        }
        const auto computed_hash = compute_pack_hash(pack);
        if (!pack.content_hash.empty() && pack.content_hash != computed_hash) {
            add_error(result.errors, "pack_hash_mismatch", "Content hash does not match pack '" + pack.id + "'");
        }
        pack.content_hash = computed_hash;
    }
    if (!result.errors.empty()) return result;

    std::vector<std::uint8_t> color(packs.size(), 0);
    std::vector<std::size_t> order;
    const auto visit = [&](auto&& self, std::size_t index) -> void {
        if (color[index] == 2) return;
        if (color[index] == 1) {
            add_error(result.errors, "dependency_cycle", "Dependency cycle includes pack '" + packs[index].id + "'");
            return;
        }
        color[index] = 1;
        const auto dependencies = sorted_by_id(
            packs[index].dependencies,
            [](const PackDependency& dependency) { return dependency.id; });
        for (const auto* dependency_ptr : dependencies) {
            const auto& dependency = *dependency_ptr;
            const auto found = pack_indexes.find(dependency.id);
            if (found == pack_indexes.end()) {
                add_error(result.errors, "missing_dependency", "Pack '" + packs[index].id + "' requires missing pack '" + dependency.id + "'");
                continue;
            }
            const auto& actual = packs[found->second];
            if (!dependency.version.empty() && dependency.version != actual.version) {
                add_error(result.errors, "dependency_version_mismatch", "Dependency '" + dependency.id + "' has the wrong version");
            }
            if (!dependency.content_hash.empty() && dependency.content_hash != actual.content_hash) {
                add_error(result.errors, "dependency_hash_mismatch", "Dependency '" + dependency.id + "' has the wrong content hash");
            }
            self(self, found->second);
        }
        color[index] = 2;
        order.push_back(index);
    };
    std::vector<std::size_t> roots(packs.size());
    for (std::size_t i = 0; i < packs.size(); ++i) roots[i] = i;
    std::sort(roots.begin(), roots.end(), [&](std::size_t left, std::size_t right) {
        return packs[left].id < packs[right].id;
    });
    for (const auto root : roots) visit(visit, root);
    if (!result.errors.empty()) return result;

    ContentRegistry registry;
    std::map<std::string, std::string, std::less<>> definition_kinds;
    for (const auto index : order) {
        const auto& pack = packs[index];
        registry.pack_locks_.push_back({pack.id, pack.version, pack.content_hash});
        const auto validate_definition = [&](std::uint32_t schema, const std::string& id, std::string_view kind) {
            if (!valid_schema(schema)) {
                add_error(result.errors, "unsupported_schema", std::string(kind) + " '" + id + "' has an unsupported schema");
            }
            if (!is_namespaced_id(id)) {
                add_error(result.errors, "invalid_id", std::string(kind) + " id '" + id + "' is not namespaced");
            }
            const auto [kind_it, inserted] = definition_kinds.emplace(id, std::string(kind));
            if (!inserted && kind_it->second != kind) {
                add_error(result.errors, "duplicate_id", "Definition id '" + id + "' is reused as both " + kind_it->second + " and " + std::string(kind));
            }
            if (is_retail_id(id) && !pack.retail_base && !pack.declares_retail_overrides) {
                add_error(result.errors, "undeclared_retail_override", "Pack '" + pack.id + "' contains retail id '" + id + "' without declaring overrides");
            }
            if (is_retail_id(id) && !pack.retail_base && pack.declares_retail_overrides && !options.allow_retail_overrides) {
                add_error(result.errors, "retail_override_disabled", "Retail overrides are disabled while loading pack '" + pack.id + "'");
            }
        };

        for (const auto& card : pack.cards) {
            validate_definition(card.schema_version, card.id, "Card");
            if (card.name.empty()) add_error(result.errors, "invalid_card", "Card '" + card.id + "' has no name");
            if (card.attack < 0 || card.defense < 0) add_error(result.errors, "invalid_card", "Card '" + card.id + "' has negative stats");
            insert_definition(registry.cards_, card, pack, options, "card", result.errors);
        }
        for (const auto& duelist : pack.duelists) {
            validate_definition(duelist.schema_version, duelist.id, "Duelist");
            insert_definition(registry.duelists_, duelist, pack, options, "duelist", result.errors);
        }
        for (const auto& fusion : pack.fusions) {
            validate_definition(fusion.schema_version, fusion.id, "Fusion");
            insert_definition(registry.fusions_, fusion, pack, options, "fusion", result.errors);
        }
        for (const auto& ruleset : pack.rulesets) {
            validate_definition(ruleset.schema_version, ruleset.id, "Ruleset");
            if (ruleset.starting_life_points <= 0 || ruleset.guardian_bonus < 0 || ruleset.deck_size == 0 ||
                ruleset.opening_hand_size > ruleset.deck_size || ruleset.draw_to_hand_size > ruleset.deck_size ||
                ruleset.field_slots == 0) {
                add_error(result.errors, "invalid_ruleset", "Ruleset '" + ruleset.id + "' has invalid numeric limits");
            }
            insert_definition(registry.rulesets_, ruleset, pack, options, "ruleset", result.errors);
        }
        for (const auto& mode : pack.modes) {
            validate_definition(mode.schema_version, mode.id, "Mode");
            insert_definition(registry.modes_, mode, pack, options, "mode", result.errors);
        }
    }

    for (const auto& [id, duelist] : registry.duelists_) {
        for (const auto& card_id : duelist.deck) {
            if (!registry.card(card_id)) add_error(result.errors, "missing_card", "Duelist '" + id + "' references missing card '" + card_id + "'");
        }
    }
    for (const auto& [id, fusion] : registry.fusions_) {
        const auto key = std::minmax(fusion.left_card_id, fusion.right_card_id);
        if (!registry.fusion_pairs_.emplace(key, fusion.result_card_id).second) {
            add_error(result.errors, "duplicate_fusion", "A recipe already uses " + key.first + " + " + key.second);
        }
        for (const auto* card_id : {&fusion.left_card_id, &fusion.right_card_id, &fusion.result_card_id}) {
            if (!registry.card(*card_id)) add_error(result.errors, "missing_card", "Fusion '" + id + "' references missing card '" + *card_id + "'");
        }
    }
    for (const auto& [id, mode] : registry.modes_) {
        const auto* rules = registry.ruleset(mode.ruleset_id);
        if (!rules) add_error(result.errors, "missing_ruleset", "Mode '" + id + "' references missing ruleset '" + mode.ruleset_id + "'");
        for (const auto& opponent : mode.encounter_ids) {
            if (!registry.duelist(opponent)) add_error(result.errors, "missing_duelist", "Mode '" + id + "' references missing duelist '" + opponent + "'");
        }
        std::set<std::string> draft_ids;
        for (const auto& card_id : mode.draft_pool) {
            if (!registry.card(card_id)) add_error(result.errors, "missing_card", "Mode '" + id + "' references missing draft card '" + card_id + "'");
            if (!draft_ids.insert(card_id).second) add_error(result.errors, "duplicate_pool_card", "Mode '" + id + "' repeats draft card '" + card_id + "'");
        }
        std::set<std::string> reward_ids;
        for (const auto& card_id : mode.reward_pool) {
            if (!registry.card(card_id)) add_error(result.errors, "missing_card", "Mode '" + id + "' references missing reward card '" + card_id + "'");
            if (!reward_ids.insert(card_id).second) add_error(result.errors, "duplicate_pool_card", "Mode '" + id + "' repeats reward card '" + card_id + "'");
        }
        if (mode.draft_pack_count == 0 || mode.draft_picks_per_pack == 0 || mode.reward_choice_count == 0 ||
            mode.draft_pack_size < mode.draft_picks_per_pack || mode.draft_pool.size() < mode.draft_pack_size ||
            mode.reward_pool.size() < mode.reward_choice_count || mode.encounter_ids.empty()) {
            add_error(result.errors, "invalid_mode", "Mode '" + id + "' has invalid draft or encounter limits");
        }
        if (rules && mode.draft_pack_count * mode.draft_picks_per_pack != rules->deck_size) {
            add_error(result.errors, "invalid_mode", "Mode '" + id + "' does not draft exactly one ruleset-sized deck");
        }
        if (rules) {
            for (const auto& opponent_id : mode.encounter_ids) {
                const auto* opponent = registry.duelist(opponent_id);
                if (opponent && opponent->deck.size() != rules->deck_size) {
                    add_error(result.errors, "invalid_duelist_deck", "Encounter duelist '" + opponent_id + "' does not have a ruleset-sized deck");
                }
            }
        }
    }

    if (!result.errors.empty()) return result;
    registry.content_hash_ = hash_registry_locks(registry.pack_locks_);
    result.value = std::move(registry);
    return result;
}

std::uint16_t PsxRng::rand15() noexcept {
    ++calls_;
    state_ = 0x41C64E6DU * state_ + 0x3039U;
    return static_cast<std::uint16_t>((state_ >> 16U) & 0x7fffU);
}

std::size_t PsxRng::bounded(std::size_t exclusive_upper) {
    if (exclusive_upper == 0) throw std::invalid_argument("Random bound must be greater than zero");
    return static_cast<std::size_t>(rand15()) % exclusive_upper;
}

Result<Match> create_match(const ContentRegistry& content, const MatchConfig& config) {
    Result<Match> result;
    if (!valid_schema(config.schema_version)) {
        add_error(result.errors, "unsupported_schema", "Match configuration schema is not supported");
        return result;
    }
    const auto* rules = content.ruleset(config.ruleset_id);
    if (!rules) {
        add_error(result.errors, "missing_ruleset", "Match ruleset '" + config.ruleset_id + "' is not loaded");
        return result;
    }
    for (std::size_t player = 0; player < 2; ++player) {
        if (config.starting_decks[player].size() != rules->deck_size) {
            add_error(result.errors, "invalid_deck_size", "Player " + std::to_string(player) + " deck does not match ruleset size");
        }
        for (const auto& card_id : config.starting_decks[player]) {
            if (!content.card(card_id)) {
                add_error(result.errors, "missing_card", "Match deck references missing card '" + card_id + "'");
            }
        }
    }
    if (rules->deck_size != 40) {
        add_error(result.errors, "unsupported_deck_size", "The compatibility shuffle currently supports exactly 40 cards");
    }
    if (config.opponent_rolls && (config.opponent_rolls<40 || config.opponent_rolls>kMaxOpponentRolls))
        add_error(result.errors,"invalid_roll_count","Opponent deck draw count is out of range");
    if (!result.errors.empty()) return result;

    Match match;
    match.content_ = content;
    match.config_ = config;
    match.rules_ = *rules;
    if (!match.change_terrain(config.terrain)) {
        add_error(result.errors,"unsupported_terrain","Missing verified field data or invalid terrain");
        return result;
    }
    for (std::size_t player=0;player<2;++player) {
        const auto chosen=config.life_points[player];
        if (chosen<0 || chosen>9999) {
            add_error(result.errors,"invalid_life_points","Life points must be between 1 and 9999");
            return result;
        }
        match.state_.players[player].life_points=chosen ? chosen : rules->starting_life_points;
    }
    match.state_.players[0].deck = config.starting_decks[0];
    match.state_.players[1].deck = config.starting_decks[1];

    PsxRng rng(config.seed);
    const auto shuffle=[&](PlayerState& player) {
        // Repeat the same shuffle for the places in the deck list.
        auto again=rng;
        player.deck_numbers.resize(player.deck.size());
        for (std::size_t i=0;i<player.deck.size();++i) player.deck_numbers[i]=static_cast<unsigned>(i+1);
        again.shuffle_fm_40(player.deck_numbers);
        rng.shuffle_fm_40(player.deck);
    };
    shuffle(match.state_.players[0]);
    for (unsigned i=0;i<config.opponent_rolls;++i) (void)rng.rand15();
    shuffle(match.state_.players[1]);
    match.state_.rng_state = rng.state();
    match.state_.rng_calls = rng.calls();
    match.draw_to(0, rules->opening_hand_size, nullptr);
    match.draw_to(1, rules->opening_hand_size, nullptr);
    result.value = std::move(match);
    return result;
}

bool ContentRegistry::playable(std::string_view id) const noexcept {
    const auto* def=card(id);
    return def && (def->kind==CardKind::Monster || magic_ids_.contains(id));
}

bool ContentRegistry::compatible(std::string_view equip,std::string_view target) const {
    const auto entry=equips_.find(equip);
    return entry!=equips_.end() && std::find(entry->second.begin(),entry->second.end(),target)!=entry->second.end();
}

// Rebuild from printed stats so replacing a field never stacks terrain
// or permanently clips a weak monster's ATK/DEF to zero.
bool Match::change_terrain(unsigned terrain) {
    if (terrain==state_.terrain) return true;
    if (terrain>6 || content_.terrain_modifiers_.empty() ||
        config_.ruleset_id!="retail:native-free-duel-rules") return false;
    for (auto& [id,card]:content_.cards_) {
        const auto it=content_.terrain_modifiers_.find(id);
        if (it==content_.terrain_modifiers_.end()) continue;
        const auto delta=terrain ? it->second[terrain-1] : 0;
        const auto& [atk,def]=content_.printed_stats_.at(id);
        card.attack=std::clamp(atk+delta,0,9999);
        card.defense=std::clamp(def+delta,0,9999);
    }
    state_.terrain=terrain;
    return true;
}

void Match::draw_to(std::uint8_t player, std::size_t target_hand_size, std::vector<Event>* events) {
    auto& state = state_.players[player];
    std::int32_t drawn = 0;
    while (state.hand.size() < target_hand_size) {
        if (state.draw_index >= state.deck.size()) {
            state_.winner = static_cast<std::int8_t>(1U - player);
            if (events) events->push_back({EventType::MatchEnded, static_cast<std::uint8_t>(1U - player), player, {}, 0, "deck_depleted"});
            return;
        }
        if (player==1) cpu_hand_indices_.push_back(state.draw_index);
        state.hand_numbers.push_back(state.deck_numbers[state.draw_index]);
        state.hand.push_back(state.deck[state.draw_index++]);
        ++drawn;
    }
    if (events && drawn > 0) {
        events->push_back({EventType::CardsDrawn, player, static_cast<std::uint8_t>(1U - player), {}, drawn, "draw_to_hand_size"});
    }
}

bool Match::combine(const CardDefinition*& current, const CardDefinition* next, ChainInfo& step, int* fusions) const {
    // Test the pair table first: evolution and even a spell result
    // take precedence over ordinary equipment compatibility.
    const auto* fused=content_.fusion_result(current->id,next->id);
    step.recipe=fused!=nullptr;
    step.equipped=false;
    step.retained=false;
    if (fused) {
        if (!content_.playable(fused->id)) return false;
        if (fusions) ++*fusions;
        current=fused;
        step.kept=false;
        step.equipment=0;
        step.reversible=0;
    } else if ((current->kind==CardKind::Monster)!=(next->kind==CardKind::Monster)) {
        step.retained=current->kind==CardKind::Monster;
        const auto* item=step.retained ? next : current;
        if (!step.retained) {
            current=next;
            step.kept=false;
        }
        if (content_.compatible(item->id,current->id)) {
            step.equipped=true;
            ++step.equips;
            const int boost=content_.magic_ids_.at(item->id)==657 ? 1000 : 500;
            step.equipment+=boost;
            step.reversible+=boost;
        } else step.missed=true;
    } else {
        // An unmatched pair of like categories keeps the right card,
        // even if both cards have the same ID.
        current=next;
        step.equipment=0;
        step.kept=false;
    }
    return true;
}

const CardDefinition* Match::equip_result(const Action& action, ChainInfo* info) const {
    const auto& player=state_.players[action.actor];
    const auto source=static_cast<std::size_t>(action.source_index);
    const auto target=static_cast<std::size_t>(action.target_index);
    const auto& row=action.type==ActionType::Activate ? std::vector<std::string>(player.back_row.begin(),player.back_row.end()) : player.hand;
    if (action.source_index<0 || source>=row.size() || target>=player.field.size() || !content_.equipment(row[source])) return nullptr;
    const auto* current=content_.card(player.field[target].card_id);
    ChainInfo step;
    step.equipment=player.field[target].equipment;
    step.kept=true;
    if (!combine(current,content_.card(row[source]),step,nullptr)) return nullptr;
    if (info) *info=step;
    return current;
}

const CardDefinition* Match::chain_result(std::int32_t order, std::int32_t field, int* fusions, ChainInfo* info) const {
    if (config_.ruleset_id != "retail:native-free-duel-rules" || state_.winner >= 0 ||
        state_.played_this_turn || field < -1 || order < (field<0 ? 12 : 1) || order > 54321) return nullptr;
    const auto& player = state_.players[state_.active_player];
    if ((field<0 && player.field.size()>=rules_.field_slots) || player.hand.size()>5 ||
        field>=static_cast<int>(player.field.size())) return nullptr;
    const CardDefinition* current = field<0 ? nullptr : content_.card(player.field[static_cast<std::size_t>(field)].card_id);
    ChainInfo step;
    if (field>=0) step.equipment=player.field[static_cast<std::size_t>(field)].equipment;
    step.kept=field>=0;
    unsigned seen = 0;
    for (const char slot : std::to_string(order)) {
        const auto index = static_cast<unsigned>(slot-'1');
        if (index >= player.hand.size() || (seen & (1U<<index))) return nullptr;
        seen |= 1U<<index;
        const auto* next = content_.card(player.hand[index]);
        if (!next || !content_.playable(next->id)) return nullptr;
        if (!current) { current=next; continue; }
        if (!combine(current,next,step,fusions)) return nullptr;
    }
    if (info) *info=step;
    return current;
}

const CardDefinition* Match::ritual_result(std::string_view id,std::array<std::size_t,3>* materials,int exclude) const {
    return content_.ritual_result(id,state_.players[state_.active_player],materials,exclude);
}

const CardDefinition* ContentRegistry::ritual_result(std::string_view id,const PlayerState& player,
        std::array<std::size_t,3>* materials,int exclude) const {
    const auto* recipe=ritual_recipe(id);
    if (!recipe) return nullptr;
    const auto& field=player.field;
    unsigned used=0;
    for (unsigned i=0;i<3;++i) {
        std::size_t slot=0;
        for (;slot<field.size();++slot)
            if (static_cast<int>(slot)!=exclude && !(used&(1U<<slot)) && field[slot].card_id==(*recipe)[i]) break;
        if (slot==field.size()) return nullptr;
        used|=1U<<slot;
        if (materials) (*materials)[i]=slot;
    }
    return card(recipe->back());
}

std::vector<Action> Match::legal_actions(bool include_chains) const {
    std::vector<Action> actions;
    if (state_.winner >= 0) return actions;
    const auto actor = state_.active_player;
    const auto& player = state_.players[actor];
    const auto& opponent = state_.players[1U - actor];
    if (!state_.played_this_turn && player.field.size() < rules_.field_slots) {
        for (std::size_t i = 0; i < player.hand.size(); ++i) {
            const auto* definition = content_.card(player.hand[i]);
            if (!definition || definition->kind != CardKind::Monster) continue;
            actions.push_back({ActionType::Play, actor, static_cast<std::int32_t>(i), -1, definition->guardian_primary});
            if (definition->guardian_secondary != GuardianStar::None &&
                definition->guardian_secondary != definition->guardian_primary) {
                actions.push_back({ActionType::Play, actor, static_cast<std::int32_t>(i), -1, definition->guardian_secondary});
            }
        }
    }
    if (config_.ruleset_id=="retail:native-free-duel-rules" && !content_.magic_ids_.empty()) {
        const auto casts=[&](ActionType type,int source,const std::string& id) {
            if (!content_.magic_ids_.contains(id)) return;
            if (const auto* summoned=ritual_result(id)) {
                actions.push_back({type,actor,source,-1,summoned->guardian_primary});
                if (summoned->guardian_secondary!=GuardianStar::None &&
                    summoned->guardian_secondary!=summoned->guardian_primary)
                    actions.push_back({type,actor,source,-1,summoned->guardian_secondary});
            } else if (!content_.equipment(id)) {
                actions.push_back({type,actor,source,-1});
            } else {
                for (int i=0;i<static_cast<int>(player.field.size());++i) {
                    Action equip{type,actor,source,i};
                    ChainInfo info;
                    const auto* made=config_.rules>=1 ? equip_result(equip,&info) : nullptr;
                    if (made && made->kind!=CardKind::Monster) made=ritual_result(made->id,nullptr,i);
                    // A monster that takes the card keeps its star.
                    if (info.equipped) made=nullptr;
                    if (made) equip.guardian=made->guardian_primary;
                    actions.push_back(equip);
                    if (made && made->guardian_secondary!=GuardianStar::None && made->guardian_secondary!=equip.guardian) {
                        equip.guardian=made->guardian_secondary;
                        actions.push_back(equip);
                    }
                }
            }
        };
        if (!state_.played_this_turn) {
            for (int i=0;i<static_cast<int>(player.hand.size());++i) {
                const auto& id=player.hand[static_cast<std::size_t>(i)];
                if (!content_.magic_ids_.contains(id)) continue;
                casts(ActionType::Cast,i,id);
                for (int j=0;j<5;++j) {
                    if (player.back_row[static_cast<std::size_t>(j)].empty())
                        actions.push_back({ActionType::SetMagic,actor,i,j});
                }
            }
        }
        for (int i=0;i<5;++i)
            casts(ActionType::Activate,i,player.back_row[static_cast<std::size_t>(i)]);
    }
    // Only successful two-card recipes; a pair has one canonical hand order.
    if (!state_.played_this_turn && player.field.size() < rules_.field_slots) {
        for (std::size_t i = 0; i < player.hand.size(); ++i) {
            for (std::size_t j = i + 1; j < player.hand.size(); ++j) {
                const auto* result = content_.fusion_result(player.hand[i], player.hand[j]);
                if (!result || result->kind != CardKind::Monster) continue;
                Action fuse{ActionType::Fuse, actor, static_cast<std::int32_t>(i),
                            static_cast<std::int32_t>(j), result->guardian_primary};
                actions.push_back(fuse);
                if (result->guardian_secondary != GuardianStar::None && result->guardian_secondary != fuse.guardian) {
                    fuse.guardian = result->guardian_secondary;
                    actions.push_back(fuse);
                }
            }
        }
    }
    // The disc refuses every attack on the first turn of a duel. The marker
    // is not part of the state hash: a recorded attack fails on its own.
    const bool calm = config_.rules>=1 && state_.turn_number==1 && config_.ruleset_id=="retail:native-free-duel-rules";
    for (std::size_t i = 0; !calm && i < player.field.size(); ++i) {
        if (player.attack_lock || player.field[i].has_attacked) continue;
        if (player.field[i].defending) continue;
        if (opponent.field.empty()) {
            actions.push_back({ActionType::Attack, actor, static_cast<std::int32_t>(i), -1, GuardianStar::None});
        } else {
            for (std::size_t target = 0; target < opponent.field.size(); ++target) {
                actions.push_back({ActionType::Attack, actor, static_cast<std::int32_t>(i), static_cast<std::int32_t>(target), GuardianStar::None});
            }
        }
    }
    if (config_.ruleset_id == "retail:native-free-duel-rules") {
        for (std::size_t i = 0; i < player.field.size(); ++i) {
            if (!player.field[i].has_attacked)
                actions.push_back({ActionType::ChangePosition, actor, static_cast<std::int32_t>(i)});
        }
    }
    actions.push_back({ActionType::EndTurn, actor, -1, -1, GuardianStar::None});
    if (include_chains && config_.ruleset_id == "retail:native-free-duel-rules" && !state_.played_this_turn &&
        player.hand.size() <= 5) {
        const auto add_chain = [&](auto&& visit, int order, unsigned used) -> void {
            if (order) {
                for (int field=(order>=10 ? -1 : 0); field<static_cast<int>(player.field.size()); ++field) {
                    ChainInfo info;
                    const auto* card = chain_result(order,field,nullptr,&info);
                    if (!card) continue;
                    const auto type = field<0 ? ActionType::Chain : ActionType::FieldChain;
                    if (config_.rules>=1 && info.kept && !info.missed) {
                        actions.push_back({type,actor,order,field,player.field[static_cast<std::size_t>(field)].guardian});
                        continue;
                    }
                    if (card->kind!=CardKind::Monster) card=ritual_result(card->id,nullptr,field);
                    actions.push_back({type,actor,order,field,card ? card->guardian_primary : GuardianStar::None});
                    if (card && card->guardian_secondary!=GuardianStar::None && card->guardian_secondary!=card->guardian_primary)
                        actions.push_back({type,actor,order,field,card->guardian_secondary});
                }
            }
            for (int i=0; i<static_cast<int>(player.hand.size()); ++i) {
                if (!(used & (1U<<i))) visit(visit,order*10+i+1,used | (1U<<i));
            }
        };
        add_chain(add_chain,0,0);
    }
    return actions;
}

void Match::finish_if_life_depleted(std::vector<Event>& events) {
    if (state_.winner >= 0) return;
    const bool zero0 = state_.players[0].life_points <= 0;
    const bool zero1 = state_.players[1].life_points <= 0;
    if (!zero0 && !zero1) return;
    state_.players[0].life_points = std::max(0, state_.players[0].life_points);
    state_.players[1].life_points = std::max(0, state_.players[1].life_points);
    state_.winner = zero0 ? 1 : 0;
    events.push_back({EventType::MatchEnded, static_cast<std::uint8_t>(state_.winner), static_cast<std::uint8_t>(1 - state_.winner), {}, 0, "life_points_depleted"});
}

void Match::remove_hand_card(std::uint8_t player, std::size_t index) {
    auto& hand=state_.players[player].hand;
    hand.erase(hand.begin()+static_cast<std::ptrdiff_t>(index));
    auto& numbers=state_.players[player].hand_numbers;
    numbers.erase(numbers.begin()+static_cast<std::ptrdiff_t>(index));
    if (player==1) cpu_hand_indices_.erase(cpu_hand_indices_.begin()+static_cast<std::ptrdiff_t>(index));
}

// A stock fusion is a single committed move, not an extra draw. Validate
// the entire material path before changing either the hand or the deck.
Match::StockPlan Match::stock_plan(const Action& action) const {
    const auto& cpu=state_.players[1];
    const int field=action.target_index;
    const bool hand_plan=action.type==ActionType::CpuReplaceChain;
    const bool replace=action.type==ActionType::CpuReplace || hand_plan;
    if (replace && (field<0 || cpu.field.size()!=rules_.field_slots)) return {};
    if (config_.ruleset_id!="retail:native-free-duel-rules" || action.actor!=1 || state_.turn_number<2 ||
        state_.played_this_turn || cpu.hand.size()!=5 || cpu_hand_indices_.size()!=5 || action.face_down ||
        action.source_index<=0 || field< -1 || field>=static_cast<int>(cpu.field.size()) ||
        (field<0 && cpu.field.size()>=rules_.field_slots)) return {};
    StockPlan plan;
    for (unsigned order=static_cast<unsigned>(action.source_index);order;order>>=5) {
        const auto pos=(order&31U)-1U;
        if (pos>=20 || plan.path.size()>=5 || (plan.used&(1U<<pos))) return {};
        plan.used|=1U<<pos;
        plan.path.push_back(pos);
    }
    if (replace ? hand_plan!=(plan.path.size()>1) : plan.used<32) return {};
    // Opening singles already have the stricter StockSet wire form.
    if (state_.turn_number==2 && (field!=-1 || plan.path.size()<2 || !cpu.field.empty() || cpu.draw_index!=5)) return {};
    std::reverse(plan.path.begin(),plan.path.end());
    if (field>=0) plan.result=content_.card(cpu.field[static_cast<std::size_t>(field)].card_id);
    const CardDefinition* intended=nullptr;
    for (auto pos:plan.path) {
        const auto index=cpu.draw_index+pos-5;
        if (pos>=5 && index>=cpu.deck.size()) return {};
        const auto* card=content_.card(pos<5 ? cpu.hand[pos] : cpu.deck[index]);
        if (!card || card->kind!=CardKind::Monster) return {};
        if (hand_plan) {
            intended=intended ? content_.fusion_result(intended->id,card->id) : card;
            if (!intended || intended->kind!=CardKind::Monster) return {};
        }
        // A full row prepends the displaced monster, even if the AI only
        // considered the hand. A miss discards the left side and the
        // surviving right material still participates in the next step.
        if (plan.result) {
            plan.result=content_.fusion_result(plan.result->id,card->id);
            if (plan.result) ++plan.fusions;
            else if (!replace) return {};
        }
        plan.set=replace && !plan.result;
        if (!plan.result) plan.result=card;
        if (plan.result->kind!=CardKind::Monster) return {};
    }
    return plan;
}

const CardDefinition* Match::stock_chain_result(const Action& action) const {
    return stock_plan(action).result;
}

void Match::swap_stock(std::size_t slot, std::size_t index) {
    auto& cpu=state_.players[1];
    std::swap(cpu.deck[cpu_hand_indices_[slot]],cpu.deck[index]);
    cpu.hand[slot]=cpu.deck[cpu_hand_indices_[slot]];
}

int Match::take_stock(StockPlan& plan) {
    unsigned slot=0;
    int order=0;
    for (auto pos:plan.path) {
        if (pos>=5) {
            while (plan.used&(1U<<slot)) ++slot;
            swap_stock(slot,state_.players[1].draw_index+pos-5);
            pos=slot++;
        }
        order=order*10+static_cast<int>(pos)+1;
        plan.used|=1U<<pos;
    }
    return order;
}

Action Match::exchange(const Action& action) {
    auto plain=action;
    switch (action.type) {
    case ActionType::StockMagic: case ActionType::StockCast: case ActionType::StockSet:
        swap_stock(0,static_cast<std::size_t>(action.source_index));
        plain.type=action.type==ActionType::StockMagic ? ActionType::SetMagic :
            action.type==ActionType::StockCast ? ActionType::Cast : ActionType::Play;
        plain.source_index=0;
        plain.face_down=action.type==ActionType::StockSet;
        break;
    case ActionType::StockChain: case ActionType::CpuReplace: case ActionType::CpuReplaceChain: {
        auto plan=stock_plan(action);
        if (!plan.result) break;
        const bool single=action.target_index<0 && plan.path.size()==1;
        plain.source_index=take_stock(plan)-static_cast<int>(single);
        plain.type=single ? ActionType::Play : action.target_index<0 ? ActionType::Chain : ActionType::FieldChain;
        plain.face_down=single;
        break;
    }
    default: break;
    }
    return plain;
}

ActionResult Match::apply_stock_chain(const Action& action) {
    auto plan=stock_plan(action);
    const auto* result=plan.result;
    if (!result || action.guardian!=result->guardian_primary)
        return {false,Error{"illegal_action","Invalid CPU stock chain"},{},state_hash()};
    auto& cpu=state_.players[1];
    const int field=action.target_index;
    const int order=take_stock(plan);
    const auto fusions=plan.fusions;
    const bool set_replacement=plan.set;
    for (int i=4;i>=0;--i) if (plan.used&(1U<<i)) remove_hand_card(1,static_cast<std::size_t>(i));
    const bool single=field<0 && plan.path.size()==1;
    if (field>=0) cpu.field[static_cast<std::size_t>(field)]={result->id,action.guardian,false,set_replacement && config_.rules<3};
    else cpu.field.push_back({result->id,action.guardian,false,single});
    state_.played_this_turn=true;
    return {true,std::nullopt,{{EventType::CardPlayed,1,0,result->id,field>=0 ? field : single ? 0 : order,
        field>=0 ? "field_chain" : single ? "monster_played" : "chain",
        fusions,set_replacement}},state_hash()};
}

// USA 8001f118: the smallest sufficient threshold wins. The opposing
// row is scanned from right to left, retaining the last equal trap.
// Fake Trap is consumed only when there is no qualifying attack trap.
bool Match::trigger_trap(std::uint8_t owner,unsigned effect,ActionResult& result,int attack) {
    constexpr int limits[]={500,1000,1500,2000,3000,25500};
    auto& row=state_.players[owner].back_row;
    auto chosen=row.size();
    unsigned selected=691;
    for (std::size_t i=0;i<row.size();++i) {
        if (row[i].empty()) continue;
        const auto number=content_.magic_ids_.at(row[i]);
        if (effect==686) {
            // The first of the weakest traps answers, but the last fake one.
            if (number==690 && (selected==691 || (selected==690 && config_.rules>=1))) {
                selected=number;
                chosen=i;
            }
            if (number<681 || number>686 || number>=selected || attack>limits[number-681]) continue;
        } else if (number!=effect || (chosen!=row.size() && config_.rules<1)) continue;
        selected=number;
        chosen=i;
    }
    if (chosen==row.size()) return false;
    const bool fake=selected==690;
    result.events.push_back({EventType::CardPlayed,owner,static_cast<std::uint8_t>(1-owner),
                             row[chosen],static_cast<int>(chosen),!fake ? "trap" : config_.rules>=1 ? "decoy_trap" : "fake_trap"});
    row[chosen].clear();
    return !fake;
}

bool ContentRegistry::targeted_by(unsigned spell,std::string_view id,bool legacy) const {
    static const std::map<unsigned,std::string_view> eliminate{
        {329,"Dragon"},{653,"Warrior"},{656,"Zombie"},{660,"Machine"},
        {662,"Insect"},{663,"Rock"},{664,"Fish"}};
    const auto it=eliminate.find(spell);
    const auto* target=card(id);
    if (it==eliminate.end() || !target) return false;
    const auto lower=[](char c) { return c>='A' && c<='Z' ? char(c-'A'+'a') : c; };
    for (std::string_view tag:target->tags) {
        if (!tag.starts_with("monster-type:") && (legacy || !tag.starts_with("monster_type:"))) continue;
        tag.remove_prefix(13);
        const auto type=it->second;
        if (legacy ? tag==type : std::equal(tag.begin(),tag.end(),type.begin(),type.end(),
                [&](char x,char y){return lower(x)==lower(y);})) return true;
    }
    return false;
}

// Action legality is checked before consuming the card. Turning over a
// previously set card does not use this turn's one play from the hand.
void Match::resolve_magic(const Action& action,ActionResult& result) {
    const auto actor=action.actor;
    auto& us=state_.players[actor];
    const auto source=static_cast<std::size_t>(action.source_index);
    const bool activate=action.type==ActionType::Activate;
    const auto id=activate ? us.back_row[source] : us.hand[source];
    if (activate) us.back_row[source].clear();
    else {
        if (action.type==ActionType::SetMagic)
            us.back_numbers[static_cast<std::size_t>(action.target_index)]=us.hand_numbers[source];
        remove_hand_card(actor,source);
        state_.played_this_turn=true;
    }
    resolve_effect(action,id,result);
}

void Match::resolve_effect(const Action& action,const std::string& id,ActionResult& result) {
    const auto actor=action.actor;
    const auto other=static_cast<std::uint8_t>(1U-actor);
    auto& us=state_.players[actor];
    const auto number=content_.magic_ids_.at(id);
    const auto target=static_cast<std::size_t>(action.target_index);
    const auto announce=[&](std::string detail) {
        result.events.push_back({EventType::CardPlayed,actor,other,id,action.target_index,std::move(detail)});
    };
    if (action.type==ActionType::SetMagic) {
        us.back_row[target]=id;
        announce("set_magic");
    } else if (content_.rituals_.contains(id)) {
        std::array<std::size_t,3> materials{};
        const auto* summoned=ritual_result(id,&materials);
        announce(summoned ? "ritual" : "ritual_miss");
        if (!summoned) return;
        std::sort(materials.rbegin(),materials.rend());
        for (const auto i:materials) {
            result.events.push_back({EventType::MonsterDestroyed,actor,actor,us.field[i].card_id,
                                    static_cast<int>(i),"sacrifice"});
            us.field.erase(us.field.begin()+static_cast<std::ptrdiff_t>(i));
        }
        const auto pos=materials.back();
        us.field.insert(us.field.begin()+static_cast<std::ptrdiff_t>(pos),FieldCard{summoned->id,action.guardian});
        result.events.push_back({EventType::CardPlayed,actor,other,summoned->id,static_cast<int>(pos),"ritual_summon"});
    } else if (number>=681 && number<=690) {
        // Face up deliberately discards this trap. Only a set trap responds.
        announce("discard_trap");
    } else if (content_.equipment(id)) {
        if (target>=us.field.size()) { announce("equip_miss"); return; }
        auto& unit=us.field[target];
        const auto* own=content_.card(unit.card_id);
        const auto* made=own;
        ChainInfo step;
        if (config_.rules>=1 && combine(made,content_.card(id),step,nullptr) && !step.equipped) {
            if (!step.recipe) {
                // Its bonus, position and right to attack stay.
                announce("equip_miss");
                unit.guardian=action.guardian;
                unit.face_down=false;
                return;
            }
            const bool monster=made->kind==CardKind::Monster;
            result.events.push_back({EventType::CardPlayed,actor,other,made->id,action.target_index,
                                    monster ? "field_chain" : "chain_magic",1});
            if (monster) {
                unit=FieldCard{made->id,action.guardian};
                return;
            }
            result.events.push_back({EventType::MonsterDestroyed,actor,actor,own->id,action.target_index,"material"});
            us.field.erase(us.field.begin()+action.target_index);
            auto effect=action;
            effect.target_index=-1;
            resolve_effect(effect,made->id,result);
            return;
        }
        if (content_.compatible(id,unit.card_id)) {
            announce("equip");
            if (number==318 || number==658) {
                const auto* evolved=content_.fusion_result(unit.card_id,id);
                if (evolved) {
                    unit.card_id=evolved->id;
                    unit.guardian=evolved->guardian_primary;
                    unit.equipment=0;
                }
            } else {
                const auto boost=number==657 ? 1000 : 500;
                unit.equipment+=trigger_trap(other,689,result) ? -boost : boost;
            }
            unit.face_down=false;
        } else announce("equip_miss");
    } else if (number>=330 && number<=335) {
        (void)change_terrain(number-329);
        announce("terrain");
    } else if (number==336 || number==337) {
        announce(number==336 ? "dark_hole" : "raigeki");
        for (const auto side:{actor,other}) {
            if (number==337 && side==actor) continue;
            auto& player=state_.players[side];
            for (const auto& unit:player.field)
                result.events.push_back({EventType::MonsterDestroyed,side,actor,unit.card_id,0,"magic"});
            player.field.clear();
            if (number==336) player.back_row={};
        }
    } else if (number>=338 && number<=347) {
        constexpr int amounts[]={200,500,1000,2000,5000,-50,-100,-200,-500,-1000};
        announce(number<=342 ? "recover" : "burn");
        const bool reversed=trigger_trap(other,number<=342 ? 688 : 687,result);
        const auto side=number<=342 || reversed ? actor : other;
        const auto amount=amounts[number-338];
        auto& lp=state_.players[side].life_points;
        const auto old=lp;
        // Nobody recovers beyond the life points they began the duel with.
        const auto start=config_.life_points[side] ? config_.life_points[side] : rules_.starting_life_points;
        lp=std::clamp(lp+(reversed && amount>0 ? -amount : amount),0,config_.rules>=1 ? std::max(old,start) : 9999);
        result.events.push_back({EventType::LifePointsChanged,side,actor,{},lp-old,"magic"});
        finish_if_life_depleted(result.events);
    } else {
        announce("spell");
        auto& foe=state_.players[other];
        switch (number) {
        case 320:
            for (auto& slot:foe.field) slot.defending=false;
            break;
        case 348: case 350:
            if (number==348) foe.attack_lock=3;
            for (auto& slot:foe.field) slot.face_down=false;
            // The light of 350 also reaches the monsters of its user.
            if (number==350 && config_.rules>=1)
                for (auto& slot:us.field) slot.face_down=false;
            break;
        case 349: case 669:
            for (auto& slot:foe.field) slot.equipment-=number==349 ? 500 : 1000;
            break;
        case 655:
            for (auto& slot:us.field) slot.equipment=std::max(0,slot.equipment);
            break;
        case 672: foe.back_row={}; break;
        default: {
            std::erase_if(foe.field,[&](const FieldCard& slot){
                if (number==661) {
                    if (content_.card(slot.card_id)->attack+slot.equipment<1500) return false;
                } else if (!content_.targeted_by(number,slot.card_id,!config_.typed_removal)) return false;
                result.events.push_back({EventType::MonsterDestroyed,other,actor,slot.card_id,0,"magic"});
                return true;
            });
        }
        }
    }
}

ActionResult Match::apply_action(const Action& requested) {
    const auto reject = [&](std::string code, std::string message) {
        return ActionResult{false, Error{std::move(code), std::move(message)}, {}, state_hash()};
    };
    if (state_.winner >= 0) return reject("match_complete", "The match has already ended");
    if (requested.actor != state_.active_player) return reject("wrong_actor", "Action actor is not the active player");

    Action action = requested;
    if (action.type==ActionType::StockMagic || action.type==ActionType::StockCast) {
        const bool cast=action.type==ActionType::StockCast;
        auto& cpu=state_.players[1];
        const auto slot=static_cast<std::size_t>(action.target_index);
        const auto draw=static_cast<std::size_t>(action.source_index);
        if (action.actor!=1 || state_.played_this_turn || cpu.hand.size()!=5 || cpu_hand_indices_.size()!=5 ||
            config_.ruleset_id!="retail:native-free-duel-rules" || action.guardian!=GuardianStar::None ||
            action.face_down || (cast ? action.target_index!=-1 :
                slot>=cpu.back_row.size() || !cpu.back_row[slot].empty()) ||
            draw<cpu.draw_index || draw>=cpu.draw_index+15 || draw>=cpu.deck.size() ||
            !content_.magic_ids_.contains(cpu.deck[draw]) ||
            (cast && (content_.equipment(cpu.deck[draw]) || content_.ritual_recipe(cpu.deck[draw]) ||
                      content_.card(cpu.deck[draw])->kind!=CardKind::Spell)))
            return reject("illegal_action","Invalid CPU back-row exchange");
        swap_stock(0,draw);
        action.type=cast ? ActionType::Cast : ActionType::SetMagic;
        action.source_index=0;
    }
    // StockSet is an atomic CPU-only action, never a player choice. Its
    // outcome is carried by the replay, independent of future AI changes.
    if (action.type==ActionType::StockChain || action.type==ActionType::CpuReplace ||
        action.type==ActionType::CpuReplaceChain) return apply_stock_chain(action);
    if (action.type==ActionType::StockSet) {
        auto& cpu=state_.players[1];
        const auto index=static_cast<std::size_t>(action.source_index);
        if (config_.ruleset_id!="retail:native-free-duel-rules" || action.actor!=1 || state_.turn_number!=2 ||
            state_.played_this_turn || !cpu.field.empty() || cpu.hand.size()!=5 || cpu.draw_index!=5 ||
            index<cpu.draw_index || index>=cpu.deck.size() || index>=20 || action.target_index!=-1 || action.face_down)
            return reject("illegal_action","Invalid opening stock exchange");
        const auto* card=content_.card(cpu.deck[index]);
        if (!card || card->kind!=CardKind::Monster || action.guardian!=card->guardian_primary)
            return reject("illegal_action","Invalid stock monster");
        std::swap(cpu.deck.front(),cpu.deck[index]);
        remove_hand_card(1,0);
        cpu.field.push_back({card->id,action.guardian,false,true});
        state_.played_this_turn=true;
        return {true,std::nullopt,{{EventType::CardPlayed,1,0,card->id,0,"monster_played"}},state_hash()};
    }
    if (action.type == ActionType::Play && action.source_index >= 0 &&
        static_cast<std::size_t>(action.source_index) < state_.players[action.actor].hand.size()) {
        const auto* card = content_.card(state_.players[action.actor].hand[static_cast<std::size_t>(action.source_index)]);
        if (card && action.guardian == GuardianStar::None) action.guardian = card->guardian_primary;
    }
    if (action.type == ActionType::Fuse && action.guardian == GuardianStar::None &&
        action.source_index >= 0 && action.target_index > action.source_index) {
        const auto& hand = state_.players[action.actor].hand;
        if (static_cast<std::size_t>(action.target_index) < hand.size()) {
            const auto* card = content_.fusion_result(hand[static_cast<std::size_t>(action.source_index)],
                                                     hand[static_cast<std::size_t>(action.target_index)]);
            if (card) action.guardian = card->guardian_primary;
        }
    }
    if ((action.type==ActionType::Cast || action.type==ActionType::Activate) && config_.rules>=1 &&
        action.target_index>=0 && action.guardian==GuardianStar::None) {
        ChainInfo made;
        const auto* card=equip_result(action,&made);
        if (card && !made.equipped && card->kind==CardKind::Monster) action.guardian=card->guardian_primary;
    }
    const CardDefinition* chain = nullptr;
    ChainInfo info;
    int fusions = 0;
    if (action.type == ActionType::Chain || action.type==ActionType::FieldChain) {
        const bool on_field = action.type==ActionType::FieldChain;
        chain = chain_result(action.source_index,action.target_index,&fusions,&info);
        if (!chain || (on_field ? action.target_index<0 : action.target_index!=-1) || action.face_down)
            return reject("illegal_action", "Invalid hand order or target");
        const auto* monster=chain->kind==CardKind::Monster ? chain :
            ritual_result(chain->id,nullptr,action.target_index);
        info.kept=info.kept && config_.rules>=1;
        if (info.kept && !info.missed) {
            const auto star=state_.players[action.actor].field[static_cast<std::size_t>(action.target_index)].guardian;
            if (action.guardian==GuardianStar::None) action.guardian=star;
            if (action.guardian!=star) return reject("illegal_action", "An equipped monster keeps its guardian");
        } else if (action.guardian!=GuardianStar::None && (!monster || (action.guardian!=monster->guardian_primary &&
             action.guardian!=monster->guardian_secondary)))
            return reject("illegal_action", "Invalid result guardian");
        if (monster && action.guardian==GuardianStar::None) action.guardian=monster->guardian_primary;
    } else {
        const auto legal = legal_actions(false);
        auto base_action = action;
        if (base_action.type == ActionType::Play) base_action.face_down = false;
        if (std::find(legal.begin(), legal.end(), base_action) == legal.end()) {
            return reject("illegal_action", "Action is not legal in the current state");
        }
    }

    ActionResult result;
    result.accepted = true;
    const auto actor = action.actor;
    const auto other = static_cast<std::uint8_t>(1U - actor);
    auto& player = state_.players[actor];
    auto& opponent = state_.players[other];

    if (action.type==ActionType::Cast || action.type==ActionType::Activate || action.type==ActionType::SetMagic) {
        resolve_magic(action,result);
    } else if (action.type == ActionType::Play) {
        const auto hand_index = static_cast<std::size_t>(action.source_index);
        const auto card_id = player.hand[hand_index];
        const auto number = player.hand_numbers[hand_index];
        remove_hand_card(actor,hand_index);
        player.field.push_back({card_id, action.guardian, false, action.face_down});
        player.field.back().number = number;
        state_.played_this_turn = true;
        result.events.push_back({EventType::CardPlayed, actor, other, card_id, 0, "monster_played"});
    } else if (action.type == ActionType::Fuse) {
        const auto first = static_cast<std::size_t>(action.source_index);
        const auto second = static_cast<std::size_t>(action.target_index);
        const auto* fused = content_.fusion_result(player.hand[first], player.hand[second]);
        // Legality guarantees distinct indices in ascending order. Consume the
        // later slot first, leaving every other card in the same order.
        remove_hand_card(actor,second);
        remove_hand_card(actor,first);
        player.field.push_back({fused->id, action.guardian, false});
        state_.played_this_turn = true;
        result.events.push_back({EventType::CardPlayed, actor, other, fused->id, 0, "fusion",1});
    } else if (chain) {
        auto digits = std::to_string(action.source_index);
        std::sort(digits.rbegin(),digits.rend());
        for (const auto d : digits) remove_hand_card(actor,static_cast<std::size_t>(d-'1'));
        const bool replace = action.type==ActionType::FieldChain;
        state_.played_this_turn = true;
        const auto slot=static_cast<std::size_t>(action.target_index);
        const bool monster=chain->kind==CardKind::Monster;
        result.events.push_back({EventType::CardPlayed,actor,other,chain->id,
            replace ? action.target_index : action.source_index,
            monster ? (replace ? "field_chain" : "chain") : "chain_magic",fusions,false,info.equips});
        if (monster) {
            FieldCard unit{chain->id,action.guardian};
            if (info.kept) {
                unit=player.field[slot];
                unit.guardian=action.guardian;
                unit.face_down=false;
            }
            unit.equipment=info.equipment;
            // Reverse Trap subtracts twice the boosts since the last recipe.
            // A failed monster pair clears the visible bonus but not this sum.
            if (info.reversible && trigger_trap(other,689,result)) unit.equipment-=2*info.reversible;
            if (replace) player.field[slot]=unit;
            else player.field.push_back(unit);
        } else {
            if (replace) {
                result.events.push_back({EventType::MonsterDestroyed,actor,actor,
                    player.field[slot].card_id,action.target_index,"material"});
                player.field.erase(player.field.begin()+action.target_index);
            }
            action.target_index=-1;
            resolve_effect(action,chain->id,result);
        }
    } else if (action.type == ActionType::ChangePosition) {
        auto& monster = player.field[static_cast<std::size_t>(action.source_index)];
        monster.defending = !monster.defending;
        result.events.push_back({EventType::PositionChanged, actor, other, monster.card_id, action.source_index,
                                 monster.defending ? "defense" : "attack"});
    } else if (action.type == ActionType::Attack) {
        const auto source = static_cast<std::size_t>(action.source_index);
        const auto attacker_field = player.field[source];
        const auto* attacker = content_.card(attacker_field.card_id);
        const auto declared = result.events.size();
        result.events.push_back({EventType::AttackDeclared, actor, other, attacker_field.card_id, 0,
            action.target_index < 0 ? "direct" : "monster"});
        player.field[source].has_attacked = true;
        player.field[source].face_down = false;
        const int attack=std::clamp(attacker->attack+attacker_field.equipment,0,9999);
        if (trigger_trap(other,686,result,attack)) {
            player.field.erase(player.field.begin()+static_cast<std::ptrdiff_t>(source));
            result.events.push_back({EventType::MonsterDestroyed,actor,other,attacker_field.card_id,action.source_index,"trap"});
        } else if (result.events.back().detail=="decoy_trap") {
            // The attack is spent on the fake trap. Nobody is hurt.
        } else if (action.target_index < 0) {
            const auto damage=attack;
            opponent.life_points -= damage;
            result.events.push_back({EventType::LifePointsChanged, other, actor, {}, -damage, "direct_attack"});
        } else {
            const auto target = static_cast<std::size_t>(action.target_index);
            opponent.field[target].face_down = false;
            const auto defender_field = opponent.field[target];
            const auto* defender = content_.card(defender_field.card_id);
            std::int32_t attacker_power = attack;
            std::int32_t defender_power = std::clamp((defender_field.defending ? defender->defense : defender->attack)+defender_field.equipment,0,9999);
            const bool strikes = guardian_advantage(attacker_field.guardian, defender_field.guardian);
            const bool resists = guardian_advantage(defender_field.guardian, attacker_field.guardian);
            if (strikes) attacker_power += rules_.guardian_bonus;
            if (resists) defender_power += rules_.guardian_bonus;
            if ((strikes || resists) && rules_.guardian_bonus) {
                result.events[declared].star = strikes ? attacker_field.guardian : defender_field.guardian;
                result.events[declared].star_defends = resists;
            }
            if (attacker_power > defender_power) {
                const auto damage = attacker_power - defender_power;
                opponent.field.erase(opponent.field.begin() + static_cast<std::ptrdiff_t>(target));
                result.events.push_back({EventType::MonsterDestroyed, other, actor, defender_field.card_id, 0, "battle"});
                if (!defender_field.defending) {
                    opponent.life_points -= damage;
                    result.events.push_back({EventType::LifePointsChanged, other, actor, {}, -damage, "battle_damage"});
                }
            } else if (attacker_power < defender_power) {
                const auto damage = defender_power - attacker_power;
                if (!defender_field.defending) {
                    player.field.erase(player.field.begin() + static_cast<std::ptrdiff_t>(source));
                    result.events.push_back({EventType::MonsterDestroyed, actor, other, attacker_field.card_id, 0, "battle"});
                }
                player.life_points -= damage;
                result.events.push_back({EventType::LifePointsChanged, actor, other, {}, -damage, "battle_damage"});
            } else if (!defender_field.defending) {
                opponent.field.erase(opponent.field.begin() + static_cast<std::ptrdiff_t>(target));
                player.field.erase(player.field.begin() + static_cast<std::ptrdiff_t>(source));
                result.events.push_back({EventType::MonsterDestroyed, other, actor, defender_field.card_id, 0, "mutual_battle"});
                result.events.push_back({EventType::MonsterDestroyed, actor, other, attacker_field.card_id, 0, "mutual_battle"});
            }
        }
        finish_if_life_depleted(result.events);
    } else {
        result.events.push_back({EventType::TurnEnded, actor, other, {}, 0, "end_turn"});
        if (player.attack_lock) --player.attack_lock;
        state_.active_player = other;
        ++state_.turn_number;
        state_.played_this_turn = false;
        for (auto& field_card : opponent.field) field_card.has_attacked = false;
        draw_to(other, rules_.draw_to_hand_size, &result.events);
    }
    result.state_hash = state_hash();
    return result;
}

std::string Match::state_hash() const {
    StableHasher hash;
    hash.add("fmcore-match-state-v1");
    hash.add(content_.content_hash());
    hash.add(config_.ruleset_id);
    if (config_.typed_removal && config_.ruleset_id=="retail:native-free-duel-rules") hash.add("typed-removal");
    hash.add_number(config_.seed);
    if (config_.terrain) {
        hash.add("start-field");
        hash.add_number(config_.terrain);
    }
    if (state_.terrain!=config_.terrain) {
        hash.add("current-field");
        hash.add_number(state_.terrain);
    }
    hash.add_number(state_.schema_version);
    hash.add_number(state_.active_player);
    hash.add_number(state_.turn_number);
    hash.add_number(state_.played_this_turn);
    hash.add_number(state_.winner);
    hash.add_number(state_.rng_state);
    hash.add_number(state_.rng_calls);
    for (const auto& player : state_.players) {
        if (player.attack_lock) {
            hash.add("attack-lock");
            hash.add_number(player.attack_lock);
        }
        hash.add_number(player.life_points);
        hash_strings(hash, player.deck);
        hash.add_number(player.draw_index);
        hash_strings(hash, player.hand);
        hash.add_number(player.field.size());
        for (const auto& field : player.field) {
            hash.add(field.card_id);
            hash.add_number(field.guardian);
            hash.add_number(field.has_attacked);
            if (field.face_down) hash.add("face-down");
            if (field.defending) hash.add("defending");
            if (field.equipment) {
                hash.add("equipment");
                hash.add_number(field.equipment);
            }
        }
        for (std::size_t i=0;i<player.back_row.size();++i) {
            if (player.back_row[i].empty()) continue;
            hash.add("back-row");
            hash.add_number(i);
            hash.add(player.back_row[i]);
        }
    }
    return hash.finish();
}

std::vector<Action> legal_actions(const Match& match) { return match.legal_actions(); }
ActionResult apply_action(Match& match, const Action& action) { return match.apply_action(action); }
std::string state_hash(const Match& match) { return match.state_hash(); }

ReplayLog begin_replay(const ContentRegistry& content, const Match& match) {
    ReplayLog replay;
    replay.content_hash = content.content_hash();
    replay.pack_locks = content.pack_locks();
    replay.ruleset_id = match.config().ruleset_id;
    replay.seed = match.config().seed;
    replay.terrain = match.config().terrain;
    replay.opponent_rolls = match.config().opponent_rolls;
    replay.typed_removal = match.config().typed_removal && replay.ruleset_id=="retail:native-free-duel-rules";
    replay.rules = replay.ruleset_id=="retail:native-free-duel-rules" ? match.config().rules : 0U;
    replay.starting_decks = match.config().starting_decks;
    replay.life_points = match.config().life_points;
    replay.checkpoints.push_back({0, match.state_hash()});
    return replay;
}

ActionResult apply_and_record(Match& match, const Action& action, ReplayLog& replay) {
    auto result = match.apply_action(action);
    if (result.accepted) {
        replay.actions.push_back(action);
        replay.checkpoints.push_back({replay.actions.size(), result.state_hash});
    }
    return result;
}

ReplayVerification verify_replay(const ContentRegistry& content, const ReplayLog& replay) {
    ReplayVerification verification;
    if (!valid_schema(replay.schema_version)) {
        add_error(verification.errors, "unsupported_schema", "Replay schema is not supported");
        return verification;
    }
    const auto locks = content.verify_pack_locks(replay.pack_locks);
    verification.errors.insert(verification.errors.end(), locks.errors.begin(), locks.errors.end());
    if (content.content_hash() != replay.content_hash) {
        add_error(verification.errors, "content_hash_mismatch", "Replay content registry hash does not match loaded content");
    }
    if (replay.checkpoints.size() != replay.actions.size() + 1U) {
        add_error(verification.errors, "invalid_checkpoints", "Replay must contain an initial checkpoint and one checkpoint per action");
    } else {
        for (std::size_t i = 0; i < replay.checkpoints.size(); ++i) {
            if (replay.checkpoints[i].action_count != i) {
                add_error(verification.errors, "invalid_checkpoints", "Replay checkpoints are not sequential");
                break;
            }
        }
    }
    if (!verification.errors.empty()) return verification;

    MatchConfig config;
    config.ruleset_id = replay.ruleset_id;
    config.seed = replay.seed;
    config.terrain = replay.terrain;
    config.opponent_rolls = replay.opponent_rolls;
    config.typed_removal = replay.typed_removal;
    config.rules = replay.rules;
    config.life_points = replay.life_points;
    config.starting_decks = replay.starting_decks;
    auto created = create_match(content, config);
    if (!created) {
        verification.errors = std::move(created.errors);
        return verification;
    }
    auto match = std::move(*created.value);
    if (match.state_hash() != replay.checkpoints[0].state_hash) {
        add_error(verification.errors, "checkpoint_mismatch", "Replay initial state hash does not match");
        return verification;
    }
    for (std::size_t i = 0; i < replay.actions.size(); ++i) {
        const auto applied = match.apply_action(replay.actions[i]);
        if (!applied.accepted) {
            add_error(verification.errors, "illegal_replay_action", "Replay action " + std::to_string(i) + " is not legal");
            break;
        }
        ++verification.verified_actions;
        if (applied.state_hash != replay.checkpoints[i + 1U].state_hash) {
            add_error(verification.errors, "checkpoint_mismatch", "Replay state diverged after action " + std::to_string(i + 1U));
            break;
        }
    }
    verification.valid = verification.errors.empty();
    if (verification.valid) verification.final_state = match.state();
    return verification;
}

Result<DraftProgress> create_draft_gauntlet(
    const ContentRegistry& content,
    std::string_view mode_id,
    std::uint32_t seed) {
    Result<DraftProgress> result;
    const auto* mode = content.mode(mode_id);
    if (!mode) {
        add_error(result.errors, "missing_mode", "Draft mode '" + std::string(mode_id) + "' is not loaded");
        return result;
    }
    DraftProgress draft;
    draft.mode_id = std::string(mode_id);
    draft.seed = seed;
    draft.rng_state = seed;
    generate_offer(draft, mode->draft_pool, mode->draft_pack_size, false);
    result.value = std::move(draft);
    return result;
}

Status choose_draft_cards(
    const ContentRegistry& content,
    DraftProgress& draft,
    const std::vector<std::size_t>& offer_indices) {
    Status status;
    const auto* mode = content.mode(draft.mode_id);
    if (!mode) {
        add_error(status.errors, "missing_mode", "Draft mode is not loaded");
        return status;
    }
    if (draft.stage != DraftStage::Drafting) {
        add_error(status.errors, "wrong_draft_stage", "Cards can only be selected during drafting");
        return status;
    }
    if (offer_indices.size() != mode->draft_picks_per_pack) {
        add_error(status.errors, "invalid_pick_count", "Draft selection must contain exactly " + std::to_string(mode->draft_picks_per_pack) + " choices");
        return status;
    }
    std::set<std::size_t> unique;
    for (const auto index : offer_indices) {
        if (index >= draft.current_offer.size()) {
            add_error(status.errors, "invalid_pick_index", "Draft selection index is outside the current offer");
        } else if (!unique.insert(index).second) {
            add_error(status.errors, "duplicate_pick", "A draft offer slot cannot be selected twice");
        }
    }
    if (!status.errors.empty()) return status;
    for (const auto index : offer_indices) draft.deck.push_back(draft.current_offer[index]);
    ++draft.current_pack;
    draft.current_offer.clear();
    if (draft.current_pack == mode->draft_pack_count) {
        PsxRng rng(draft.rng_state, draft.rng_calls);
        draft.current_match_seed = next_match_seed(rng);
        update_rng(draft, rng);
        draft.stage = DraftStage::ReadyForEncounter;
    } else {
        generate_offer(draft, mode->draft_pool, mode->draft_pack_size, false);
    }
    return status;
}

Result<MatchConfig> draft_match_config(const ContentRegistry& content, const DraftProgress& draft) {
    Result<MatchConfig> result;
    const auto validation = validate_draft_references(content, draft);
    result.errors = validation.errors;
    const auto* mode = content.mode(draft.mode_id);
    if (!mode) return result;
    if (draft.stage != DraftStage::ReadyForEncounter || draft.encounter_index >= mode->encounter_ids.size()) {
        add_error(result.errors, "wrong_draft_stage", "Draft is not ready for an encounter");
        return result;
    }
    const auto* opponent = content.duelist(mode->encounter_ids[draft.encounter_index]);
    if (!opponent) {
        add_error(result.errors, "missing_duelist", "Draft encounter duelist is not loaded");
        return result;
    }
    if (!result.errors.empty()) return result;
    MatchConfig config;
    config.ruleset_id = mode->ruleset_id;
    config.seed = draft.current_match_seed;
    config.starting_decks[0] = draft.deck;
    config.starting_decks[1] = opponent->deck;
    result.value = std::move(config);
    return result;
}

Status finish_draft_encounter(const ContentRegistry& content, DraftProgress& draft, bool player_won) {
    Status status;
    const auto* mode = content.mode(draft.mode_id);
    if (!mode) {
        add_error(status.errors, "missing_mode", "Draft mode is not loaded");
        return status;
    }
    if (draft.stage != DraftStage::ReadyForEncounter || draft.encounter_index >= mode->encounter_ids.size()) {
        add_error(status.errors, "wrong_draft_stage", "Draft is not in an encounter");
        return status;
    }
    if (!player_won) {
        draft.stage = DraftStage::Failed;
        return status;
    }
    if (draft.encounter_index + 1U == mode->encounter_ids.size()) {
        draft.encounter_index = mode->encounter_ids.size();
        draft.stage = DraftStage::Complete;
        return status;
    }
    generate_offer(draft, mode->reward_pool, mode->reward_choice_count, true);
    draft.stage = DraftStage::AwaitingReward;
    return status;
}

Status choose_draft_reward(
    const ContentRegistry& content,
    DraftProgress& draft,
    std::size_t reward_index,
    std::size_t replace_deck_index) {
    Status status;
    const auto* mode = content.mode(draft.mode_id);
    if (!mode) {
        add_error(status.errors, "missing_mode", "Draft mode is not loaded");
        return status;
    }
    if (draft.stage != DraftStage::AwaitingReward) {
        add_error(status.errors, "wrong_draft_stage", "Draft is not awaiting a reward");
    } else if (reward_index >= draft.reward_offer.size()) {
        add_error(status.errors, "invalid_reward_index", "Reward selection is outside the current offer");
    } else if (replace_deck_index >= draft.deck.size()) {
        add_error(status.errors, "invalid_deck_index", "Replacement index is outside the draft deck");
    }
    if (!status.errors.empty()) return status;
    draft.deck[replace_deck_index] = draft.reward_offer[reward_index];
    draft.reward_offer.clear();
    ++draft.encounter_index;
    PsxRng rng(draft.rng_state, draft.rng_calls);
    draft.current_match_seed = next_match_seed(rng);
    update_rng(draft, rng);
    draft.stage = DraftStage::ReadyForEncounter;
    return status;
}

SaveProfile save_draft(
    std::string profile_id,
    const ContentRegistry& content,
    const DraftProgress& draft) {
    SaveProfile save;
    save.profile_id = std::move(profile_id);
    save.content_hash = content.content_hash();
    save.pack_locks = content.pack_locks();
    save.active_mode_id = draft.mode_id;
    save.native_deck = draft.deck;
    save.draft = draft;
    return save;
}

Result<DraftProgress> resume_draft(const ContentRegistry& content, const SaveProfile& save) {
    Result<DraftProgress> result;
    if (!valid_schema(save.schema_version)) {
        add_error(result.errors, "unsupported_schema", "Save profile schema is not supported");
    }
    const auto locks = content.verify_pack_locks(save.pack_locks);
    result.errors.insert(result.errors.end(), locks.errors.begin(), locks.errors.end());
    if (save.content_hash != content.content_hash()) {
        add_error(result.errors, "content_hash_mismatch", "Save content registry hash does not match loaded content");
    }
    if (!save.draft) {
        add_error(result.errors, "missing_draft", "Save does not contain Draft Gauntlet progress");
    } else {
        const auto validation = validate_draft_references(content, *save.draft);
        result.errors.insert(result.errors.end(), validation.errors.begin(), validation.errors.end());
        if (save.active_mode_id != save.draft->mode_id || save.native_deck != save.draft->deck) {
            add_error(result.errors, "save_inconsistent", "Save profile summary does not match embedded draft progress");
        }
    }
    if (result.errors.empty()) result.value = *save.draft;
    return result;
}

std::string serialize_save(const SaveProfile& save) {
    std::ostringstream out;
    out << "FMCORE_SAVE " << save.schema_version << '\n';
    out << "profile " << hex_encode(save.profile_id) << '\n';
    out << "content " << hex_encode(save.content_hash) << '\n';
    out << "retail " << (save.retail_compatible ? 1 : 0) << '\n';
    out << "mode " << hex_encode(save.active_mode_id) << '\n';
    write_pack_locks(out, save.pack_locks);
    write_string_vector(out, "native_deck", save.native_deck);
    out << "has_draft " << (save.draft ? 1 : 0) << '\n';
    if (save.draft) {
        const auto& draft = *save.draft;
        out << "draft " << draft.schema_version << ' ' << hex_encode(draft.mode_id) << ' '
            << draft.seed << ' ' << draft.rng_state << ' ' << draft.rng_calls << ' '
            << static_cast<unsigned>(draft.stage) << ' ' << draft.current_pack << ' '
            << draft.encounter_index << ' ' << draft.current_match_seed << '\n';
        write_string_vector(out, "draft_deck", draft.deck);
        write_string_vector(out, "draft_offer", draft.current_offer);
        write_string_vector(out, "reward_offer", draft.reward_offer);
    }
    out << "END\n";
    return out.str();
}

Result<SaveProfile> deserialize_save(std::string_view bytes) {
    TokenReader reader(bytes);
    SaveProfile save;
    unsigned retail = 0;
    unsigned has_draft = 0;
    if (!reader.label("FMCORE_SAVE") || !reader.number(save.schema_version) || !valid_schema(save.schema_version) ||
        !reader.label("profile") || !reader.text(save.profile_id) ||
        !reader.label("content") || !reader.text(save.content_hash) ||
        !reader.label("retail") || !reader.number(retail) || retail > 1 ||
        !reader.label("mode") || !reader.text(save.active_mode_id) ||
        !read_pack_locks(reader, save.pack_locks) ||
        !read_string_vector(reader, "native_deck", save.native_deck) ||
        !reader.label("has_draft") || !reader.number(has_draft) || has_draft > 1) {
        return wire_error<SaveProfile>("Save header or profile fields are malformed");
    }
    save.retail_compatible = retail != 0;
    if (has_draft != 0) {
        DraftProgress draft;
        unsigned stage = 0;
        if (!reader.label("draft") || !reader.number(draft.schema_version) || !reader.text(draft.mode_id) ||
            !reader.number(draft.seed) || !reader.number(draft.rng_state) || !reader.number(draft.rng_calls) ||
            !reader.number(stage) || stage > static_cast<unsigned>(DraftStage::Failed) ||
            !reader.number(draft.current_pack) || !reader.number(draft.encounter_index) ||
            !reader.number(draft.current_match_seed) ||
            !read_string_vector(reader, "draft_deck", draft.deck) ||
            !read_string_vector(reader, "draft_offer", draft.current_offer) ||
            !read_string_vector(reader, "reward_offer", draft.reward_offer)) {
            return wire_error<SaveProfile>("Embedded draft fields are malformed");
        }
        draft.stage = static_cast<DraftStage>(stage);
        save.draft = std::move(draft);
    }
    if (!reader.label("END") || !reader.finished()) return wire_error<SaveProfile>("Save has trailing or missing fields");
    Result<SaveProfile> result;
    result.value = std::move(save);
    return result;
}

std::string serialize_replay(const ReplayLog& replay) {
    std::ostringstream out;
    out << "FMCORE_REPLAY " << replay.schema_version << '\n';
    out << "content " << hex_encode(replay.content_hash) << '\n';
    out << "ruleset " << hex_encode(replay.ruleset_id) << '\n';
    out << "seed " << replay.seed << '\n';
    write_pack_locks(out, replay.pack_locks);
    write_string_vector(out, "deck0", replay.starting_decks[0]);
    write_string_vector(out, "deck1", replay.starting_decks[1]);
    if (replay.terrain) out << "terrain " << replay.terrain << '\n';
    if (replay.opponent_rolls) out << "opponent_rolls " << replay.opponent_rolls << '\n';
    if (replay.typed_removal) out << "typed_removal\n";
    if (replay.rules) out << "rules " << replay.rules << '\n';
    if (replay.life_points[0] || replay.life_points[1])
        out << "life_points " << replay.life_points[0] << ' ' << replay.life_points[1] << '\n';
    out << "actions " << replay.actions.size() << '\n';
    for (const auto& action : replay.actions) {
        const unsigned opcode = action.type==ActionType::Play && action.face_down ? 4U : static_cast<unsigned>(action.type);
        out << "action " << opcode << ' ' << static_cast<unsigned>(action.actor)
            << ' ' << action.source_index << ' ' << action.target_index << ' '
            << static_cast<unsigned>(action.guardian) << '\n';
    }
    out << "checkpoints " << replay.checkpoints.size() << '\n';
    for (const auto& checkpoint : replay.checkpoints) {
        out << "checkpoint " << checkpoint.action_count << ' ' << hex_encode(checkpoint.state_hash) << '\n';
    }
    out << "END\n";
    return out.str();
}

Result<ReplayLog> deserialize_replay(std::string_view bytes) {
    TokenReader reader(bytes);
    ReplayLog replay;
    if (!reader.label("FMCORE_REPLAY") || !reader.number(replay.schema_version) || !valid_schema(replay.schema_version) ||
        !reader.label("content") || !reader.text(replay.content_hash) ||
        !reader.label("ruleset") || !reader.text(replay.ruleset_id) ||
        !reader.label("seed") || !reader.number(replay.seed) ||
        !read_pack_locks(reader, replay.pack_locks) ||
        !read_string_vector(reader, "deck0", replay.starting_decks[0]) ||
        !read_string_vector(reader, "deck1", replay.starting_decks[1])) {
        return wire_error<ReplayLog>("Replay header or match fields are malformed");
    }
    std::size_t action_count = 0;
    std::string next;
    if (!reader.number(next)) return wire_error<ReplayLog>("Missing actions");
    if (next=="terrain" && (!reader.number(replay.terrain) || !replay.terrain ||
        replay.terrain>6 || !reader.number(next))) return wire_error<ReplayLog>("Invalid terrain");
    if (next=="opponent_rolls" && (!reader.number(replay.opponent_rolls) || replay.opponent_rolls<40 ||
        replay.opponent_rolls>kMaxOpponentRolls || !reader.number(next))) return wire_error<ReplayLog>("Invalid opponent rolls");
    if (next=="typed_removal") {
        if (replay.ruleset_id!="retail:native-free-duel-rules" || !reader.number(next))
            return wire_error<ReplayLog>("Invalid removal rules");
        replay.typed_removal=true;
    }
    if (next=="rules" && (replay.ruleset_id!="retail:native-free-duel-rules" || !reader.number(replay.rules) ||
        !replay.rules || replay.rules>kDuelRules || !reader.number(next))) return wire_error<ReplayLog>("Invalid duel rules");
    if (next=="life_points" && (!reader.number(replay.life_points[0]) || !reader.number(replay.life_points[1]) ||
        replay.life_points[0]<1 || replay.life_points[1]<1 || replay.life_points[0]>9999 ||
        replay.life_points[1]>9999 || !reader.number(next))) return wire_error<ReplayLog>("Invalid life points");
    if (next!="actions" || !reader.count(action_count)) return wire_error<ReplayLog>("Replay action count is malformed");
    replay.actions.reserve(action_count);
    for (std::size_t i = 0; i < action_count; ++i) {
        unsigned type = 0;
        unsigned actor = 0;
        unsigned guardian = 0;
        Action action;
        if (!reader.label("action") || !reader.number(type) || type > 16U ||
            !reader.number(actor) || actor > 1 || !reader.number(action.source_index) ||
            !reader.number(action.target_index) || !reader.number(guardian) ||
            guardian > static_cast<unsigned>(GuardianStar::Neptune)) {
            return wire_error<ReplayLog>("Replay action is malformed");
        }
        action.face_down = type==4U;
        action.type = action.face_down ? ActionType::Play : static_cast<ActionType>(type);
        action.actor = static_cast<std::uint8_t>(actor);
        action.guardian = static_cast<GuardianStar>(guardian);
        replay.actions.push_back(action);
    }
    std::size_t checkpoint_count = 0;
    if (!reader.label("checkpoints") || !reader.count(checkpoint_count)) return wire_error<ReplayLog>("Replay checkpoint count is malformed");
    replay.checkpoints.reserve(checkpoint_count);
    for (std::size_t i = 0; i < checkpoint_count; ++i) {
        StateCheckpoint checkpoint;
        if (!reader.label("checkpoint") || !reader.number(checkpoint.action_count) || !reader.text(checkpoint.state_hash)) {
            return wire_error<ReplayLog>("Replay checkpoint is malformed");
        }
        replay.checkpoints.push_back(std::move(checkpoint));
    }
    if (!reader.label("END") || !reader.finished()) return wire_error<ReplayLog>("Replay has trailing or missing fields");
    Result<ReplayLog> result;
    result.value = std::move(replay);
    return result;
}

ContentPack make_original_sample_pack() {
    ContentPack pack;
    pack.id = "mod:fmcore-sample";
    pack.version = "1.0.0";

    const auto card = [](std::string id, std::string name, std::string description, std::int32_t attack,
                         std::int32_t defense, GuardianStar primary, GuardianStar secondary) {
        CardDefinition definition;
        definition.id = std::move(id);
        definition.name = std::move(name);
        definition.description = std::move(description);
        definition.attack = attack;
        definition.defense = defense;
        definition.guardian_primary = primary;
        definition.guardian_secondary = secondary;
        definition.tags = {"fmcore-original", "draft-gauntlet"};
        return definition;
    };
    pack.cards = {
        card("mod:fmcore-sample:asterion-wayfinder", "Asterion Wayfinder", "A starlit navigator who charts safe passages through shifting constellations.", 1450, 1200, GuardianStar::Sun, GuardianStar::Moon),
        card("mod:fmcore-sample:copper-finch", "Copper Finch", "Its bright wings ring like a tiny bell above the old observatory.", 900, 700, GuardianStar::Mercury, GuardianStar::Jupiter),
        card("mod:fmcore-sample:glass-reef-warden", "Glass Reef Warden", "A patient guardian shaped by tide, sand, and moonlit glass.", 1400, 1900, GuardianStar::Moon, GuardianStar::Neptune),
        card("mod:fmcore-sample:ember-archivist", "Ember Archivist", "It preserves forgotten stories as sparks that never consume the page.", 1300, 1200, GuardianStar::Venus, GuardianStar::Saturn),
        card("mod:fmcore-sample:mossback-giant", "Mossback Giant", "A walking hill whose footsteps leave new gardens behind.", 1800, 2100, GuardianStar::Uranus, GuardianStar::Pluto),
        card("mod:fmcore-sample:moonwire-drake", "Moonwire Drake", "Silver threads hum between its wings whenever a brave choice is made.", 2200, 1800, GuardianStar::Neptune, GuardianStar::Sun),
    };

    FusionRule fusion;
    fusion.id = "mod:fmcore-sample:reef-ember-to-moonwire";
    fusion.left_card_id = "mod:fmcore-sample:glass-reef-warden";
    fusion.right_card_id = "mod:fmcore-sample:ember-archivist";
    fusion.result_card_id = "mod:fmcore-sample:moonwire-drake";
    pack.fusions.push_back(fusion);

    RulesetDefinition rules;
    rules.id = "mod:fmcore-sample:foundation-rules";
    rules.name = "FM Core Foundation Rules";
    rules.implemented_mechanics = {
        "retail_lcg", "retail_40_card_shuffle", "draw_to_five", "one_monster_play_per_turn",
        "direct_attack", "monster_battle", "guardian_star_bonus", "life_points", "deck_depletion"
    };
    rules.unimplemented_retail_mechanics = {
        "fusion_resolution", "equipment", "rituals", "spells", "traps", "terrain",
        "defense_position", "retail_ai", "rank_and_drops", "campaign_story"
    };
    pack.rulesets.push_back(rules);

    const std::array<std::string, 6> ids = {
        "mod:fmcore-sample:copper-finch",
        "mod:fmcore-sample:ember-archivist",
        "mod:fmcore-sample:glass-reef-warden",
        "mod:fmcore-sample:asterion-wayfinder",
        "mod:fmcore-sample:mossback-giant",
        "mod:fmcore-sample:moonwire-drake",
    };
    const std::array<std::string, 5> names = {
        "Gatewatch Apprentice", "Reef Cartographer", "Archive Keeper", "Garden Colossus", "Moonwire Champion"
    };
    for (std::size_t i = 0; i < names.size(); ++i) {
        DuelistDefinition duelist;
        duelist.id = "mod:fmcore-sample:encounter-" + std::to_string(i + 1U);
        duelist.name = names[i];
        duelist.ai_level = static_cast<std::uint32_t>(i + 1U);
        for (std::size_t card_index = 0; card_index < 40; ++card_index) {
            const auto range = std::min<std::size_t>(ids.size(), i + 2U);
            duelist.deck.push_back(ids[(card_index + i) % range]);
        }
        pack.duelists.push_back(std::move(duelist));
    }

    ModeDefinition mode;
    mode.id = "mod:fmcore-sample:draft-gauntlet";
    mode.name = "Draft Gauntlet";
    mode.ruleset_id = rules.id;
    for (const auto& duelist : pack.duelists) mode.encounter_ids.push_back(duelist.id);
    mode.draft_pool.assign(ids.begin(), ids.begin() + 5);
    mode.reward_pool.assign(ids.begin(), ids.end());
    mode.draft_pack_count = 10;
    mode.draft_pack_size = 5;
    mode.draft_picks_per_pack = 4;
    mode.reward_choice_count = 3;
    pack.modes.push_back(std::move(mode));
    pack.content_hash = compute_pack_hash(pack);
    return pack;
}

}  // namespace fmcore
