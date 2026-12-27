#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace fmcore {

inline constexpr std::uint32_t kSchemaVersion = 1;
inline constexpr std::string_view kEngineVersion = "0.3.0";

struct Error {
    std::string code;
    std::string message;

    bool operator==(const Error&) const = default;
};

template <typename T>
struct Result {
    std::optional<T> value;
    std::vector<Error> errors;

    [[nodiscard]] explicit operator bool() const noexcept {
        return value.has_value() && errors.empty();
    }
};

struct Status {
    std::vector<Error> errors;

    [[nodiscard]] bool ok() const noexcept { return errors.empty(); }
    [[nodiscard]] explicit operator bool() const noexcept { return ok(); }
};

[[nodiscard]] bool is_namespaced_id(std::string_view id) noexcept;
[[nodiscard]] bool is_retail_id(std::string_view id) noexcept;

enum class CardKind : std::uint8_t {
    Monster,
    Spell,
    Trap,
    Ritual,
};

enum class GuardianStar : std::uint8_t {
    None,
    Sun,
    Moon,
    Venus,
    Mercury,
    Mars,
    Jupiter,
    Saturn,
    Uranus,
    Pluto,
    Neptune,
};

[[nodiscard]] bool guardian_advantage(GuardianStar attacker, GuardianStar defender) noexcept;

struct CardDefinition {
    std::uint32_t schema_version = kSchemaVersion;
    std::string id;
    std::string name;
    std::string description;
    CardKind kind = CardKind::Monster;
    std::int32_t attack = 0;
    std::int32_t defense = 0;
    GuardianStar guardian_primary = GuardianStar::None;
    GuardianStar guardian_secondary = GuardianStar::None;
    std::vector<std::string> tags;

    bool operator==(const CardDefinition&) const = default;
};

struct DuelistDefinition {
    std::uint32_t schema_version = kSchemaVersion;
    std::string id;
    std::string name;
    std::vector<std::string> deck;
    std::uint32_t ai_level = 0;

    bool operator==(const DuelistDefinition&) const = default;
};

struct FusionRule {
    std::uint32_t schema_version = kSchemaVersion;
    std::string id;
    std::string left_card_id;
    std::string right_card_id;
    std::string result_card_id;

    bool operator==(const FusionRule&) const = default;
};

struct RulesetDefinition {
    std::uint32_t schema_version = kSchemaVersion;
    std::string id;
    std::string name;
    std::int32_t starting_life_points = 8000;
    std::size_t deck_size = 40;
    std::size_t opening_hand_size = 5;
    std::size_t draw_to_hand_size = 5;
    std::size_t field_slots = 5;
    std::int32_t guardian_bonus = 500;
    std::vector<std::string> implemented_mechanics;
    std::vector<std::string> unimplemented_retail_mechanics;

    bool operator==(const RulesetDefinition&) const = default;
};

struct ModeDefinition {
    std::uint32_t schema_version = kSchemaVersion;
    std::string id;
    std::string name;
    std::string ruleset_id;
    std::vector<std::string> encounter_ids;
    std::vector<std::string> draft_pool;
    std::vector<std::string> reward_pool;
    std::size_t draft_pack_count = 10;
    std::size_t draft_pack_size = 5;
    std::size_t draft_picks_per_pack = 4;
    std::size_t reward_choice_count = 3;

    bool operator==(const ModeDefinition&) const = default;
};

struct PackDependency {
    std::string id;
    std::string version;
    std::string content_hash;

    bool operator==(const PackDependency&) const = default;
};

struct PackLock {
    std::string id;
    std::string version;
    std::string content_hash;

    bool operator==(const PackLock&) const = default;
};

struct ContentPack {
    std::uint32_t schema_version = kSchemaVersion;
    std::string id;
    std::string version;
    // Empty means "compute while loading". A non-empty value must match the
    // canonical digest returned by compute_pack_hash().
    std::string content_hash;
    // Optional verified SHA-256 of the canonical source manifest. Workshop
    // packs populate this so presentation/assets participate in exact pack,
    // save, and replay identity. Programmatic packs may leave it empty.
    std::string source_manifest_hash;
    std::vector<PackDependency> dependencies;
    bool retail_base = false;
    bool declares_retail_overrides = false;
    std::vector<CardDefinition> cards;
    std::vector<DuelistDefinition> duelists;
    std::vector<FusionRule> fusions;
    std::vector<RulesetDefinition> rulesets;
    std::vector<ModeDefinition> modes;
};

struct LoadOptions {
    bool allow_retail_overrides = false;
};

class RetailCache;
struct RetailCacheLoadOptions;
struct PlayerState;

class ContentRegistry {
public:
    [[nodiscard]] const CardDefinition* card(std::string_view id) const noexcept;
    [[nodiscard]] const DuelistDefinition* duelist(std::string_view id) const noexcept;
    [[nodiscard]] const FusionRule* fusion(std::string_view id) const noexcept;
    [[nodiscard]] const CardDefinition* fusion_result(std::string_view left, std::string_view right) const;
    [[nodiscard]] const RulesetDefinition* ruleset(std::string_view id) const noexcept;
    [[nodiscard]] const ModeDefinition* mode(std::string_view id) const noexcept;
    [[nodiscard]] bool playable(std::string_view id) const noexcept;
    [[nodiscard]] int terrain_modifier(std::string_view id, unsigned terrain) const {
        const auto it=terrain_modifiers_.find(id);
        return !terrain || terrain>6 || it==terrain_modifiers_.end() ? 0 : it->second[terrain-1];
    }
    [[nodiscard]] bool targeted_by(unsigned spell,std::string_view id,bool legacy=false) const;
    [[nodiscard]] bool equipment(std::string_view id) const { return equips_.contains(id); }
    [[nodiscard]] bool compatible(std::string_view equip,std::string_view target) const;
    [[nodiscard]] const CardDefinition* ritual_result(std::string_view id,const PlayerState& player,
        std::array<std::size_t,3>* materials=nullptr, int exclude=-1) const;
    [[nodiscard]] const std::array<std::string,4>* ritual_recipe(std::string_view id) const {
        const auto it=rituals_.find(id);
        return it==rituals_.end() ? nullptr : &it->second;
    }

    [[nodiscard]] const std::vector<PackLock>& pack_locks() const noexcept { return pack_locks_; }
    [[nodiscard]] const std::string& content_hash() const noexcept { return content_hash_; }
    [[nodiscard]] Status verify_pack_locks(const std::vector<PackLock>& expected) const;

private:
    std::map<std::string, CardDefinition, std::less<>> cards_;
    std::map<std::string, DuelistDefinition, std::less<>> duelists_;
    std::map<std::string, FusionRule, std::less<>> fusions_;
    std::map<std::pair<std::string, std::string>, std::string> fusion_pairs_;
    std::map<std::string, RulesetDefinition, std::less<>> rulesets_;
    std::map<std::string, ModeDefinition, std::less<>> modes_;
    std::vector<PackLock> pack_locks_;
    std::string content_hash_;

    std::map<std::string,std::array<int,6>,std::less<>> terrain_modifiers_;
    std::map<std::string,std::pair<int,int>,std::less<>> printed_stats_;
    std::map<std::string,std::vector<std::string>,std::less<>> equips_;
    std::map<std::string,unsigned,std::less<>> magic_ids_;
    // Three required field monsters (multiplicity matters), then the result.
    std::map<std::string,std::array<std::string,4>,std::less<>> rituals_;
    friend Result<RetailCache> load_retail_cache(std::string_view, const RetailCacheLoadOptions&);
    friend class Match;
    friend Result<ContentRegistry> load_content(std::vector<ContentPack>, const LoadOptions&);
};

[[nodiscard]] std::string compute_pack_hash(const ContentPack& pack);
[[nodiscard]] Result<ContentRegistry> load_content(
    std::vector<ContentPack> packs,
    const LoadOptions& options = {});

// Content Workshop manifests use an outer SHA-256 over canonical manifest JSON.
// Their dependency hashes refer to that outer digest. fmcore translates those
// references to the gameplay-only hashes used by ContentPack before loading.
struct WorkshopManifestDependency {
    std::string id;
    std::string version;
    std::string outer_sha256;

    bool operator==(const WorkshopManifestDependency&) const = default;
};

struct ParsedWorkshopManifest {
    // Definition data is mapped immediately. dependencies and content_hash on
    // this ContentPack stay empty until load_workshop_manifests() resolves the
    // manifest dependency SHA-256 values to gameplay hashes.
    ContentPack pack;
    std::vector<WorkshopManifestDependency> dependencies;
    std::string outer_sha256;
};

[[nodiscard]] Result<std::string> compute_workshop_manifest_hash(std::string_view json);
[[nodiscard]] Result<ParsedWorkshopManifest> parse_workshop_manifest_json(std::string_view json);
[[nodiscard]] Result<ContentRegistry> load_workshop_manifests(
    const std::vector<std::string>& manifest_jsons,
    const LoadOptions& options = {});

// Exact 32-bit LCG used by the retail game. The FM 40-card shuffle consumes
// 320 rand15() calls and performs 160 swap pairs. See THIRD_PARTY_NOTICES.md.
class PsxRng {
public:
    explicit PsxRng(std::uint32_t state = 0x55555555U, std::uint64_t calls = 0) noexcept
        : state_(state), calls_(calls) {}

    [[nodiscard]] std::uint16_t rand15() noexcept;
    [[nodiscard]] std::size_t bounded(std::size_t exclusive_upper);
    [[nodiscard]] std::uint32_t state() const noexcept { return state_; }
    [[nodiscard]] std::uint64_t calls() const noexcept { return calls_; }

    template <typename T>
    void shuffle_fm_40(std::vector<T>& values) {
        if (values.size() != 40) {
            throw std::invalid_argument("Forbidden Memories shuffle requires exactly 40 values");
        }
        for (std::size_t i = 0; i < 160; ++i) {
            const auto x = static_cast<std::size_t>(rand15() % 40U);
            const auto y = static_cast<std::size_t>(rand15() % 40U);
            std::swap(values[x], values[y]);
        }
    }

    template <typename T>
    void shuffle_deterministic(std::vector<T>& values) {
        if (values.size() < 2) {
            return;
        }
        for (std::size_t i = values.size() - 1; i > 0; --i) {
            std::swap(values[i], values[bounded(i + 1)]);
        }
    }

private:
    std::uint32_t state_;
    std::uint64_t calls_;
};

enum class ActionType : std::uint8_t {
    Play,
    Attack,
    EndTurn,
    Fuse, // Append only: preserve the three original replay wire values.
    ChangePosition = 5, // 4 is the face-down play wire variant.
    Chain = 6, // source_index: ordered one-based hand digits, e.g. 315.
    FieldChain = 7, // source_index: hand digits; target_index: own field material.
    StockSet = 8, // CPU opener: exchange hand slot zero with absolute deck index and set.
    StockChain = 9, // CPU plays: ordered 5-bit window positions (1..20), field or -1.
    CpuReplace = 10, // Single window position (1..20) onto a full monster row.
    CpuReplaceChain = 11, // Hand plan forced onto an occupied slot (StockChain encoding).
    Cast = 12, // Hand index; target is own monster for equipment.
    SetMagic = 13, // Hand index; target is an empty back-row slot.
    Activate = 14, // Back-row index; target as for Cast.
    StockMagic = 15, // CPU: exchange undrawn card with slot 0 and set in back row.
    StockCast = 16, // CPU: exchange undrawn immediate spell with slot 0 and cast.
};

struct Action {
    ActionType type = ActionType::EndTurn;
    std::uint8_t actor = 0;
    // Play: hand index. Attack: attacking field index. EndTurn: ignored.
    std::int32_t source_index = -1;
    // Attack: defending field index, or -1 for direct. Fuse: second hand index.
    std::int32_t target_index = -1;
    // Play: selected guardian star. None means primary.
    GuardianStar guardian = GuardianStar::None;

    // Optional presentation choice for a single monster play. Existing
    // actions are face up and retain the original replay representation.
    bool face_down = false;
    bool operator==(const Action&) const = default;
};

enum class EventType : std::uint8_t {
    CardPlayed,
    AttackDeclared,
    MonsterDestroyed,
    LifePointsChanged,
    CardsDrawn,
    TurnEnded,
    MatchEnded,
    PositionChanged,
};

struct Event {
    EventType type = EventType::CardPlayed;
    std::uint8_t actor = 0;
    std::uint8_t other_player = 0;
    std::string card_id;
    std::int32_t value = 0;
    std::string detail;
    // Successful recipes, including intermediate results later discarded.
    int fusions = 0;
    bool set_replacement = false; // As the computer asks for it. Face down only before rules 3.
    int equips = 0;
    // Attack presentation only. The renderer never writes this stream.
    std::uint32_t battle_seed = 0;
    // The guardian star that wins this battle's comparison, if one does.
    GuardianStar star = GuardianStar::None;
    bool star_defends = false;

    bool operator==(const Event&) const = default;
};

struct FieldCard {
    std::string card_id;
    GuardianStar guardian = GuardianStar::None;
    bool has_attacked = false;
    bool face_down = false;
    bool defending = false;
    int equipment = 0;
    unsigned number = 0; // Place in the owner's deck list. Zero after a fusion.

    bool operator==(const FieldCard&) const = default;
};

struct PlayerState {
    std::int32_t life_points = 0;
    std::vector<std::string> deck;
    std::size_t draw_index = 0;
    std::vector<std::string> hand;
    std::vector<FieldCard> field;
    std::array<std::string,5> back_row{};
    unsigned attack_lock=0;
    // The two-player rule DECK NUMBER shows each card's place (1-40) in its
    // owner's deck list. These follow the cards and never affect a duel, so
    // they are not part of the state hash.
    std::vector<unsigned> deck_numbers;
    std::vector<unsigned> hand_numbers;
    std::array<unsigned,5> back_numbers{};

    bool operator==(const PlayerState&) const = default;
};

struct MatchState {
    std::uint32_t schema_version = kSchemaVersion;
    std::array<PlayerState, 2> players;
    std::uint8_t active_player = 0;
    std::uint64_t turn_number = 1;
    bool played_this_turn = false;
    unsigned terrain = 0;
    std::int8_t winner = -1;
    std::uint32_t rng_state = 0;
    std::uint64_t rng_calls = 0;

    bool operator==(const MatchState&) const = default;
};

inline constexpr unsigned kMaxOpponentRolls = 65536;
// Corrections found by comparing with the disc. A recorded duel keeps the
// number it was started with.
// 1: nobody attacks on the first turn; a monster on the field that only
//    receives equipment keeps its star and its battle position.
// 2: the computer looks at every card behind its monsters once per turn.
//    From its hand it may cast a winning damage card, a terrain that suits
//    it or the feather duster, but no other answer in its first turns.
//    The glow of a stronger guardian star draws random numbers, too.
// 3: a monster that the computer puts over its own on a full field lies
//    face up. It is asked for as a set card, but turned on the way.
inline constexpr unsigned kDuelRules = 3;

struct MatchConfig {
    std::uint32_t schema_version = kSchemaVersion;
    std::string ruleset_id;
    std::uint32_t seed = 0x55555555U;
    std::array<std::vector<std::string>, 2> starting_decks;
    unsigned terrain = 0;
    unsigned opponent_rolls = 0; // Between shuffles. Zero for fixed decks and legacy replays.
    bool typed_removal = true; // Pre-0.12.31 retail replays keep the case-sensitive tag check.
    unsigned rules = kDuelRules; // Retail duels recorded before 0.12.57 have none of these corrections.
    std::array<std::int32_t,2> life_points{}; // Two-player rules. Zero keeps the ruleset's value.
};

struct ActionResult {
    bool accepted = false;
    std::optional<Error> error;
    std::vector<Event> events;
    std::string state_hash;
};

class Match {
public:
    [[nodiscard]] const MatchState& state() const noexcept { return state_; }
    [[nodiscard]] const ContentRegistry& battle_content() const noexcept { return content_; }
    [[nodiscard]] const MatchConfig& config() const noexcept { return config_; }
    [[nodiscard]] std::vector<Action> legal_actions(bool include_chains = true) const;
    // The last step controls the animation. A retained monster and a
    // successful recipe are distinct even if their IDs happen to match.
    struct ChainInfo {
        int equipment=0;
        int equips=0;
        int reversible=0;
        bool recipe=false;
        bool retained=false;
        bool equipped=false;
        bool kept=false; // Still the very card that lay on the field.
        bool missed=false; // A card did not fit: the guardian star is chosen anew.
    };
    [[nodiscard]] const CardDefinition* chain_result(std::int32_t order, std::int32_t field = -1,
                                                    int* fusions = nullptr, ChainInfo* info = nullptr) const;
    // An equip card used on a monster of its owner is a combination too:
    // it may change the monster, and one that does not fit is lost.
    [[nodiscard]] const CardDefinition* equip_result(const Action& action, ChainInfo* info = nullptr) const;
    // Predict the resolved card before choosing its guardian. The occupied
    // slot can change or break the CPU's otherwise valid hand recipe.
    [[nodiscard]] const CardDefinition* stock_chain_result(const Action& action) const;
    [[nodiscard]] const CardDefinition* ritual_result(std::string_view id,
        std::array<std::size_t,3>* materials=nullptr, int exclude=-1) const;
    [[nodiscard]] ActionResult apply_action(const Action& action);
    // Only for showing it: puts the undrawn cards this computer action takes
    // into the hand and returns the move a player would make with them.
    // Other actions come back unchanged.
    Action exchange(const Action& action);
    [[nodiscard]] std::string state_hash() const;

private:
    ContentRegistry content_;
    MatchConfig config_;
    RulesetDefinition rules_;
    MatchState state_;
    // Derived from draws and removals, rebuilt by replay. Disambiguates
    // duplicate materials when an opponent exchanges a card with stock.
    std::vector<std::size_t> cpu_hand_indices_;
    void remove_hand_card(std::uint8_t player, std::size_t index);
    struct StockPlan {
        const CardDefinition* result=nullptr;
        std::vector<unsigned> path;
        unsigned used=0;
        int fusions=0;
        bool set=false;
    };
    [[nodiscard]] StockPlan stock_plan(const Action& action) const;
    int take_stock(StockPlan& plan); // Returns the hand slots in playing order, one digit each.
    void swap_stock(std::size_t slot, std::size_t index);
    ActionResult apply_stock_chain(const Action& action);

    bool change_terrain(unsigned terrain);
    // Lay one more card on the current one. False if nothing can follow.
    bool combine(const CardDefinition*& current, const CardDefinition* next, ChainInfo& step, int* fusions) const;
    void resolve_magic(const Action& action, ActionResult& result);
    void resolve_effect(const Action& action, const std::string& id, ActionResult& result);
    bool trigger_trap(std::uint8_t owner,unsigned effect,ActionResult& result,int attack=0);
    void draw_to(std::uint8_t player, std::size_t target_hand_size, std::vector<Event>* events);
    void finish_if_life_depleted(std::vector<Event>& events);

    friend Result<Match> create_match(const ContentRegistry&, const MatchConfig&);
};

[[nodiscard]] Result<Match> create_match(const ContentRegistry& content, const MatchConfig& config);
[[nodiscard]] std::vector<Action> legal_actions(const Match& match);
[[nodiscard]] ActionResult apply_action(Match& match, const Action& action);
[[nodiscard]] std::string state_hash(const Match& match);

struct StateCheckpoint {
    std::size_t action_count = 0;
    std::string state_hash;

    bool operator==(const StateCheckpoint&) const = default;
};

struct ReplayLog {
    std::uint32_t schema_version = kSchemaVersion;
    std::string content_hash;
    std::vector<PackLock> pack_locks;
    std::string ruleset_id;
    std::uint32_t seed = 0;
    std::array<std::vector<std::string>, 2> starting_decks;
    std::vector<Action> actions;
    std::vector<StateCheckpoint> checkpoints;
    unsigned terrain = 0;
    unsigned opponent_rolls = 0;
    bool typed_removal = false;
    unsigned rules = 0;
    std::array<std::int32_t,2> life_points{};

    bool operator==(const ReplayLog&) const = default;
};

struct ReplayVerification {
    bool valid = false;
    std::size_t verified_actions = 0;
    std::vector<Error> errors;
    std::optional<MatchState> final_state;
};

[[nodiscard]] ReplayLog begin_replay(const ContentRegistry& content, const Match& match);
[[nodiscard]] ActionResult apply_and_record(Match& match, const Action& action, ReplayLog& replay);
[[nodiscard]] ReplayVerification verify_replay(const ContentRegistry& content, const ReplayLog& replay);

// Native retail-cache support. This loader consumes the private cache created
// from the user's own disc. It never reads a BIOS and it never starts an
// emulator. native_content.json (fm.native-content.v1) is preferred; the
// versioned split catalog/*.json files remain a compatibility fallback.
inline constexpr std::string_view kSupportedRetailBinSha256 =
    "6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c";
inline constexpr std::string_view kSupportedRetailPayloadSha256 =
    "189ac80f314998beebda402838476fa02806be6b88b7d50cf124bb7454380808";

struct RetailCardInfo {
    std::string id;
    std::uint32_t retail_id = 0;
    std::string name;
    std::string description;
    CardKind kind = CardKind::Monster;
    std::string retail_type;
    std::int32_t attack = 0;
    std::int32_t defense = 0;
    std::uint32_t level = 0;
    std::string attribute;
    GuardianStar guardian_primary = GuardianStar::None;
    GuardianStar guardian_secondary = GuardianStar::None;
    std::string password;
    std::uint32_t starchip_cost = 0;
    std::string thumbnail_path;
    std::string full_art_path;

    bool operator==(const RetailCardInfo&) const = default;
};

struct RetailDropPools {
    std::vector<std::uint32_t> sa_pow;
    std::vector<std::uint32_t> bcd_pow;
    std::vector<std::uint32_t> sa_tec;

    bool operator==(const RetailDropPools&) const = default;
};

struct RetailDuelistInfo {
    std::string id;
    std::uint32_t retail_id = 0;
    std::string name;
    std::uint32_t ai_level = 0;
    std::vector<std::uint32_t> deck_weights;
    RetailDropPools drop_pools;

    bool operator==(const RetailDuelistInfo&) const = default;
};

// Derived from the verified local hand and field scripts. These are
// data-only strategy parameters, not executable game code.
struct RetailStrategy {
    struct Branch {
        std::array<int,2> chances{};
        std::array<int,3> destinations{};
    };
    struct Profile {
        int opening_window = 5;
        int low_life = 0;
        int reserve = 0;
        int search_depth = 0;
        int response_depth = 0;
        bool sees_set = false;
        int back_row_caution = 0;
        int blind_attack_chance = 0;
        std::array<Branch,2> branches{};
    };
    std::array<Profile,39> profiles{};
    std::vector<std::uint32_t> blockers;
    std::vector<std::uint32_t> hold_attack;
    struct FieldChoice {
        int source = -1;
        int target = -1; // -1 on a direct attack or a hold
        bool strike = false;
        bool defend = false;
    };
    // Includes the summoned guardian only when all three materials exist.
    // `spent` marks cards that were turned down before; `looked` receives the
    // slot of the card this call decided about, or -1.
    [[nodiscard]] std::optional<Action> choose_magic(const Profile& profile, const RetailCache& cache,
        const ContentRegistry& data, const MatchState& state, PsxRng& rng,
        bool terrain_stats = true, unsigned spent = 0, int* looked = nullptr) const;
    [[nodiscard]] FieldChoice choose_field(const Profile& profile, const RetailCache& cache,
        const ContentRegistry& data, const MatchState& state, PsxRng& rng,
        unsigned held = 0) const;
};

struct DuelMetrics {
    int turns = 0, attack_wins = 0, defense_wins = 0, sets = 0, spells = 0, traps = 0;
    int draws = 0, lp = 0, fusions = 0, equips = 0;
    int destroyed = 0, defense_losses = 0, combos = 0;
};

struct DuelGrading {
    struct Band { int limit, points; };
    std::array<std::array<Band,5>,10> rows{};
    [[nodiscard]] int score(const DuelMetrics& play, bool deck_out) const;
    [[nodiscard]] static std::string rank(int score);
};

struct RetailCacheLoadOptions {
    bool require_supported_disc = true;
    bool require_exact_retail_counts = true;
    // Opt-in Studio duels and campaigns. The supplied JSON is parsed and hash-checked.
    std::string workshop_manifest;
};

struct StarterDeck {
    std::vector<std::string> cards;
    std::uint32_t final_state=0;
    std::uint64_t calls=0;
};

class RetailCache {
public:
    [[nodiscard]] const ContentRegistry& content() const noexcept { return content_; }
    [[nodiscard]] const std::vector<RetailCardInfo>& cards() const noexcept { return cards_; }
    [[nodiscard]] const std::vector<RetailDuelistInfo>& opponents() const noexcept { return opponents_; }
    [[nodiscard]] std::size_t fusion_count() const noexcept { return fusion_count_; }
    [[nodiscard]] const RetailCardInfo* card(std::string_view id) const noexcept;
    [[nodiscard]] const RetailDuelistInfo* opponent(std::string_view id) const noexcept;
    [[nodiscard]] const std::vector<RetailCardInfo>& workshop_cards() const noexcept { return workshop_cards_; }
    [[nodiscard]] const std::string& cache_directory() const noexcept { return cache_directory_; }
    [[nodiscard]] const std::string& profile() const noexcept { return profile_; }
    [[nodiscard]] const std::string& source_bin_sha256() const noexcept { return source_bin_sha256_; }
    [[nodiscard]] const std::string& payload_sha256() const noexcept { return payload_sha256_; }
    [[nodiscard]] bool used_normalized_contract() const noexcept { return used_normalized_contract_; }
    [[nodiscard]] unsigned campaign_terrain(std::string_view id) const noexcept;
    [[nodiscard]] std::optional<StarterDeck> starter_deck(std::uint32_t seed) const;
    [[nodiscard]] const RetailStrategy* strategy() const noexcept { return strategy_ ? &*strategy_ : nullptr; }
    [[nodiscard]] const DuelGrading* grading() const noexcept { return grading_ ? &*grading_ : nullptr; }

private:
    ContentRegistry content_;
    std::vector<RetailCardInfo> cards_;
    std::vector<RetailCardInfo> workshop_cards_;
    std::array<std::vector<std::uint16_t>,7> starter_pools_;
    std::optional<RetailStrategy> strategy_;
    std::optional<DuelGrading> grading_;
    std::array<unsigned,39> campaign_terrain_{};
    std::vector<RetailDuelistInfo> opponents_;
    std::string cache_directory_;
    std::string profile_;
    std::string source_bin_sha256_;
    std::string payload_sha256_;
    std::size_t fusion_count_ = 0;
    bool used_normalized_contract_ = false;

    friend Result<RetailCache> load_retail_cache(std::string_view, const RetailCacheLoadOptions&);
};

[[nodiscard]] Result<RetailCache> load_retail_cache(
    std::string_view cache_directory,
    const RetailCacheLoadOptions& options = {});

// Generates a deterministic 40-card native-playable deck from a retail
// duelist's 722-entry weight table. Until native spell/trap resolution lands,
// the vertical slice renormalizes over monster entries only.
[[nodiscard]] Result<std::vector<std::string>> generate_retail_weighted_deck(
    const RetailCache& cache,
    std::string_view duelist_id,
    std::uint32_t seed);

// Cards a won duel can bring in: chosen once, when a save begins.
inline constexpr unsigned kMaximumDrops = 15;

struct RetailFreeDuelResult {
    std::int8_t winner = -1;
    std::string rank;
    std::string reward_card_id;
    std::string reward_name;
    std::uint64_t turns = 0;
    std::size_t recorded_actions = 0;
    // Every card won, with repeats, when the duel had a drop count. The
    // first one is also reward_card_id. Empty with the original award.
    std::vector<std::string> spoils;

    bool operator==(const RetailFreeDuelResult&) const = default;
    // Every card won under either rule.
    [[nodiscard]] std::vector<std::string> prizes() const;
    [[nodiscard]] int star_chips() const;
    // Retail wins only. Returns the one-based card number, or zero for
    // no prize. Pass the state immediately BEFORE the result draw.
    [[nodiscard]] std::size_t draw_prize(const RetailDropPools& pools, PsxRng& rng) const;
    // The port's rule: how the duel was won does not matter. One draw picks
    // one of the duelist's three tables, the next picks a card from it.
    [[nodiscard]] static std::size_t draw_spoil(const RetailDropPools& pools, PsxRng& rng);
};

inline constexpr std::uint32_t kVersusSessionVersion = 5;
inline constexpr std::int32_t kVersusLifePoints = 8000;

struct RetailFreeDuelSession {
    std::uint32_t schema_version = kSchemaVersion;
    std::string source_bin_sha256;
    std::string payload_sha256;
    std::string opponent_id;
    std::string player_template_id;
    std::uint32_t seed = 0;
    ReplayLog replay;
    std::optional<Match> match;
    std::size_t player_actions = 0;
    std::size_t opponent_actions = 0;
    std::size_t player_attacks = 0;
    std::size_t player_monsters_destroyed = 0;
    // Rebuilt from events when loading a save, never trusted from disk.
    std::array<DuelMetrics,2> metrics{};
    // Session v3: initial deal, script decisions, card-view effects and prize.
    // Reconstructed from the verified action log, never loaded as a seed.
    PsxRng duel_rng{};
    // Cards for a win, 1 to kMaximumDrops. 0 is the original award: one card
    // from the table that belongs to the rank. Older saves keep that rule.
    unsigned drops = 0;
    std::optional<RetailFreeDuelResult> result;
    // Two people on one screen: nothing here is decided by the computer.
    [[nodiscard]] bool versus() const { return schema_version==kVersusSessionVersion; }
};

// A card the computer considered and left alone. The table shows its cursor
// stopping there. This is never saved.
struct OpponentLook {
    enum class Reason : std::uint8_t { Refused, HoldsAttack, AlreadyDefending };
    bool back_row = false;
    unsigned slot = 0;
    Reason reason = Reason::Refused;
};

struct RetailFreeDuelStep {
    bool accepted = false;
    std::optional<Error> error;
    std::vector<Event> events;
    std::vector<Action> opponent_actions;
    std::vector<std::vector<OpponentLook>> opponent_looks; // Before each of these actions.
    std::string state_hash;
    std::optional<RetailFreeDuelResult> result;
};

[[nodiscard]] Result<RetailFreeDuelSession> create_retail_free_duel(
    const RetailCache& cache,
    std::string_view opponent_id,
    std::uint32_t seed,
    std::string_view player_template_id = "retail:duelist:39");
[[nodiscard]] Result<RetailFreeDuelSession> create_retail_free_duel_with_deck(
    const RetailCache& cache,
    std::string_view opponent_id,
    std::uint32_t seed,
    const std::vector<std::string>& player_deck,
    std::string_view player_deck_source_id = "campaign:new-game-deck");
// Main menu, 2P DUEL. Both decks come from saves and both sides are played
// by people. The rules page allows 1 to 8000 life points for each player.
[[nodiscard]] Result<RetailFreeDuelSession> create_versus_duel(
    const RetailCache& cache,
    std::uint32_t seed,
    const std::array<std::vector<std::string>,2>& decks,
    const std::array<std::int32_t,2>& life_points);
[[nodiscard]] std::vector<Action> retail_player_legal_actions(const RetailFreeDuelSession& session);
[[nodiscard]] std::string retail_action_id(const Action& action);
[[nodiscard]] Result<Action> parse_retail_action_id(
    const RetailFreeDuelSession& session,
    std::string_view action_id);
[[nodiscard]] Action choose_retail_deterministic_action(
    const RetailCache& cache,
    const RetailFreeDuelSession& session,
    std::uint8_t actor);
[[nodiscard]] RetailFreeDuelStep apply_retail_player_action(
    const RetailCache& cache,
    RetailFreeDuelSession& session,
    const Action& action);
[[nodiscard]] Status autoplay_retail_free_duel(
    const RetailCache& cache,
    RetailFreeDuelSession& session,
    std::size_t maximum_actions = 4096);

// Deterministic native save. The embedded ReplayLog is sufficient to rebuild
// the match and is verified against its state checkpoints while loading.
[[nodiscard]] std::string serialize_retail_free_duel(const RetailFreeDuelSession& session);
[[nodiscard]] Result<RetailFreeDuelSession> deserialize_retail_free_duel(
    const RetailCache& cache,
    std::string_view bytes);
[[nodiscard]] ReplayVerification verify_retail_free_duel_replay(
    const RetailCache& cache,
    const RetailFreeDuelSession& session);

enum class CampaignNodeKind : std::uint8_t {
    Story,
    Duel,
    Complete,
};

enum class CampaignSourceStatus : std::uint8_t {
    Provisional,
    Traced,
    RetailVerified,
};

enum class CampaignConditionKind : std::uint8_t {
    NodeCompleted,
    TotalWinsAtLeast,
    RewardOwned,
    FlagAtLeast,
};

struct CampaignUnlockCondition {
    CampaignConditionKind kind = CampaignConditionKind::NodeCompleted;
    std::string reference_id;
    std::int64_t value = 0;

    bool operator==(const CampaignUnlockCondition&) const = default;
};

struct CampaignNodeDefinition {
    std::uint32_t schema_version = kSchemaVersion;
    std::string id;
    std::string title;
    std::string location;
    // Presentation metadata only. Retail dialogue must not be invented here.
    std::string summary;
    CampaignNodeKind kind = CampaignNodeKind::Story;
    CampaignSourceStatus source_status = CampaignSourceStatus::Provisional;
    std::string provenance;
    std::size_t chapter = 0;
    std::size_t index = 0;
    std::string opponent_id;
    std::vector<std::string> next_node_ids;
    std::vector<CampaignUnlockCondition> unlock_conditions;

    bool operator==(const CampaignNodeDefinition&) const = default;
};

// Evidence is attached to the transition itself. A verified target node must
// never implicitly promote an untraced edge that reaches it.
struct CampaignEdgeEvidence {
    std::uint32_t schema_version = kSchemaVersion;
    std::string id;
    std::string from_node_id;
    std::string to_node_id;
    CampaignSourceStatus source_status = CampaignSourceStatus::Provisional;
    std::string provenance;

    bool operator==(const CampaignEdgeEvidence&) const = default;
};

struct CampaignDefinition {
    std::uint32_t schema_version = kSchemaVersion;
    std::string id;
    std::string name;
    std::string initial_node_id;
    CampaignSourceStatus source_status = CampaignSourceStatus::Provisional;
    std::string provenance;
    std::vector<CampaignNodeDefinition> nodes;
    std::vector<CampaignEdgeEvidence> edge_evidence;

    bool operator==(const CampaignDefinition&) const = default;
};

enum class CampaignPhase : std::uint8_t {
    Story,
    Duel,
    Reward,
    Complete,
    Failed,
};

struct CampaignProgress {
    std::uint32_t schema_version = kSchemaVersion;
    std::string profile_name;
    std::string campaign_id;
    std::string campaign_hash;
    std::string source_bin_sha256;
    std::string payload_sha256;
    std::string content_hash;
    std::uint32_t seed = 0;
    // This seed drives the native scaffold only. It is not asserted to be the
    // retail boot/new-game seed until captured traces prove that relationship.
    std::string seed_provenance;
    std::vector<std::string> starting_deck;
    std::string starting_deck_source_status;
    std::string starting_deck_provenance;
    // Empty on legacy saves: use starting_deck. Rewards stay an immutable
    // acquisition log even when a copy moves into the active deck.
    std::vector<std::string> equipped_deck;
    std::vector<std::string> purchases; // one per retail password, separate from battle spoils
    // Trades with another save. Owned cards are the starting deck, rewards,
    // purchases and received cards, without the cards given away.
    std::vector<std::string> received;
    std::vector<std::string> given;
    CampaignPhase phase = CampaignPhase::Story;
    std::uint64_t revision = 0;
    std::string current_node_id;
    std::size_t completed_duels = 0;
    std::vector<std::string> completed_node_ids;
    std::vector<std::string> rewards;
    std::map<std::string, std::int64_t, std::less<>> flags;
    std::map<std::string, std::size_t, std::less<>> duel_attempts;
    std::optional<RetailFreeDuelResult> last_duel_result;
    std::optional<RetailFreeDuelSession> active_duel;
    // Independent rematch: never displaces the story node or its result.
    std::optional<RetailFreeDuelSession> rematch;
};

struct CampaignCreateOptions {
    std::string profile_name;
    std::uint32_t seed = 0;
    // Optional future importer-provided New Game deck. Empty selects the
    // clearly labeled provisional weighted-template fallback.
    std::vector<std::string> new_game_deck;
    std::string new_game_deck_source_status;
    std::string new_game_deck_provenance;
    // Cards for each win, 1 to kMaximumDrops. 0 keeps the original award.
    unsigned drops = 0;
};

struct CampaignChoice {
    std::string id;
    std::string label;
    CampaignNodeKind kind = CampaignNodeKind::Story;
    std::string edge_id;
    std::string target_node_id;
    std::string opponent_id;
    CampaignSourceStatus source_status = CampaignSourceStatus::Provisional;
    std::string provenance;
    bool unlocked = false;
    std::vector<Error> blocked_reasons;
};

struct CampaignTransition {
    std::string edge_id;
    std::string from_node_id;
    std::string to_node_id;
    CampaignPhase from_phase = CampaignPhase::Story;
    CampaignPhase to_phase = CampaignPhase::Story;
    CampaignSourceStatus source_status = CampaignSourceStatus::Provisional;
    std::string provenance;
    std::string reward_card_id;
    bool campaign_complete = false;
};

struct CampaignActionResult {
    bool accepted = false;
    std::optional<Error> error;
    std::vector<Event> events;
    std::vector<Action> opponent_actions;
    std::vector<std::vector<OpponentLook>> opponent_looks;
    std::optional<CampaignTransition> transition;
};

[[nodiscard]] CampaignDefinition make_provisional_native_campaign(const RetailCache& cache);
[[nodiscard]] CampaignDefinition make_opening_campaign();
[[nodiscard]] CampaignDefinition make_story_campaign(const RetailCache& cache);
[[nodiscard]] std::string compute_campaign_hash(const CampaignDefinition& definition);
[[nodiscard]] Status validate_campaign_definition(
    const RetailCache& cache,
    const CampaignDefinition& definition);
[[nodiscard]] const CampaignNodeDefinition* campaign_node(
    const CampaignDefinition& definition,
    std::string_view node_id) noexcept;
[[nodiscard]] const CampaignNodeDefinition* current_campaign_node(
    const CampaignDefinition& definition,
    const CampaignProgress& progress) noexcept;
[[nodiscard]] Result<CampaignProgress> create_campaign(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    std::string profile_name,
    std::uint32_t seed);
[[nodiscard]] Result<CampaignProgress> create_campaign(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    CampaignCreateOptions options);
// Cards for each win in this save, or 0 for the original award.
[[nodiscard]] unsigned campaign_drops(const CampaignProgress& progress);
// Saves from before the choice existed continue with one card for each win.
void adopt_campaign_drops(CampaignProgress& progress);
[[nodiscard]] bool campaign_shrines_open(const CampaignProgress& progress);
[[nodiscard]] int campaign_conversation(const CampaignProgress& progress);
[[nodiscard]] std::vector<CampaignChoice> available_campaign_choices(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    const CampaignProgress& progress);
[[nodiscard]] Result<CampaignTransition> choose_campaign_choice(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    CampaignProgress& progress,
    std::string_view choice_id);
// Validate the inventory and start the selected duel atomically, including
// when the previous checkpoint still owns a resolved match.
[[nodiscard]] Result<CampaignTransition> prepare_campaign_duel(
    const RetailCache& cache, const CampaignDefinition& definition,
    CampaignProgress& progress, std::string_view choice_id,
    const std::vector<std::string>& deck);
[[nodiscard]] CampaignActionResult apply_campaign_action(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    CampaignProgress& progress,
    std::string_view action_id);
[[nodiscard]] Status autoplay_campaign(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    CampaignProgress& progress,
    std::size_t maximum_steps = 8192);
[[nodiscard]] Status equip_campaign_deck(const RetailCache& cache, CampaignProgress& progress,
                                         const std::vector<std::string>& deck);
[[nodiscard]] std::vector<std::string> unlocked_opponents(const CampaignDefinition& definition,
                                                          const CampaignProgress& progress);
[[nodiscard]] Status start_rematch(const RetailCache& cache, const CampaignDefinition& definition,
                                    CampaignProgress& progress, std::string_view opponent);
[[nodiscard]] RetailFreeDuelStep play_rematch(const RetailCache& cache, CampaignProgress& progress,
                                              std::string_view action);
[[nodiscard]] Status leave_rematch(CampaignProgress& progress);
[[nodiscard]] Status exchange_password(const RetailCache& cache, CampaignProgress& progress,
                                       std::string_view password);
// Every owned copy, in the order it was obtained.
[[nodiscard]] std::vector<std::string> campaign_inventory(const CampaignProgress& progress);
// Tells two saves apart, like the retail duelist code. A copy keeps it.
[[nodiscard]] std::uint32_t duelist_code(const CampaignProgress& progress);
// Main menu, TRADE. Changes both saves or neither of them.
inline constexpr std::size_t kTradeLimit = 10;
inline constexpr std::size_t kChestLimit = 250;
[[nodiscard]] Status trade_campaign_cards(const RetailCache& cache, CampaignProgress& first, CampaignProgress& second,
                                          const std::array<std::vector<std::string>,2>& offers);
[[nodiscard]] std::string serialize_campaign(const CampaignProgress& progress);
[[nodiscard]] Result<CampaignProgress> deserialize_campaign(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    std::string_view bytes);

enum class DraftStage : std::uint8_t {
    Drafting,
    ReadyForEncounter,
    AwaitingReward,
    Complete,
    Failed,
};

struct DraftProgress {
    std::uint32_t schema_version = kSchemaVersion;
    std::string mode_id;
    std::uint32_t seed = 0;
    std::uint32_t rng_state = 0;
    std::uint64_t rng_calls = 0;
    DraftStage stage = DraftStage::Drafting;
    std::size_t current_pack = 0;
    std::size_t encounter_index = 0;
    std::uint32_t current_match_seed = 0;
    std::vector<std::string> deck;
    std::vector<std::string> current_offer;
    std::vector<std::string> reward_offer;

    bool operator==(const DraftProgress&) const = default;
};

struct SaveProfile {
    std::uint32_t schema_version = kSchemaVersion;
    std::string profile_id;
    std::string content_hash;
    std::vector<PackLock> pack_locks;
    bool retail_compatible = false;
    std::string active_mode_id;
    std::vector<std::string> native_deck;
    std::optional<DraftProgress> draft;

    bool operator==(const SaveProfile&) const = default;
};

[[nodiscard]] Result<DraftProgress> create_draft_gauntlet(
    const ContentRegistry& content,
    std::string_view mode_id,
    std::uint32_t seed);
[[nodiscard]] Status choose_draft_cards(
    const ContentRegistry& content,
    DraftProgress& draft,
    const std::vector<std::size_t>& offer_indices);
[[nodiscard]] Result<MatchConfig> draft_match_config(
    const ContentRegistry& content,
    const DraftProgress& draft);
[[nodiscard]] Status finish_draft_encounter(
    const ContentRegistry& content,
    DraftProgress& draft,
    bool player_won);
[[nodiscard]] Status choose_draft_reward(
    const ContentRegistry& content,
    DraftProgress& draft,
    std::size_t reward_index,
    std::size_t replace_deck_index);

[[nodiscard]] SaveProfile save_draft(
    std::string profile_id,
    const ContentRegistry& content,
    const DraftProgress& draft);
[[nodiscard]] Result<DraftProgress> resume_draft(
    const ContentRegistry& content,
    const SaveProfile& save);

// Versioned, deterministic text wire formats. These functions never write files.
[[nodiscard]] std::string serialize_save(const SaveProfile& save);
[[nodiscard]] Result<SaveProfile> deserialize_save(std::string_view bytes);
[[nodiscard]] std::string serialize_replay(const ReplayLog& replay);
[[nodiscard]] Result<ReplayLog> deserialize_replay(std::string_view bytes);

// Original, redistributable example content. It contains no retail game data.
[[nodiscard]] ContentPack make_original_sample_pack();

}  // namespace fmcore
