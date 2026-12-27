#include "fmcore/fmcore.hpp"

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iterator>
#include <limits>
#include <map>
#include <optional>
#include <set>
#include <sstream>
#include <string>
#include <string_view>
#include <utility>

namespace fmcore {
namespace {

constexpr std::size_t kMaximumCampaignItems = 1'000'000U;
constexpr std::string_view kProvisionalProvenance =
    "Engineering scaffold only; retail story sequence and dialogue are not asserted.";
constexpr std::string_view kRetryProvenance =
    "Native retry control flow; retail retry presentation and state behavior are not asserted.";
constexpr std::string_view kDuelResolutionProvenance =
    "Native duel-result control flow; retail post-duel story behavior is not asserted.";

void add_error(std::vector<Error>& errors, std::string code, std::string message) {
    errors.push_back({std::move(code), std::move(message)});
}

class CampaignHasher {
public:
    void add(std::string_view value) noexcept {
        number(value.size());
        for (const char raw : value) {
            hash_ ^= static_cast<unsigned char>(raw);
            hash_ *= 1099511628211ULL;
        }
    }

    template <typename T>
    void number(T value) noexcept {
        auto bits = static_cast<std::uint64_t>(value);
        for (std::size_t index = 0; index < sizeof(bits); ++index) {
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

    [[nodiscard]] std::uint32_t low32() const noexcept {
        return static_cast<std::uint32_t>(hash_ & 0xffffffffU);
    }

private:
    std::uint64_t hash_ = 14695981039346656037ULL;
};

CampaignPhase phase_for_node(const CampaignNodeDefinition& node) {
    switch (node.kind) {
    case CampaignNodeKind::Story: return CampaignPhase::Story;
    case CampaignNodeKind::Duel: return CampaignPhase::Duel;
    case CampaignNodeKind::Complete: return CampaignPhase::Complete;
    }
    return CampaignPhase::Story;
}

bool contains(const std::vector<std::string>& values, std::string_view value) {
    return std::find(values.begin(), values.end(), value) != values.end();
}

const CampaignEdgeEvidence* find_edge_evidence(
    const CampaignDefinition& definition,
    std::string_view from_node_id,
    std::string_view to_node_id) noexcept {
    const auto found = std::find_if(definition.edge_evidence.begin(), definition.edge_evidence.end(), [&](const auto& edge) {
        return edge.from_node_id == from_node_id && edge.to_node_id == to_node_id;
    });
    return found == definition.edge_evidence.end() ? nullptr : &*found;
}

Status conditions_met(
    const RetailCache& cache,
    const CampaignProgress& progress,
    const CampaignNodeDefinition& target,
    bool assume_current_complete) {
    Status status;
    for (const auto& condition : target.unlock_conditions) {
        bool satisfied = false;
        switch (condition.kind) {
        case CampaignConditionKind::NodeCompleted:
            satisfied = contains(progress.completed_node_ids, condition.reference_id) ||
                (assume_current_complete && condition.reference_id == progress.current_node_id);
            break;
        case CampaignConditionKind::TotalWinsAtLeast:
            satisfied = progress.completed_duels >= static_cast<std::size_t>(std::max<std::int64_t>(0, condition.value));
            break;
        case CampaignConditionKind::RewardOwned:
            satisfied = contains(progress.rewards, condition.reference_id);
            break;
        case CampaignConditionKind::FlagAtLeast: {
            const auto found = progress.flags.find(condition.reference_id);
            satisfied = found != progress.flags.end() && found->second >= condition.value;
            break;
        }
        }
        if (!satisfied) {
            add_error(
                status.errors,
                "campaign_condition_locked",
                "Campaign node '" + target.id + "' has an unmet data-driven unlock condition");
        }
    }
    static_cast<void>(cache);
    return status;
}

std::uint32_t duel_seed(const CampaignProgress& progress, const CampaignNodeDefinition& node, std::size_t attempt) {
    CampaignHasher hash;
    hash.add("fmcore-campaign-duel-seed-v1");
    hash.number(progress.seed);
    // Evidence/provenance participates in the campaign compatibility lock but
    // must not perturb gameplay RNG when a traced edge is promoted without a
    // rules change. Stable gameplay identity comes from the campaign/node IDs.
    hash.add(progress.campaign_id);
    hash.add(node.id);
    hash.number(attempt);
    return hash.low32();
}

std::string default_player_template(const RetailCache& cache) {
    if (cache.opponent("retail:duelist:39")) return "retail:duelist:39";
    if (!cache.opponents().empty()) return cache.opponents().back().id;
    return {};
}

Result<RetailFreeDuelSession> create_node_duel(
    const RetailCache& cache,
    CampaignProgress& progress,
    const CampaignNodeDefinition& node) {
    const auto attempt = ++progress.duel_attempts[node.id];
    const auto rules=[&](Result<RetailFreeDuelSession> duel) {
        if (duel) duel.value->drops=campaign_drops(progress);
        return duel;
    };
    if (progress.campaign_id == "native:story-v2" && progress.flags.contains("loaner")) {
        const auto deck = generate_retail_weighted_deck(cache,node.opponent_id,
            duel_seed(progress,node,attempt) ^ 0x4c4f414eU);
        if (!deck) return {std::nullopt,deck.errors};
        return rules(create_retail_free_duel_with_deck(cache,node.opponent_id,
            duel_seed(progress,node,attempt),*deck.value,"campaign:loaner"));
    }
    return rules(create_retail_free_duel_with_deck(
        cache,
        node.opponent_id,
        duel_seed(progress, node, attempt),
        progress.equipped_deck.empty() ? progress.starting_deck : progress.equipped_deck,
        "campaign:new-game-deck"));
}

CampaignTransition resolve_completed_duel(
    const CampaignDefinition& definition,
    CampaignProgress& progress) {
    CampaignTransition transition;
    transition.from_node_id = progress.current_node_id;
    transition.to_node_id = progress.current_node_id;
    transition.from_phase = CampaignPhase::Duel;
    transition.edge_id = "system:campaign-duel-resolution-v1";
    transition.source_status = CampaignSourceStatus::Provisional;
    transition.provenance = std::string(kDuelResolutionProvenance);
    if (!progress.active_duel || !progress.active_duel->result) return transition;
    progress.last_duel_result = progress.active_duel->result;
    const auto& result = *progress.active_duel->result;
    transition.reward_card_id = result.reward_card_id;
    if (result.winner == 0) {
        if (!contains(progress.completed_node_ids, progress.current_node_id)) {
            progress.completed_node_ids.push_back(progress.current_node_id);
            ++progress.completed_duels;
        }
        for (auto& id : result.prizes()) progress.rewards.push_back(std::move(id));
        if (progress.active_duel->schema_version>=2) progress.flags["star_chips"]+=result.star_chips();
        // The first FB 80 menu after a victory precedes the three
        // corridor turns. Old checkpoints without this flag retain their
        // original position. Flags 69..6c saturate after four victories.
        if (progress.current_node_id=="native:story-v2:match31") {
            auto& wins=progress.flags["maze_wins"];
            if (wins<5) ++wins;
            progress.flags["junction"]=-1;
        }
        progress.phase = CampaignPhase::Reward;
        transition.to_phase = CampaignPhase::Reward;
    } else {
        progress.phase = CampaignPhase::Failed;
        transition.to_phase = CampaignPhase::Failed;
    }
    ++progress.revision;
    static_cast<void>(definition);
    return transition;
}

std::string hex_encode(std::string_view value) {
    if (value.empty()) return "-";
    constexpr char digits[] = "0123456789abcdef";
    std::string output;
    output.reserve(value.size() * 2U);
    for (const char raw : value) {
        const auto byte = static_cast<unsigned char>(raw);
        output.push_back(digits[byte >> 4U]);
        output.push_back(digits[byte & 0x0fU]);
    }
    return output;
}

std::optional<std::string> hex_decode(std::string_view value) {
    if (value == "-") return std::string{};
    if ((value.size() % 2U) != 0U || value.size() > 128U * 1024U * 1024U) return std::nullopt;
    const auto nibble = [](char ch) -> int {
        if (ch >= '0' && ch <= '9') return ch - '0';
        if (ch >= 'a' && ch <= 'f') return ch - 'a' + 10;
        if (ch >= 'A' && ch <= 'F') return ch - 'A' + 10;
        return -1;
    };
    std::string output;
    output.reserve(value.size() / 2U);
    for (std::size_t index = 0; index < value.size(); index += 2U) {
        const auto high = nibble(value[index]);
        const auto low = nibble(value[index + 1U]);
        if (high < 0 || low < 0) return std::nullopt;
        output.push_back(static_cast<char>((high << 4) | low));
    }
    return output;
}

class Reader {
public:
    explicit Reader(std::string_view bytes) : input_(std::string(bytes)) {}

    bool label(std::string_view expected) {
        return static_cast<bool>(input_ >> last_label_) && last_label_ == expected;
    }
    bool last_label_is(std::string_view expected) const { return last_label_ == expected; }

    template <typename T>
    bool number(T& output) { return static_cast<bool>(input_ >> output); }

    bool text(std::string& output) {
        std::string encoded;
        if (!(input_ >> encoded)) return false;
        auto decoded = hex_decode(encoded);
        if (!decoded) return false;
        output = std::move(*decoded);
        return true;
    }

    bool count(std::size_t& output) {
        return number(output) && output <= kMaximumCampaignItems;
    }

    bool finished() {
        std::string extra;
        return !(input_ >> extra);
    }

private:
    std::istringstream input_;
    std::string last_label_;
};

void write_strings(std::ostringstream& out, std::string_view label, const std::vector<std::string>& values) {
    out << label << ' ' << values.size();
    for (const auto& value : values) out << ' ' << hex_encode(value);
    out << '\n';
}

bool read_strings(Reader& reader, std::string_view label, std::vector<std::string>& values) {
    std::size_t count = 0;
    if (!reader.label(label) || !reader.count(count)) return false;
    values.clear();
    values.reserve(count);
    for (std::size_t index = 0; index < count; ++index) {
        std::string value;
        if (!reader.text(value)) return false;
        values.push_back(std::move(value));
    }
    return true;
}

template <typename T>
Result<T> save_error(std::string message) {
    Result<T> result;
    add_error(result.errors, "invalid_campaign_save", std::move(message));
    return result;
}

int high_mages(const CampaignProgress& progress) {
    int count = 0;
    for (int i = 22; i <= 30; i += 2) {
        if (contains(progress.completed_node_ids, "native:story-v2:match" + std::to_string(i))) ++count;
    }
    return count;
}

bool shrine_guard(const CampaignNodeDefinition& node) {
    for (int i = 21; i <= 29; i += 2) {
        if (node.id == "native:story-v2:match" + std::to_string(i)) return true;
    }
    return false;
}

// In the hidden Duel Ground the conversation cycles through five
// people. The existing campaign duel nodes are shared with chapter one.
constexpr const char* underground_duels[] = {"match19","match20","duel2","duel3"};
int underground_scene(const CampaignProgress& progress) {
    if (!progress.flags.contains("company")) return 0;
    const int who = static_cast<int>(progress.flags.at("company"));
    const int wins = high_mages(progress);
    if (who>5) return (wins ? 30 : 26)+(who-6);
    const auto seen = progress.flags.contains("greetings") ? progress.flags.at("greetings") : 0;
    const int group = who-1;
    if (wins==5) return 21+group;
    if (who<=2 && progress.flags.contains("rescued") && !(seen & (1<<(10+group)))) return 11+group;
    if (wins==4) return 16+group;
    if (wins && !(seen & (1<<(5+group)))) return 6+group;
    if (who>=3 && !(seen & (1<<group))) return 1+group;
    return 1+group+(who>=3 ? 10 : 0);
}

// Optional story subscenes of the shrine hub. Keeping these checkpoints
// local preserves the route and content locks of earlier story-v2 saves.
struct ValleyPath { int from; const char* id; const char* label; int to; };
constexpr ValleyPath valley_paths[] = {
    {1,"give-map","Give Map",2},{1,"leave","Leave this place",0},
    {2,"map","Look at Map",3},{2,"drawing","Look at Drawing",4},
    {4,"map","Look at Map",3},{4,"drawing","Look at Drawing",4},
    {3,"map","Look at Map",5},{3,"drawing","Look at Drawing",6},{3,"return","Return",7},
    {5,"map","Look at Map",5},{5,"drawing","Look at Drawing",6},{5,"return","Return",7},
    {6,"map","Look at Map",5},{6,"drawing","Look at Drawing",6},{6,"return","Return",7},
    {7,"leave","Return to shrines",0},
    // 1a8b49 checks 53 (opened), 51 (papyrus), 52 (met Sadin).
    // 1a8dd9/1a8ff6 set 50 (clue), independently of the guard duel.
    {8,"parents","Go to parents' tomb",9},{8,"ask-ruins","Go to Forbidden Ruins",10},{8,"leave","Leave this place",11},
    {9,"parents","Go to parents' tomb",9},{9,"ask-ruins","Go to Forbidden Ruins",10},{9,"leave","Leave this place",11},
    {10,"parents","Go to parents' tomb",9},{10,"ask-ruins","Go to Forbidden Ruins",10},{10,"leave","Leave this place",11},
    {11,"outside","Return",0},
    {12,"ask-ruins","Go to Forbidden Ruins",13},{12,"leave","Leave this place",14},
    {13,"ask-ruins","Go to Forbidden Ruins",13},{13,"leave","Leave this place",14},
    {14,"outside","Return",0},
    {15,"enter-ruins","Go to Forbidden Ruins",16},{15,"leave","Return",17},
    {16,"map","Look at Map",18},{16,"drawing","Look at Drawing",19},{16,"return","Return",20},
    {17,"outside","Return",0},
    {18,"map","Look at Map",18},{18,"drawing","Look at Drawing",19},{18,"return","Return",20},
    {19,"map","Look at Map",18},{19,"drawing","Look at Drawing",19},{19,"return","Return",20},
    {20,"outside","Return",0},
    // Flag 60 controls the first drawing. Flag 54 independently
    // determines whether the chamber menu can offer Return yet.
    {21,"map","Look at Map",3},{21,"drawing","Look at Drawing",21},
    {22,"map","Look at Map",5},{22,"drawing","Look at Drawing",6},{22,"return","Return",7},
};

}  // namespace

static CampaignDefinition build_story(const RetailCache* cache) {
    CampaignDefinition route;
    route.id = "native:egypt-opening-v1";
    route.name = "Egypt • Opening chapter";
    route.provenance = "USA script and opening trace. Map, win gates, retries, deck and reward flow are provisional.";
    if (cache) {
        route.id = "native:story-v2";
        route.name = "Egypt • Tournament • Return";
        route.provenance = "USA script and opponent catalog. Later routes, win gates, decks and retries are provisional.";
    }
    std::size_t chapter = 1;
    std::string location = "Egypt";
    const auto key = [&](const std::string& suffix) { return route.id + ":" + suffix; };
    route.initial_node_id = key("prologue");
    const auto add = [&](const std::string& id, const std::string& title,
                         const std::vector<std::string>& next, int opponent = 0, bool traced = false) {
        CampaignNodeDefinition node;
        node.id = key(id);
        node.title = title;
        node.chapter = chapter;
        node.index = route.nodes.size();
        node.location = location;
        node.provenance = route.provenance;
        node.summary = "Playable opening chapter; later chapters are not implemented.";
        if (cache) node.summary = "Native campaign route. Story and duel behavior are still being verified.";
        if (traced) node.source_status = CampaignSourceStatus::Traced;
        if (opponent) {
            node.kind = CampaignNodeKind::Duel;
            node.opponent_id = std::string("retail:duelist:") + (opponent < 10 ? "0" : "") + std::to_string(opponent);
        } else if (next.empty()) {
            node.kind = CampaignNodeKind::Complete;
            node.summary = "End of this build's opening route, not the end of the campaign.";
            if (cache) node.summary = "Final duel won. This completes the provisional native route.";
        }
        for (const auto& target : next) {
            node.next_node_ids.push_back(key(target));
            route.edge_evidence.push_back({kSchemaVersion, key(id + "-" + target), node.id, key(target),
                CampaignSourceStatus::Provisional, route.provenance});
        }
        route.nodes.push_back(std::move(node));
    };
    add("prologue", "Prologue", {"simon"}, 0, true);
    add("simon", "Simon Muran", {"escape","listen1"}, 0, true);
    add("listen1", "Simon Muran", {"escape","listen2"}, 0, true);
    add("listen2", "Simon Muran", {"escape","listen3"});
    add("listen3", "Simon Muran", {"escape","listen4"});
    add("listen4", "Simon Muran", {"chamber"}, 0, true);
    add("chamber", "Palace", {"invasion"}, 0, true);
    add("invasion", "The invasion", {"hall"}, 0, true);
    add("hall", "Palace Hall", {"power"}, 0, true);
    add("power", "Heishin", {"servant"}, 0, true);
    add("servant", "Palace", {"guards"}, 0, true);
    add("guards", "Seto", {"seto"}, 0, true);
    add("seto", "Seto", {"refuse","tell"}, 0, true);
    add("refuse", "Seto", {"puzzle"}, 0, true);
    add("tell", "Seto", {"puzzle"});
    add("puzzle", "Millennium Puzzle", {"flight"}, 0, true);
    add("flight", "Simon Muran", {"heishin","stay"}, 0, true);
    add("stay", "Simon Muran", {"heishin","stay"});
    add("heishin", "Heishin", {"face","pass"}, 0, true);
    add("pass", "Simon Muran", {"face","pass"});
    add("face", "Heishin", {"duel8"}, 0, true);
    add("duel8", "Heishin", {cache ? "shatter" : "boundary"}, 8);
    add("escape", "Leaving the palace", {"city"}, 0, true);
    if (cache) {
        add("city", "City", {"teana","palace","plaza","shop","shrine"}, 0, true);
        std::vector<std::string> plaza{"city"};
        std::vector<const RetailDuelistInfo*> guests;
        for (const auto& rival : cache->opponents()) {
            if (!rival.id.starts_with("mod:")) continue;
            guests.push_back(&rival);
            plaza.push_back("guest" + std::to_string(guests.size()));
        }
        add("plaza", "Town Plaza", plaza);
        for (std::size_t i = 0; i < guests.size(); ++i) {
            add(plaza[i+1], guests[i]->name, {"plaza"});
            route.nodes.back().kind = CampaignNodeKind::Duel;
            route.nodes.back().opponent_id = guests[i]->id;
        }
        add("shop", "Card Shop", {"city"});
        add("shrine", "Shrine", {"city"});
    } else add("city", "City", {"teana","palace"});
    add("palace", "Palace", {"challenge","city"});
    add("challenge", "Simon Muran", {"duel0"});
    add("duel0", "Simon Muran", {"simonwin"}, 1);
    add("simonwin", "Simon Muran", {"city"});
    add("teana", "Teana", {"ready1","goodbye","city"}, 0, true);
    add("goodbye", "Teana", {"v1"}, 0, true);
    add("return", "Teana", {"ready1","v1","city"}, 0, true);
    add("v1", "Villager 1", {"ready2","v2","city"}, 0, true);
    add("v2", "Villager 2", {"ready3","v3","city"}, 0, true);
    add("v3", "Villager 3", {"ready4","return","city"}, 0, true);
    for (int i = 1; i <= 4; ++i) {
        const auto number = std::to_string(i);
        const auto title = i == 1 ? "Teana" : "Villager " + std::to_string(i-1);
        add("ready" + number, title, {"duel" + number});
        add("duel" + number, title, {"won" + number}, i == 1 ? 2 : i + 2);
        add("won" + number, title, {i == 4 ? "return" : "v" + number, "festival"});
    }
    if (!cache) {
        add("festival", "Town Plaza", {"boundary"});
        add("boundary", "Opening chapter checkpoint", {});
        return route;
    }
    const auto match = [&](int id, const std::string& target) {
        const auto* rival = cache->opponent(std::string("retail:duelist:") + (id<10 ? "0" : "") + std::to_string(id));
        add("match"+std::to_string(id), rival ? rival->name : "Unknown opponent", {target}, id);
    };
    add("festival", "Town Plaza", {"match3"});
    match(3,"match7");
    match(7,"chamber");
    add("shatter","Millennium Puzzle",{"plead","sleep"});
    add("plead","Simon Muran",{"plead","sleep"});
    add("sleep","Millennium Puzzle",{"wake"});
    chapter = 2;
    location = "Domino";
    add("wake","Domino",{"tournament"});
    add("tournament","World Tournament",{"round9"});
    for (int i=9; i<=17; ++i) {
        add("round"+std::to_string(i), "Tournament • " + std::to_string(i-8), {"match"+std::to_string(i)});
        match(i, i==17 ? "ruins" : "round"+std::to_string(i+1));
    }
    chapter = 3;
    location = "Egypt";
    add("ruins","Temple ruins",{"match18"});
    match(18,"refuge");
    add("refuge","Duel Ground",{"temples","match19","match20"});
    match(19,"refuge");
    match(20,"refuge");
    add("temples","Temple map",{"match21","match23","match25","match27","match29","labyrinth"});
    for (int i=21; i<=29; i+=2) {
        match(i,"match"+std::to_string(i+1));
        match(i+1,"temples");
    }
    add("labyrinth","Labyrinth",{"match31"});
    for (int i=22; i<=30; i+=2) {
        route.nodes.back().unlock_conditions.push_back({CampaignConditionKind::NodeCompleted,key("match"+std::to_string(i))});
    }
    chapter = 4;
    location = "Shrine of Darkness";
    for (int i=31; i<=38; ++i) match(i,i==38 ? "epilogue" : "match"+std::to_string(i+1));
    add("epilogue","Epilogue",{"end"});
    add("end","Campaign complete",{});
    return route;
}

CampaignDefinition make_opening_campaign() { return build_story(nullptr); }
CampaignDefinition make_story_campaign(const RetailCache& cache) { return build_story(&cache); }

CampaignDefinition make_provisional_native_campaign(const RetailCache& cache) {
    CampaignDefinition campaign;
    campaign.id = "native:provisional-trial";
    campaign.name = "Native Campaign Trial";
    campaign.initial_node_id = "native:provisional-trial:intro";
    campaign.source_status = CampaignSourceStatus::Provisional;
    campaign.provenance = std::string(kProvisionalProvenance);
    const auto first_opponent = cache.opponents().empty() ? std::string{} : cache.opponents().front().id;
    const auto second_opponent = cache.opponents().size() > 1U ? cache.opponents()[1U].id : first_opponent;

    CampaignNodeDefinition intro;
    intro.id = campaign.initial_node_id;
    intro.title = "Native Trial Introduction";
    intro.location = "Native Trial Hub";
    intro.summary = "Provisional system node; no retail dialogue is represented.";
    intro.provenance = campaign.provenance;
    intro.next_node_ids = {"native:provisional-trial:duel-one"};

    CampaignNodeDefinition duel_one;
    duel_one.id = "native:provisional-trial:duel-one";
    duel_one.title = "Native Trial Duel I";
    duel_one.location = "Native Trial Arena";
    duel_one.summary = "Engineering duel used to validate deterministic campaign progression.";
    duel_one.kind = CampaignNodeKind::Duel;
    duel_one.provenance = campaign.provenance;
    duel_one.chapter = 1U;
    duel_one.index = 1U;
    duel_one.opponent_id = first_opponent;
    duel_one.next_node_ids = {"native:provisional-trial:checkpoint"};
    duel_one.unlock_conditions = {{CampaignConditionKind::NodeCompleted, intro.id, 0}};

    CampaignNodeDefinition checkpoint;
    checkpoint.id = "native:provisional-trial:checkpoint";
    checkpoint.title = "Native Trial Checkpoint";
    checkpoint.location = "Native Trial Hub";
    checkpoint.summary = "Provisional reward checkpoint; no retail story sequence is asserted.";
    checkpoint.provenance = campaign.provenance;
    checkpoint.chapter = 1U;
    checkpoint.index = 2U;
    checkpoint.next_node_ids = {"native:provisional-trial:duel-two"};
    checkpoint.unlock_conditions = {
        {CampaignConditionKind::NodeCompleted, duel_one.id, 0},
        {CampaignConditionKind::TotalWinsAtLeast, {}, 1},
    };

    CampaignNodeDefinition duel_two;
    duel_two.id = "native:provisional-trial:duel-two";
    duel_two.title = "Native Trial Duel II";
    duel_two.location = "Native Trial Arena";
    duel_two.summary = "Second engineering duel; not a claim about retail encounter order.";
    duel_two.kind = CampaignNodeKind::Duel;
    duel_two.provenance = campaign.provenance;
    duel_two.chapter = 1U;
    duel_two.index = 3U;
    duel_two.opponent_id = second_opponent;
    duel_two.next_node_ids = {"native:provisional-trial:complete"};
    duel_two.unlock_conditions = {{CampaignConditionKind::NodeCompleted, checkpoint.id, 0}};

    CampaignNodeDefinition complete;
    complete.id = "native:provisional-trial:complete";
    complete.title = "Native Trial Complete";
    complete.location = "Native Trial Hub";
    complete.summary = "Engineering completion marker; retail campaign parity remains unclaimed.";
    complete.kind = CampaignNodeKind::Complete;
    complete.provenance = campaign.provenance;
    complete.chapter = 1U;
    complete.index = 4U;
    complete.unlock_conditions = {
        {CampaignConditionKind::NodeCompleted, duel_two.id, 0},
        {CampaignConditionKind::TotalWinsAtLeast, {}, 2},
    };
    campaign.nodes = {intro, duel_one, checkpoint, duel_two, complete};
    campaign.edge_evidence = {
        {kSchemaVersion, "native:provisional-trial:edge:intro-duel-one", intro.id, duel_one.id,
            CampaignSourceStatus::Provisional, campaign.provenance},
        {kSchemaVersion, "native:provisional-trial:edge:duel-one-checkpoint", duel_one.id, checkpoint.id,
            CampaignSourceStatus::Provisional, campaign.provenance},
        {kSchemaVersion, "native:provisional-trial:edge:checkpoint-duel-two", checkpoint.id, duel_two.id,
            CampaignSourceStatus::Provisional, campaign.provenance},
        {kSchemaVersion, "native:provisional-trial:edge:duel-two-complete", duel_two.id, complete.id,
            CampaignSourceStatus::Provisional, campaign.provenance},
    };
    return campaign;
}

std::string compute_campaign_hash(const CampaignDefinition& definition) {
    CampaignHasher hash;
    hash.add("fmcore-campaign-definition-v1");
    hash.number(definition.schema_version);
    hash.add(definition.id);
    hash.add(definition.name);
    hash.add(definition.initial_node_id);
    hash.number(definition.source_status);
    hash.add(definition.provenance);
    hash.number(definition.nodes.size());
    for (const auto& node : definition.nodes) {
        hash.number(node.schema_version);
        hash.add(node.id);
        hash.add(node.title);
        hash.add(node.location);
        hash.add(node.summary);
        hash.number(node.kind);
        hash.number(node.source_status);
        hash.add(node.provenance);
        hash.number(node.chapter);
        hash.number(node.index);
        hash.add(node.opponent_id);
        hash.number(node.next_node_ids.size());
        for (const auto& id : node.next_node_ids) hash.add(id);
        hash.number(node.unlock_conditions.size());
        for (const auto& condition : node.unlock_conditions) {
            hash.number(condition.kind);
            hash.add(condition.reference_id);
            hash.number(condition.value);
        }
    }
    hash.number(definition.edge_evidence.size());
    for (const auto& edge : definition.edge_evidence) {
        hash.number(edge.schema_version);
        hash.add(edge.id);
        hash.add(edge.from_node_id);
        hash.add(edge.to_node_id);
        hash.number(edge.source_status);
        hash.add(edge.provenance);
    }
    return hash.finish();
}

Status validate_campaign_definition(
    const RetailCache& cache,
    const CampaignDefinition& definition) {
    Status status;
    if (definition.schema_version != kSchemaVersion || !is_namespaced_id(definition.id) ||
        definition.name.empty() || definition.nodes.empty()) {
        add_error(status.errors, "invalid_campaign", "Campaign definition header is invalid");
        return status;
    }
    std::map<std::string, const CampaignNodeDefinition*, std::less<>> nodes;
    std::size_t complete_count = 0;
    for (const auto& node : definition.nodes) {
        if (node.schema_version != kSchemaVersion || !is_namespaced_id(node.id) || node.title.empty()) {
            add_error(status.errors, "invalid_campaign_node", "Campaign contains an invalid node '" + node.id + "'");
        }
        if (!nodes.emplace(node.id, &node).second) add_error(status.errors, "duplicate_id", "Campaign node id '" + node.id + "' is repeated");
        if (node.kind == CampaignNodeKind::Duel) {
            if (!cache.opponent(node.opponent_id)) add_error(status.errors, "missing_duelist", "Campaign duel node '" + node.id + "' references an unavailable opponent");
        } else if (!node.opponent_id.empty()) {
            add_error(status.errors, "invalid_campaign_node", "Non-duel campaign node '" + node.id + "' has an opponent");
        }
        if (node.kind == CampaignNodeKind::Complete) {
            ++complete_count;
            if (!node.next_node_ids.empty()) add_error(status.errors, "invalid_campaign_node", "Completion node '" + node.id + "' has outgoing transitions");
        }
    }
    if (!nodes.contains(definition.initial_node_id)) add_error(status.errors, "missing_campaign_node", "Campaign initial node is missing");
    if (complete_count == 0U) add_error(status.errors, "invalid_campaign", "Campaign has no completion node");
    std::set<std::string, std::less<>> edge_ids;
    std::set<std::pair<std::string, std::string>> edge_pairs;
    for (const auto& edge : definition.edge_evidence) {
        if (edge.schema_version != kSchemaVersion || !is_namespaced_id(edge.id) || edge.provenance.empty()) {
            add_error(status.errors, "invalid_campaign_edge", "Campaign contains an invalid edge-evidence record '" + edge.id + "'");
        }
        if (!edge_ids.insert(edge.id).second) {
            add_error(status.errors, "duplicate_id", "Campaign edge evidence id '" + edge.id + "' is repeated");
        }
        const auto* from = campaign_node(definition, edge.from_node_id);
        const auto* to = campaign_node(definition, edge.to_node_id);
        if (!from || !to || !contains(from->next_node_ids, edge.to_node_id)) {
            add_error(status.errors, "invalid_campaign_edge", "Campaign edge evidence '" + edge.id + "' does not match a declared transition");
        }
        if (!edge_pairs.emplace(edge.from_node_id, edge.to_node_id).second) {
            add_error(status.errors, "duplicate_campaign_edge", "Campaign transition has more than one evidence record");
        }
    }
    for (const auto& node : definition.nodes) {
        for (const auto& next : node.next_node_ids) {
            if (!nodes.contains(next)) add_error(status.errors, "missing_campaign_node", "Campaign node '" + node.id + "' references missing next node '" + next + "'");
            if (!edge_pairs.contains({node.id, next})) {
                add_error(status.errors, "missing_campaign_edge_evidence", "Campaign transition '" + node.id + "' -> '" + next + "' has no independent evidence record");
            }
        }
        for (const auto& condition : node.unlock_conditions) {
            if (condition.kind == CampaignConditionKind::NodeCompleted && !nodes.contains(condition.reference_id)) {
                add_error(status.errors, "missing_campaign_node", "Campaign condition references missing node '" + condition.reference_id + "'");
            }
            if (condition.kind == CampaignConditionKind::RewardOwned && !cache.card(condition.reference_id)) {
                add_error(status.errors, "missing_card", "Campaign reward condition references missing card '" + condition.reference_id + "'");
            }
            if (condition.kind == CampaignConditionKind::TotalWinsAtLeast && condition.value < 0) {
                add_error(status.errors, "invalid_campaign_condition", "Campaign win condition cannot be negative");
            }
            if (condition.kind == CampaignConditionKind::FlagAtLeast && condition.reference_id.empty()) {
                add_error(status.errors, "invalid_campaign_condition", "Campaign flag condition has no flag id");
            }
        }
    }
    return status;
}

const CampaignNodeDefinition* campaign_node(
    const CampaignDefinition& definition,
    std::string_view node_id) noexcept {
    const auto found = std::find_if(definition.nodes.begin(), definition.nodes.end(), [&](const auto& node) {
        return node.id == node_id;
    });
    return found == definition.nodes.end() ? nullptr : &*found;
}

const CampaignNodeDefinition* current_campaign_node(
    const CampaignDefinition& definition,
    const CampaignProgress& progress) noexcept {
    return campaign_node(definition, progress.current_node_id);
}

Result<CampaignProgress> create_campaign(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    std::string profile_name,
    std::uint32_t seed) {
    CampaignCreateOptions options;
    options.profile_name = std::move(profile_name);
    options.seed = seed;
    return create_campaign(cache, definition, std::move(options));
}

Result<CampaignProgress> create_campaign(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    CampaignCreateOptions options) {
    Result<CampaignProgress> result;
    const auto validation = validate_campaign_definition(cache, definition);
    result.errors = validation.errors;
    if (options.drops>kMaximumDrops) add_error(result.errors, "invalid_drops", "Choose 1 to 15 cards for each win");
    if (options.profile_name.empty() || options.profile_name.size() > 256U) add_error(result.errors, "invalid_profile_name", "Campaign profile name must contain 1-256 bytes");
    if (!result.errors.empty()) return result;
    CampaignProgress progress;
    progress.profile_name = std::move(options.profile_name);
    progress.campaign_id = definition.id;
    progress.campaign_hash = compute_campaign_hash(definition);
    progress.source_bin_sha256 = cache.source_bin_sha256();
    progress.payload_sha256 = cache.payload_sha256();
    progress.content_hash = cache.content().content_hash();
    progress.seed = options.seed;
    progress.seed_provenance = "User-selected deterministic native scaffold seed; not asserted to equal the retail boot or New Game seed.";
    const auto starter=definition.id=="native:story-v2" && options.new_game_deck.empty()
        ? cache.starter_deck(options.seed) : std::nullopt;
    if (starter) {
        progress.starting_deck=starter->cards;
        progress.starting_deck_source_status="disc-pools-v1";
        progress.starting_deck_provenance="USA WA seven groups; seed at generator entry. RNG calls: "+
            std::to_string(starter->calls)+", final state: "+std::to_string(starter->final_state);
        progress.seed_provenance="Native seed supplied at New Game deck generation, not original menu timing.";
    } else if (options.new_game_deck.empty()) {
        const auto template_id = default_player_template(cache);
        const auto deck = generate_retail_weighted_deck(cache, template_id, options.seed ^ 0x4e47564dU);
        if (!deck) {
            result.errors = std::move(deck.errors);
            return result;
        }
        progress.starting_deck = std::move(*deck.value);
        progress.starting_deck_source_status = "provisional";
        progress.starting_deck_provenance =
            "Temporary monster-only weighted duelist-template fallback. It is not the researched retail seven-fragment New Game pool algorithm.";
    } else {
        progress.starting_deck = std::move(options.new_game_deck);
        progress.starting_deck_source_status = options.new_game_deck_source_status.empty()
            ? "importer-provided-unverified"
            : std::move(options.new_game_deck_source_status);
        progress.starting_deck_provenance = options.new_game_deck_provenance.empty()
            ? "Provided through CampaignCreateOptions; caller must preserve importer/source provenance."
            : std::move(options.new_game_deck_provenance);
    }
    if (progress.starting_deck.size() != 40U) {
        add_error(result.errors, "invalid_deck_size", "Campaign New Game deck must contain exactly 40 cards");
    }
    for (const auto& id : progress.starting_deck) {
        const auto* card = cache.card(id);
        if (!card) add_error(result.errors, "missing_card", "Campaign New Game deck references missing card '" + id + "'");
        else if (!cache.content().playable(id)) add_error(result.errors, "unsupported_campaign_deck_card", "Campaign cannot yet use card '" + id + "'");
    }
    if (!result.errors.empty()) return result;
    if (options.drops) progress.flags["drops"]=options.drops;
    progress.current_node_id = definition.initial_node_id;
    const auto* initial = campaign_node(definition, definition.initial_node_id);
    progress.phase = phase_for_node(*initial);
    if (initial->kind == CampaignNodeKind::Duel) {
        auto duel = create_node_duel(cache, progress, *initial);
        if (!duel) {
            result.errors = std::move(duel.errors);
            return result;
        }
        progress.active_duel = std::move(*duel.value);
    } else if (initial->kind == CampaignNodeKind::Complete) {
        progress.completed_node_ids.push_back(initial->id);
    }
    result.value = std::move(progress);
    return result;
}

unsigned campaign_drops(const CampaignProgress& progress) {
    const auto it=progress.flags.find("drops");
    return it==progress.flags.end() ? 0U : static_cast<unsigned>(it->second);
}

void adopt_campaign_drops(CampaignProgress& progress) {
    progress.flags.try_emplace("drops",1);
}

bool campaign_shrines_open(const CampaignProgress& progress) {
    // F9 53 40 at 1ab3dc switches the short map to the shrine ring.
    // Preserve legacy slots which have already taken a shrine duel.
    if (!progress.flags.contains("egypt") || progress.flags.contains("opened")) return true;
    for (int i=21; i<=30; ++i) {
        const auto id = "native:story-v2:match"+std::to_string(i);
        if (progress.duel_attempts.contains(id) || contains(progress.completed_node_ids,id)) return true;
    }
    return false;
}

int campaign_conversation(const CampaignProgress& progress) {
    return underground_scene(progress);
}

std::vector<CampaignChoice> available_campaign_choices(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    const CampaignProgress& progress) {
    std::vector<CampaignChoice> choices;
    const auto* current = current_campaign_node(definition, progress);
    if (!current) return choices;
    const bool scripted_loss = progress.phase == CampaignPhase::Failed && current->id == "native:story-v2:duel8";
    if (progress.phase == CampaignPhase::Failed && !scripted_loss) {
        CampaignChoice retry;
        retry.id = "retry";
        retry.label = "Retry " + current->title;
        retry.kind = CampaignNodeKind::Duel;
        retry.edge_id = "system:campaign-retry-v1";
        retry.target_node_id = current->id;
        retry.opponent_id = current->opponent_id;
        retry.source_status = CampaignSourceStatus::Provisional;
        retry.provenance = std::string(kRetryProvenance);
        retry.unlocked = true;
        choices.push_back(std::move(retry));
        if (definition.id == "native:story-v2") {
            auto loaner = choices.front();
            loaner.id = "loaner";
            loaner.edge_id = "system:loaner-retry-v1";
            loaner.label = "Retry with opponent pool • optional native loaner";
            loaner.provenance = "Non-retail assist for this duel only. Your saved deck is unchanged.";
            choices.push_back(std::move(loaner));
        }
        return choices;
    }
    if (!scripted_loss && progress.phase != CampaignPhase::Story && progress.phase != CampaignPhase::Reward) return choices;
    // Optional paths are derived from saved story flags and completed duels,
    // so the definition lock on existing story-v2 slots remains valid.
    const auto branch_to = [&](std::string id, std::string label, const std::string& suffix) {
        const auto* target = campaign_node(definition, "native:story-v2:" + suffix);
        if (!target) return;
        CampaignChoice branch;
        branch.id = std::move(id);
        branch.label = std::move(label);
        branch.edge_id = "system:" + current->id + ":" + branch.id;
        branch.target_node_id = target->id;
        branch.opponent_id = target->opponent_id;
        branch.kind = target->kind;
        branch.unlocked = true;
        branch.provenance = "USA dialogue branches and flag checks; timing of transitions provisional.";
        choices.push_back(std::move(branch));
    };
    // F8 0D 08 74 75. An invasion victory routes through 1a5c5b to
    // the same battle command. Only a defeat opens the puzzle choice.
    if (current->id=="native:story-v2:duel8" && progress.phase==CampaignPhase::Reward) {
        branch_to("heishin-again","Duel Heishin again","duel8");
        return choices;
    }
    // The opening city is a hub, not a linear run of three mandatory
    // duels. Keep the original definition fingerprint for existing slots.
    if (progress.flags.contains("company")) {
        const auto who = progress.flags.at("company");
        const auto scene = underground_scene(progress);
        if (current->id=="native:story-v2:refuge") {
            if (who<=4 && scene<21 && scene!=19)
                branch_to("friend-duel","Duel",underground_duels[who-1]);
            branch_to("friend-next","Talk to someone else","refuge");
            branch_to("friend-exit","Go outside","temples");
        } else if (progress.phase==CampaignPhase::Reward) {
            branch_to("friend-win","Continue","refuge");
        }
        return choices;
    }
    if (definition.id=="native:story-v2" && current->chapter==1) {
        const auto done = [&](const std::string& key) {
            return contains(progress.completed_node_ids,"native:story-v2:"+key);
        };
        const auto& id = current->id;
        if (id=="native:story-v2:festival") {
            // 1a4543: two replies; both set 6f and leave for the city.
            branch_to("festival-duel","Duel","city");
            branch_to("festival-pass","Pass","city");
            return choices;
        }
        if (id=="native:story-v2:palace") {
            if (done("match7")) {
                branch_to("bedtime","Return to your room","chamber");
                return choices;
            }
            if (progress.flags.contains("curfew")) {
                branch_to("disobey","Don't go","city");
                branch_to("obey","Go","chamber");
                return choices;
            }
            if (done("duel0")) {
                branch_to("card-history","Yes","city");
                branch_to("decline-history","No","city");
                return choices;
            }
            branch_to("node:native:story-v2:challenge","Duel","challenge");
            if (done("festival")) branch_to("palace-leave","Pass","city");
            else branch_to("curfew","Pass","palace");
            return choices;
        }
        if (id=="native:story-v2:teana" && done("festival") && !done("match7")) {
            // 1a3170: Jono can be skipped. Both replies meet at 1a342d.
            branch_to("jono-duel","Duel","match3");
            branch_to("jono-pass","Pass","match7");
            return choices;
        }
        // The third answer in Teana's first two three-choice menus
        // (FB 80 at 1a2641 and 1a26ba) jumps straight to 1a2cef.
        // The invitation rejoins 1a4082, just like the villagers' exit.
        // Keep the stored graph fingerprint stable for existing profiles.
        if (id=="native:story-v2:teana" ||
            (id=="native:story-v2:return" && !done("duel1") && !done("match7"))) {
            if (!done("festival") && !done("match7")) {
                branch_to("node:native:story-v2:ready1","Duel","ready1");
                if (id=="native:story-v2:teana")
                    branch_to("node:native:story-v2:goodbye","Talk to someone else","goodbye");
                else
                    branch_to("node:native:story-v2:v1","Talk to someone else","v1");
                branch_to("node:native:story-v2:festival","Go outside","festival");
                return choices;
            }
        }
        if (id=="native:story-v2:match7") {
            branch_to("seto-win","Continue","teana");
            return choices;
        }
        if (id=="native:story-v2:match3" && done("match7")) {
            branch_to("jono-win","Continue","teana");
            return choices;
        }
        if (id=="native:story-v2:teana" && done("match7")) {
            if (progress.flags.contains("after_seto")) {
                branch_to("play-again","Play","teana");
                branch_to("finish-games","Go outside","city");
            } else if (progress.flags.contains("after_jono")) {
                branch_to("next-friend","Talk to someone else","return");
                branch_to("finish-games","Go outside","city");
            } else {
                branch_to("rematch-jono","Duel","match3");
                branch_to("next-friend","Talk to someone else","return");
                if (!progress.flags.contains("quick_game"))
                    branch_to("finish-games","Go outside","city");
            }
            return choices;
        }
        if (id=="native:story-v2:return" && (done("duel1") || done("match7"))) {
            branch_to("next-villager","Talk to someone else","v1");
            branch_to("leave-teana","Go outside",done("match7") ? "city" : "festival");
            return choices;
        }
        for (int i=1; i<=3; ++i) {
            const auto number = std::to_string(i);
            const auto duel = std::to_string(i+1);
            const std::string next = i==3 ? "return" : "v"+std::to_string(i+1);
            if (id=="native:story-v2:v"+number) {
                const bool played = done("match7") ? i==3 || progress.flags.contains("late_v"+number) : done("duel"+duel);
                if (!played) branch_to("node:native:story-v2:ready"+duel,"Duel","ready"+duel);
                // 1a3ca3 and 1a3d3c: both versions of the last villager
                // send us to Jono at 1a3857, not to Teana.
                if (done("match7") && (i==3 || (i==2 && played))) branch_to("cycle-jono","Talk to someone else","teana");
                else branch_to("node:native:story-v2:"+next,"Talk to someone else",next);
                const std::string exit = done("match7") ? "city" : "festival";
                branch_to("node:native:story-v2:"+exit,"Go outside",exit);
                return choices;
            }
            if (done("match7") && id=="native:story-v2:won"+duel) {
                branch_to("node:native:story-v2:"+next,"Talk to someone else",next);
                branch_to("finish-games","Go outside","city");
                return choices;
            }
        }
    }
    // Pack duels reuse their existing nodes so saved rosters and content
    // fingerprints stay valid. The Egypt flag distinguishes the two hubs.
    if (current->id.starts_with("native:story-v2:guest") && current->opponent_id.starts_with("mod:") &&
        progress.flags.contains("egypt") && progress.phase==CampaignPhase::Reward) {
        branch_to("guest-return","Return to Old Card Shop","temples");
        return choices;
    }
    if (current->id=="native:story-v2:match18" && progress.phase==CampaignPhase::Reward) {
        branch_to("guard-win","Enter Simon's room","temples");
        return choices;
    }
    if (current->id == "native:story-v2:refuge") {
        const int defeated = high_mages(progress);
        if (defeated >= 2 && !progress.flags.contains("rescued")) {
            branch_to("rescue", "Rescue Teana", "match31");
            return choices;
        }
    }
    if (current->id == "native:story-v2:labyrinth" && progress.flags.contains("rescued")) {
        branch_to("passage", "Take the secret passage", "match33");
        // FB 80 at 1ad164: C96A opens the passage. CCBC exits to map.
        branch_to("leave-passage", "Ignore the chance", "temples");
        return choices;
    }
    if (current->id == "native:story-v2:match32" && progress.phase == CampaignPhase::Reward && progress.flags.contains("rescue")) {
        branch_to("return-with-teana", "Return to the Duel Ground",
                  progress.flags.contains("egypt") ? "temples" : "refuge");
        return choices;
    }
    if (current->id=="native:story-v2:temples" && progress.flags.contains("valley")) {
        const auto scene = progress.flags.at("valley");
        for (const auto& path : valley_paths) {
            if (path.from!=scene) continue;
            CampaignChoice branch;
            branch.id = path.id;
            branch.label = path.label;
            branch.edge_id = "system:valley-" + std::to_string(scene) + "-" + branch.id;
            branch.target_node_id = current->id;
            branch.provenance = "USA Sadin / Forbidden Ruins text and menu offsets. Return gates provisional.";
            branch.unlocked = true;
            choices.push_back(std::move(branch));
        }
        return choices;
    }
    if (progress.phase==CampaignPhase::Reward && current->id=="native:story-v2:match31" &&
        (!progress.flags.contains("junction") || progress.flags.at("junction")<3)) {
        // 1ac341 -> 1ac5b7 -> 1ac600 -> 1ac636 -> 1ac68e.
        // B7FA is the mage encounter. BD/BE targets step down the corridor.
        const auto junction = progress.flags.contains("junction") ? progress.flags.at("junction") : 0;
        for (const auto right : {true,false}) {
            CampaignChoice branch;
            branch.id = right ? "right" : "left";
            branch.label = right ? "Go right" : "Go left";
            const bool correct=right==(junction!=1);
            branch.kind = correct ? CampaignNodeKind::Story : CampaignNodeKind::Duel;
            if (!correct) branch.opponent_id = current->opponent_id;
            branch.edge_id = "system:labyrinth-" + std::to_string(junction) + "-" + branch.id;
            branch.target_node_id = current->id;
            branch.source_status = CampaignSourceStatus::Provisional;
            branch.provenance = "USA script branch addresses. Wrong turns replay the Labyrinth Mage.";
            branch.unlocked = true;
            choices.push_back(std::move(branch));
        }
        return choices;
    }
    if (current->id == "native:story-v2:match31" && progress.phase == CampaignPhase::Reward &&
        high_mages(progress) == 5 && !progress.flags.contains("rescue")) {
        branch_to("ahead", "Go on ahead", "match33");
        branch_to("ignore", "Ignore the chance", "match31");
        choices.back().kind = CampaignNodeKind::Story;
        choices.back().opponent_id.clear();
        return choices;
    }
    const bool assume_current_complete = progress.phase == CampaignPhase::Story;
    for (const auto& next_id : current->next_node_ids) {
        const auto* target = campaign_node(definition, next_id);
        if (!target) continue;
        CampaignChoice choice;
        choice.id = "node:" + target->id;
        choice.label = target->kind == CampaignNodeKind::Duel ? "Begin " + target->title :
            target->kind == CampaignNodeKind::Complete ? "Finish " + target->title : "Continue to " + target->title;
        choice.kind = target->kind;
        const auto* edge = find_edge_evidence(definition, current->id, target->id);
        if (edge) {
            choice.edge_id = edge->id;
            choice.source_status = edge->source_status;
            choice.provenance = edge->provenance;
        }
        choice.target_node_id = target->id;
        choice.opponent_id = target->opponent_id;
        const auto unlocked = conditions_met(cache, progress, *target, assume_current_complete);
        choice.unlocked = unlocked.ok();
        choice.blocked_reasons = unlocked.errors;
        // F9 5D at 1abeb7. All five victories set 6D instead if
        // Teana is still missing: the guard still turns the player away.
        if (choice.unlocked && target->id=="native:story-v2:labyrinth" &&
            !progress.flags.contains("rescued")) {
            choice.unlocked=false;
            choice.blocked_reasons.push_back({"missing_passage","Visit the hidden Duel Ground first"});
        }
        if (current->id=="native:story-v2:temples" && target->kind==CampaignNodeKind::Duel &&
            !campaign_shrines_open(progress)) {
            choice.unlocked = false;
            choice.blocked_reasons.push_back({"missing_map","Take the papyrus to Sadin first"});
        }
        // Cleared shrines remain visitable but no longer offer a duel.
        // The native UI displays the corresponding empty-shrine page.
        if (current->id=="native:story-v2:temples" && target->kind==CampaignNodeKind::Duel &&
            target->next_node_ids.size()==1 && contains(progress.completed_node_ids,target->next_node_ids.front())) {
            choice.kind = CampaignNodeKind::Story;
            choice.label = "Visit cleared shrine";
            choice.opponent_id.clear();
        }
        if (!edge) {
            choice.unlocked = false;
            choice.blocked_reasons.push_back({
                "missing_campaign_edge_evidence",
                "Campaign transition has no independent evidence record",
            });
        }
        choices.push_back(std::move(choice));
    }
    if (current->id == "native:story-v2:temples") {
        branch_to("visit-refuge", "Duel Ground", "refuge");
        branch_to("visit-valley", "King's Valley", "temples");
        if (progress.flags.contains("egypt")) {
            if (!contains(progress.completed_node_ids,"native:story-v2:match18"))
                branch_to("palace-guard","Duel","match18");
            else if (progress.flags.contains("clue") && !progress.flags.contains("papyrus"))
                branch_to("search-room","Search","temples");
            if (!progress.flags.contains("old_ground") &&
                (!contains(progress.completed_node_ids,"native:story-v2:refuge") || progress.flags.contains("greetings")))
                branch_to("old-ground","Old Duel Ground","refuge");
            if (!progress.flags.contains("shop_met"))
                branch_to("meet-shopkeeper","Hiding Card Shop","temples");
            for (const auto& rival : definition.nodes) {
                if (!rival.id.starts_with("native:story-v2:guest") || !rival.opponent_id.starts_with("mod:")) continue;
                const auto suffix = rival.id.substr(std::string_view("native:story-v2:").size());
                branch_to("shop-"+suffix, rival.title, suffix);
                choices.back().provenance = "Optional Studio rival at the Old Card Shop.";
            }
        }
    } else if (current->id=="native:story-v2:ruins") {
        branch_to("world-map","Metropolis","temples");
        branch_to("old-ground","Old Duel Ground","refuge");
        branch_to("visit-refuge","Duel Ground","refuge");
    } else if (shrine_guard(*current) && progress.phase == CampaignPhase::Reward) {
        branch_to("retreat", "Return", "temples");
    }
    return choices;
}

Result<CampaignTransition> choose_campaign_choice(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    CampaignProgress& progress,
    std::string_view choice_id) {
    Result<CampaignTransition> result;
    if (progress.rematch) {
        add_error(result.errors,"rematch_active","Close Free Duel before resuming the story");
        return result;
    }
    const auto* current = current_campaign_node(definition, progress);
    if (!current) {
        add_error(result.errors, "missing_campaign_node", "Campaign current node is unavailable");
        return result;
    }
    const auto choices = available_campaign_choices(cache, definition, progress);
    const auto selected = std::find_if(choices.begin(), choices.end(), [&](const CampaignChoice& choice) {
        return choice.id == choice_id;
    });
    if (selected == choices.end()) {
        add_error(result.errors, "invalid_campaign_choice", "Campaign choice '" + std::string(choice_id) + "' is unavailable");
        return result;
    }
    if (!selected->unlocked) {
        result.errors = selected->blocked_reasons;
        return result;
    }
    CampaignTransition transition;
    transition.from_node_id = current->id;
    transition.from_phase = progress.phase;
    transition.edge_id = selected->edge_id;
    transition.source_status = selected->source_status;
    transition.provenance = selected->provenance;
    auto updated = progress;
    if (choice_id == "ignore") {
        updated.flags["offer"] = 1;
        ++updated.revision;
        transition.to_node_id = current->id;
        transition.to_phase = updated.phase;
        progress = std::move(updated);
        result.value = std::move(transition);
        return result;
    }
    if (current->id=="native:story-v2:temples" && updated.flags.contains("valley")) {
        const auto scene = updated.flags.at("valley");
        for (const auto& path : valley_paths) {
            if (path.from!=scene || choice_id!=path.id) continue;
            if (choice_id=="ask-ruins") updated.flags["clue"] = 1;
            if (path.to==11) updated.flags["sadin"] = 1;
            if (choice_id=="give-map" && updated.flags.contains("egypt")) updated.flags["opened"] = 1;
            int next=path.to;
            // FB 80 at 1a912b and 1a9243 both end in 89c5. Declining
            // the papyrus shares Sadin's farewell with a later visit,
            // but never executes F9 53 40 (unlock the shrine ring).
            if (scene==1 && choice_id=="leave" && updated.flags.contains("egypt")) next=17;
            if (updated.flags.contains("egypt") && scene>=2 && scene<=6) {
                // Older slots on the drawing itself predate the saved flag.
                if (scene==4 || scene==6) updated.flags["drawing"]=1;
                if (choice_id=="drawing") {
                    const bool seen=updated.flags.contains("drawing");
                    const bool read_map=scene!=2 && scene!=4;
                    next=read_map ? (seen ? 6 : 22) : (seen ? 21 : 4);
                    updated.flags["drawing"]=1;
                }
            }
            if (next) updated.flags["valley"] = next;
            else {
                updated.flags.erase("valley");
                updated.flags.erase("drawing");
            }
            ++updated.revision;
            transition.to_node_id = current->id;
            transition.to_phase = updated.phase;
            progress = std::move(updated);
            result.value = std::move(transition);
            return result;
        }
        return save_error<CampaignTransition>("Invalid valley choice");
    }
    if (current->id=="native:story-v2:match31" && (choice_id=="right" || choice_id=="left")) {
        auto& junction = updated.flags["junction"];
        if ((choice_id=="right") == (junction!=1)) {
            ++junction;
        } else {
            junction = 0;
            updated.flags.erase("loaner");
            auto duel = create_node_duel(cache, updated, *current);
            if (!duel) {
                result.errors = std::move(duel.errors);
                return result;
            }
            updated.active_duel = std::move(*duel.value);
            updated.last_duel_result.reset();
            updated.phase = CampaignPhase::Duel;
        }
        ++updated.revision;
        transition.to_node_id = current->id;
        transition.to_phase = updated.phase;
        progress = std::move(updated);
        result.value = std::move(transition);
        return result;
    }
    if (definition.id=="native:story-v2") {
        updated.flags.erase("junction");
        if (choice_id!="retry" && choice_id!="loaner") updated.flags.erase("maze_wins");
        updated.flags.erase("loaner");
        updated.flags.erase("offer");
        for (const auto* flag : {"curfew","after_seto","quick_game","after_jono","late_jono","late_home"}) updated.flags.erase(flag);
        // The city shrine switches to the council after the procession
        // (F9 6F), once per story. F9 4D 40 is after the last line.
        if (current->id=="native:story-v2:shrine" && contains(progress.completed_node_ids,"native:story-v2:festival"))
            updated.flags["council_seen"] = 1;
        if (choice_id == "curfew") updated.flags["curfew"] = 1;
        if (choice_id == "seto-win") updated.flags["after_seto"] = 1;
        if (choice_id == "play-again") updated.flags["quick_game"] = 1;
        if (choice_id == "jono-win") updated.flags["after_jono"] = 1;
        if (choice_id == "cycle-jono") updated.flags["late_jono"] = 1;
        if (choice_id == "next-friend" && !progress.flags.contains("quick_game") && !progress.flags.contains("after_jono"))
            updated.flags["late_home"] = 1;
        if (choice_id == "festival-duel" || choice_id == "festival-pass") updated.flags["city_cursor"] = 2;
        if (!progress.flags.contains("company") && contains(progress.completed_node_ids,"native:story-v2:match7") &&
            (current->id=="native:story-v2:duel2" || current->id=="native:story-v2:duel3") &&
            progress.phase==CampaignPhase::Reward) {
            updated.flags[current->id.back()=='2' ? "late_v1" : "late_v2"] = 1;
        }
        // At five high mages F9 6D leads from the same labyrinth
        // directly to Seto's offer, bypassing the rescue duel.
        if (choice_id == "rescue" && high_mages(progress)<5) updated.flags["rescue"] = 1;
        if (choice_id == "return-with-teana") {
            updated.flags.erase("rescue");
            updated.flags["rescued"] = 1;
        }
        // Keep pre-exploration story-v2 slots on their existing map path.
        updated.flags.erase("arrival");
        // 1acd6e closes the rescue at the Hiding Card Shop map marker.
        // Do not play the old-ground introduction a second time.
        if (choice_id=="return-with-teana" && updated.flags.contains("egypt")) {
            updated.flags["arrival"] = 5;
            updated.flags["world_cursor"] = 0;
        }
        if (current->id=="native:story-v2:ruins" || choice_id=="guard-win") updated.flags["egypt"] = 1;
        if (choice_id=="guest-return") updated.flags["arrival"] = 6;
        if (choice_id=="guard-win") updated.flags["arrival"] = 1;
        if (choice_id=="search-room") {
            updated.flags["papyrus"] = 1;
            updated.flags["arrival"] = 2;
        }
        if (choice_id=="old-ground") {
            updated.flags["old_ground"] = 1;
            updated.flags["arrival"] = 3;
        }
        if (choice_id=="meet-shopkeeper") {
            updated.flags["shop_met"] = 1;
            updated.flags["arrival"] = 4;
            updated.flags["world_cursor"] = 0;
        }
        if (updated.flags.contains("egypt") && current->id=="native:story-v2:refuge") {
            if (choice_id=="friend-exit" || choice_id=="node:native:story-v2:temples")
                updated.flags["arrival"]=5;
            // The introductory pair uses the same post-duel scripts as
            // the other underground duels, not another invitation.
            if (choice_id=="node:native:story-v2:match19") updated.flags["company"]=1;
            if (choice_id=="node:native:story-v2:match20") updated.flags["company"]=2;
        }
        if (choice_id=="visit-refuge" && updated.flags.contains("egypt") &&
            (high_mages(progress)<2 || progress.flags.contains("rescued")))
            updated.flags["company"] = 1;
        if (choice_id=="friend-win") updated.flags["company"] += 5;
        if (choice_id=="friend-next" || choice_id=="friend-duel" || choice_id=="friend-exit") {
            const auto scene = underground_scene(progress);
            if (scene<=12) updated.flags["greetings"] |= 1<<(scene-1);
            if (choice_id=="friend-next") updated.flags["company"] = updated.flags.at("company")%5+1;
            if (choice_id=="friend-exit") updated.flags.erase("company");
        }
        if (choice_id=="visit-valley") {
            updated.flags["valley"] = !updated.flags.contains("egypt") ? 1 :
                updated.flags.contains("opened") ? 15 : updated.flags.contains("papyrus") ? 1 :
                updated.flags.contains("sadin") ? 12 : 8;
        }
        if (choice_id=="leave-passage") updated.flags["world_cursor"] = 8;
        // First overhead view after 1a8632 is Shrine of Glory.
        // Keep the saved cursor on reload and on ordinary city visits.
        if (choice_id=="world-map") updated.flags["world_cursor"] = 3;
        if (choice_id.starts_with("shop-guest") || choice_id=="guest-return" || choice_id=="guard-win" || choice_id=="search-room" ||
            choice_id=="old-ground" || choice_id=="visit-refuge") updated.flags["world_cursor"] = 0;
        if (current->id=="native:story-v2:temples") {
            // World ring in leftward camera order plus the Vast Shrine.
            constexpr int stops[] = {4,7,2,6,1,8,0,5};
            const auto offset = std::distance(choices.begin(),selected);
            if (offset>=0 && offset<8) updated.flags["world_cursor"] = stops[offset];
        }
        if (current->id=="native:story-v2:city") {
            updated.flags["city_cursor"] = std::distance(choices.begin(),selected);
        }
    }
    if (choice_id == "retry" || choice_id == "loaner") {
        if (choice_id == "loaner") updated.flags["loaner"] = 1;
        auto duel = create_node_duel(cache, updated, *current);
        if (!duel) {
            result.errors = std::move(duel.errors);
            return result;
        }
        updated.active_duel = std::move(*duel.value);
        updated.last_duel_result.reset();
        updated.phase = CampaignPhase::Duel;
        transition.to_node_id = current->id;
        transition.to_phase = CampaignPhase::Duel;
        ++updated.revision;
        progress = std::move(updated);
        result.value = std::move(transition);
        return result;
    }
    if (updated.phase == CampaignPhase::Story && !contains(updated.completed_node_ids, current->id)) {
        updated.completed_node_ids.push_back(current->id);
    }
    const auto* target = campaign_node(definition, selected->target_node_id);
    if (current->id=="native:story-v2:temples" && target->kind==CampaignNodeKind::Duel &&
        selected->kind==CampaignNodeKind::Story) {
        transition.to_node_id = current->id;
        transition.to_phase = progress.phase;
        result.value = std::move(transition);
        return result;
    }
    updated.current_node_id = target->id;
    if (!updated.flags.contains("egypt") && current->id=="native:story-v2:refuge" && target->id=="native:story-v2:temples" &&
        !contains(updated.completed_node_ids,target->id)) updated.flags["valley"] = 1;
    updated.active_duel.reset();
    updated.phase = phase_for_node(*target);
    if (target->kind == CampaignNodeKind::Duel) {
        auto duel = create_node_duel(cache, updated, *target);
        if (!duel) {
            result.errors = std::move(duel.errors);
            return result;
        }
        updated.active_duel = std::move(*duel.value);
    } else if (target->kind == CampaignNodeKind::Complete && !contains(updated.completed_node_ids, target->id)) {
        updated.completed_node_ids.push_back(target->id);
    }
    transition.to_node_id = target->id;
    transition.to_phase = updated.phase;
    transition.campaign_complete = updated.phase == CampaignPhase::Complete;
    ++updated.revision;
    progress = std::move(updated);
    result.value = std::move(transition);
    return result;
}

CampaignActionResult apply_campaign_action(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    CampaignProgress& progress,
    std::string_view action_id) {
    CampaignActionResult output;
    if (progress.phase != CampaignPhase::Duel || !progress.active_duel) {
        output.error = Error{"wrong_campaign_phase", "Campaign is not in an active duel"};
        return output;
    }
    auto action = parse_retail_action_id(*progress.active_duel, action_id);
    if (!action) {
        output.error = action.errors.empty() ? Error{"illegal_action", "Campaign duel action is illegal"} : action.errors.front();
        return output;
    }
    auto step = apply_retail_player_action(cache, *progress.active_duel, *action.value);
    output.accepted = step.accepted;
    output.error = step.error;
    output.events = std::move(step.events);
    output.opponent_actions = std::move(step.opponent_actions);
    output.opponent_looks = std::move(step.opponent_looks);
    if (!step.accepted) return output;
    ++progress.revision;
    if (progress.active_duel->result) output.transition = resolve_completed_duel(definition, progress);
    return output;
}

Status autoplay_campaign(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    CampaignProgress& progress,
    std::size_t maximum_steps) {
    Status status;
    if (progress.rematch) {
        add_error(status.errors,"rematch_active","Close Free Duel before resuming the story");
        return status;
    }
    for (std::size_t step = 0; step < maximum_steps; ++step) {
        if (progress.phase == CampaignPhase::Complete) return status;
        if (progress.phase == CampaignPhase::Story || progress.phase == CampaignPhase::Reward ||
            progress.phase == CampaignPhase::Failed) {
            const auto choices = available_campaign_choices(cache, definition, progress);
            auto choice = std::find_if(choices.begin(), choices.end(), [](const auto& value) { return value.unlocked; });
            // The first menu item in the Duel Ground is a repeatable social
            // loop. Let the deterministic smoke player take the exit on a win.
            if ((definition.id == "native:egypt-opening-v1" || definition.id == "native:story-v2") && progress.completed_duels > 0) {
                const auto exit = std::find_if(choices.begin(), choices.end(), [&](const auto& item) {
                    return item.unlocked && item.target_node_id == definition.id + ":festival";
                });
                if (exit != choices.end()) choice = exit;
            }
            if (definition.id == "native:story-v2") {
                if (progress.phase == CampaignPhase::Failed && choices.size()==2 && choices.back().id=="loaner") {
                    choice = choices.begin()+1;
                } else if (progress.current_node_id=="native:story-v2:match31" && choices.size()==2 && choices.front().id=="right") {
                    if (progress.flags.contains("junction") && progress.flags.at("junction")==1) ++choice;
                } else if (progress.current_node_id=="native:story-v2:city" && contains(progress.completed_node_ids,"native:story-v2:match7")) {
                    choice = choices.begin()+1;
                } else if (progress.flags.contains("after_seto") || progress.flags.contains("after_jono")) {
                    choice = choices.begin()+1;
                } else if (progress.flags.contains("company") && progress.phase==CampaignPhase::Story) {
                    choice = choices.end()-1;
                } else if (progress.flags.contains("valley")) {
                    const auto valley = progress.flags.at("valley");
                    if ((valley==8 || valley==12) && !progress.flags.contains("clue")) {
                        choice = std::find_if(choices.begin(),choices.end(),[](const auto& item) {return item.id=="ask-ruins";});
                    } else if (valley>=8 && valley<=14) choice = choices.end()-1;
                    else if (choices.size()==3) choice = choices.begin()+2;
                } else if (progress.current_node_id=="native:story-v2:temples" && !campaign_shrines_open(progress)) {
                    const auto goal = !progress.flags.contains("clue") || progress.flags.contains("papyrus")
                        ? "visit-valley" : !contains(progress.completed_node_ids,"native:story-v2:match18")
                        ? "palace-guard" : "search-room";
                    choice = std::find_if(choices.begin(),choices.end(),[&](const auto& item) {
                        return item.unlocked && item.id==goal;
                    });
                } else if (progress.current_node_id == "native:story-v2:temples") {
                    choice = std::find_if(choices.begin(), choices.end(), [&](const auto& item) {
                        return item.unlocked && item.id.starts_with("node:") &&
                               (item.kind == CampaignNodeKind::Duel || item.target_node_id == "native:story-v2:labyrinth");
                    });
                    if (choice==choices.end() && high_mages(progress)==5)
                        choice=std::find_if(choices.begin(),choices.end(),[](const auto& item) {
                            return item.unlocked && item.id=="visit-refuge";
                        });
                } else if (progress.current_node_id == "native:story-v2:shatter" ||
                           progress.current_node_id == "native:story-v2:plead") {
                    choice = std::find_if(choices.begin(), choices.end(), [](const auto& item) {
                        return item.unlocked && item.target_node_id == "native:story-v2:sleep";
                    });
                }
            }
            if (choice == choices.end()) {
                add_error(status.errors, "campaign_dead_end", "Campaign autoplay found no unlocked choice");
                return status;
            }
            const auto chosen = choose_campaign_choice(cache, definition, progress, choice->id);
            if (!chosen) {
                status.errors = chosen.errors;
                return status;
            }
            continue;
        }
        if (progress.phase == CampaignPhase::Duel) {
            if (!progress.active_duel) {
                add_error(status.errors, "missing_campaign_duel", "Campaign duel phase has no active duel");
                return status;
            }
            // The scripted loss cannot be reached by an invincible test
            // deck. After a win let the automated player pass its turns.
            // Interactive play never chooses an action here.
            if (progress.current_node_id=="native:story-v2:duel8" &&
                contains(progress.completed_node_ids,progress.current_node_id)) {
                if (!apply_campaign_action(cache,definition,progress,"end").accepted) {
                    add_error(status.errors,"campaign_pass","Unable to pass during the invasion");
                    return status;
                }
                continue;
            }
            const auto played = autoplay_retail_free_duel(cache, *progress.active_duel, maximum_steps);
            if (!played) {
                status.errors = played.errors;
                return status;
            }
            static_cast<void>(resolve_completed_duel(definition, progress));
            continue;
        }
    }
    add_error(status.errors, "campaign_step_limit", "Campaign autoplay exceeded its deterministic step limit at " + progress.current_node_id);
    return status;
}

std::vector<std::string> campaign_inventory(const CampaignProgress& progress) {
    auto cards=progress.starting_deck;
    for (const auto* more : {&progress.rewards,&progress.purchases,&progress.received})
        cards.insert(cards.end(),more->begin(),more->end());
    for (const auto& id : progress.given) {
        // Give away the newest copy, so older ones keep their place.
        const auto it=std::find(cards.rbegin(),cards.rend(),id);
        if (it!=cards.rend()) cards.erase(std::next(it).base());
    }
    return cards;
}

std::uint32_t duelist_code(const CampaignProgress& progress) {
    CampaignHasher code;
    code.add("duelist-code");
    code.add(progress.profile_name);
    code.number(progress.seed);
    for (const auto& id : progress.starting_deck) code.add(id);
    return code.low32();
}

namespace {
Status check_inventory(const RetailCache& cache, const CampaignProgress& progress,
                       const std::vector<std::string>& deck) {
    Status status;
    if (deck.size()!=40) {
        add_error(status.errors,"invalid_deck_size","Equip exactly 40 cards");
        return status;
    }
    std::map<std::string,std::size_t> inventory;
    for (const auto& id : campaign_inventory(progress)) ++inventory[id];
    for (const auto& id : deck) {
        const auto* card = cache.card(id);
        if (!card || !cache.content().playable(id) || inventory[id]==0) {
            add_error(status.errors,"missing_deck_card","This card is unavailable or not yet playable: "+id);
            return status;
        }
        --inventory[id];
    }
    return status;
}
} // namespace

Result<CampaignTransition> prepare_campaign_duel(
    const RetailCache& cache, const CampaignDefinition& definition, CampaignProgress& progress,
    std::string_view choice_id, const std::vector<std::string>& deck) {
    if (progress.campaign_id!="native:story-v2" || choice_id=="loaner" || progress.rematch)
        return save_error<CampaignTransition>("Not a player deck encounter");
    auto inventory=check_inventory(cache,progress,deck);
    if (!inventory) return {std::nullopt,std::move(inventory.errors)};
    auto updated=progress;
    if (deck!=(progress.equipped_deck.empty() ? progress.starting_deck : progress.equipped_deck))
        updated.equipped_deck=deck;
    auto result=choose_campaign_choice(cache,definition,updated,choice_id);
    if (!result) return result;
    if (updated.phase!=CampaignPhase::Duel || !updated.active_duel ||
        updated.active_duel->replay.starting_decks[0]!=deck)
        return save_error<CampaignTransition>("Choice did not begin a duel with the submitted deck");
    progress=std::move(updated);
    return result;
}

Status equip_campaign_deck(const RetailCache& cache, CampaignProgress& progress,
                           const std::vector<std::string>& deck) {
    if (progress.campaign_id!="native:story-v2" || progress.rematch || progress.active_duel ||
        (progress.phase!=CampaignPhase::Story && progress.phase!=CampaignPhase::Complete)) {
        Status status;
        add_error(status.errors,"deck_locked","Only edit a campaign deck outside a duel or result");
        return status;
    }
    auto status = check_inventory(cache,progress,deck);
    if (status) {
        progress.equipped_deck = deck;
        ++progress.revision;
    }
    return status;
}

std::vector<std::string> unlocked_opponents(const CampaignDefinition& definition, const CampaignProgress& progress) {
    std::vector<std::string> result;
    if (progress.campaign_id=="native:story-v2") result.push_back("retail:duelist:39");
    for (const auto& node : definition.nodes) {
        if (node.kind==CampaignNodeKind::Duel && contains(progress.completed_node_ids,node.id) &&
            !contains(result,node.opponent_id)) result.push_back(node.opponent_id);
    }
    std::sort(result.begin(),result.end());
    return result;
}

Status start_rematch(const RetailCache& cache, const CampaignDefinition& definition, CampaignProgress& progress,
                      std::string_view opponent) {
    Status status;
    if (progress.campaign_id!="native:story-v2" || progress.active_duel || progress.rematch ||
        (progress.phase!=CampaignPhase::Story && progress.phase!=CampaignPhase::Complete) ||
        !contains(unlocked_opponents(definition,progress),opponent)) {
        add_error(status.errors,"rematch_locked","Choose an unlocked opponent outside a battle");
        return status;
    }
    CampaignHasher seed;
    seed.number(progress.seed);
    seed.number(progress.revision);
    seed.add(opponent);
    auto duel=create_retail_free_duel_with_deck(cache,opponent,seed.low32(),
        progress.equipped_deck.empty() ? progress.starting_deck : progress.equipped_deck,"campaign:rematch");
    if (!duel) {
        status.errors=std::move(duel.errors);
        return status;
    }
    duel.value->drops=campaign_drops(progress);
    progress.rematch=std::move(duel.value);
    ++progress.revision;
    return status;
}

RetailFreeDuelStep play_rematch(const RetailCache& cache, CampaignProgress& progress, std::string_view action) {
    RetailFreeDuelStep step;
    if (!progress.rematch || progress.rematch->result) {
        step.error=Error{"inactive_rematch","No active rematch"};
        return step;
    }
    auto move=parse_retail_action_id(*progress.rematch,action);
    if (!move) {
        step.error=Error{"illegal_action","Invalid rematch action"};
        return step;
    }
    step=apply_retail_player_action(cache,*progress.rematch,*move.value);
    if (step.accepted) {
        ++progress.revision;
        const auto& result=progress.rematch->result;
        if (result) {
            auto& record=progress.flags[(result->winner==0 ? "free_win:" : "free_loss:")+progress.rematch->opponent_id];
            record=std::min<std::int64_t>(999,record+1);
        }
        if (result && result->winner==0 && !result->reward_card_id.empty()) {
            for (auto& id : result->prizes()) progress.rewards.push_back(std::move(id));
            if (progress.rematch->schema_version>=2) progress.flags["star_chips"]+=result->star_chips();
        }
    }
    return step;
}

Status leave_rematch(CampaignProgress& progress) {
    Status status;
    if (!progress.rematch) {
        add_error(status.errors,"inactive_rematch","No active Free Duel");
        return status;
    }
    progress.rematch.reset();
    ++progress.revision;
    return status;
}

Status exchange_password(const RetailCache& cache, CampaignProgress& progress, std::string_view password) {
    Status status;
    if (progress.campaign_id!="native:story-v2" || progress.active_duel || progress.rematch ||
        (progress.phase!=CampaignPhase::Story && progress.phase!=CampaignPhase::Complete)) {
        add_error(status.errors,"exchange_locked","Only exchange at a campaign checkpoint");
        return status;
    }
    // USA password overlay: test the one-use flag before the balance.
    // Check the imported code as a string so leading zeroes are significant.
    if (password.size()==8 && password.find_first_not_of("0123456789")==std::string_view::npos) {
        for (const auto& card : cache.cards()) {
            if (card.password!=password || !card.starchip_cost) continue;
            if (contains(progress.purchases,card.id)) {
                add_error(status.errors,"password_used","This password has already been entered");
            } else if (!progress.flags.contains("star_chips") || progress.flags.at("star_chips")<card.starchip_cost) {
                add_error(status.errors,"insufficient_chips","Not enough star chips");
            } else {
                progress.purchases.push_back(card.id);
                progress.flags.at("star_chips")-=card.starchip_cost;
                ++progress.revision;
            }
            return status;
        }
    }
    add_error(status.errors,"invalid_password","Unknown card password");
    return status;
}

// USA trade overlay 80182374. Player 1's cards move first, each to a chest
// that holds at most 250 copies. Cards in the deck are not on the page.
Status trade_campaign_cards(const RetailCache& cache, CampaignProgress& first, CampaignProgress& second,
                            const std::array<std::vector<std::string>,2>& offers) {
    Status status;
    std::array<CampaignProgress,2> after{first,second};
    for (const auto& save : after) {
        if (save.campaign_id!="native:story-v2") {
            add_error(status.errors,"trade_locked","Only story saves can trade");
            return status;
        }
    }
    if (first.content_hash!=second.content_hash) {
        add_error(status.errors,"trade_content","These saves use different card sets");
        return status;
    }
    if (duelist_code(first)==duelist_code(second)) {
        add_error(status.errors,"same_duelist","You cannot trade with the same duelist code");
        return status;
    }
    if (offers[0].empty() && offers[1].empty()) {
        add_error(status.errors,"empty_trade","Choose at least one card");
        return status;
    }
    std::array<std::map<std::string,std::size_t>,2> chest;
    for (std::size_t player=0;player<2;++player) {
        for (const auto& id : campaign_inventory(after[player])) ++chest[player][id];
        const auto& deck=after[player].equipped_deck.empty() ? after[player].starting_deck : after[player].equipped_deck;
        for (const auto& id : deck) {
            if (!chest[player][id]) {
                add_error(status.errors,"invalid_deck","A deck does not match its save");
                return status;
            }
            --chest[player][id];
        }
    }
    const auto cancel=[](std::vector<std::string>& log,const std::string& id) {
        const auto it=std::find(log.rbegin(),log.rend(),id);
        if (it==log.rend()) return false;
        log.erase(std::next(it).base());
        return true;
    };
    // Both offers were made from the chests as they were shown.
    for (std::size_t player=0;player<2;++player) {
        std::map<std::string,std::size_t> offered;
        if (offers[player].size()>kTradeLimit) {
            add_error(status.errors,"trade_limit","Trade up to 10 cards at a time");
            return status;
        }
        for (const auto& id : offers[player]) {
            if (!cache.card(id) || ++offered[id]>chest[player][id]) {
                add_error(status.errors,"missing_trade_card","This card is not in the chest: "+id);
                return status;
            }
        }
    }
    for (std::size_t player=0;player<2;++player) {
        auto& giver=after[player];
        auto& taker=after[1-player];
        for (const auto& id : offers[player]) {
            --chest[player][id];
            if (!cancel(giver.received,id)) giver.given.push_back(id);
            auto& held=chest[1-player][id];
            if (held>=kChestLimit) continue;
            ++held;
            if (!cancel(taker.given,id)) taker.received.push_back(id);
        }
    }
    ++after[0].revision;
    ++after[1].revision;
    first=std::move(after[0]);
    second=std::move(after[1]);
    return status;
}

std::string serialize_campaign(const CampaignProgress& progress) {
    std::ostringstream out;
    out << "FMCORE_CAMPAIGN " << progress.schema_version << '\n';
    out << "profile " << hex_encode(progress.profile_name) << '\n';
    out << "campaign " << hex_encode(progress.campaign_id) << ' ' << hex_encode(progress.campaign_hash) << '\n';
    out << "locks " << hex_encode(progress.source_bin_sha256) << ' ' << hex_encode(progress.payload_sha256) << ' '
        << hex_encode(progress.content_hash) << '\n';
    out << "provenance " << hex_encode(progress.seed_provenance) << ' '
        << hex_encode(progress.starting_deck_source_status) << ' '
        << hex_encode(progress.starting_deck_provenance) << '\n';
    write_strings(out, "starting_deck", progress.starting_deck);
    out << "state " << progress.seed << ' ' << static_cast<unsigned>(progress.phase) << ' '
        << progress.revision << ' ' << hex_encode(progress.current_node_id) << ' ' << progress.completed_duels << '\n';
    write_strings(out, "completed", progress.completed_node_ids);
    write_strings(out, "rewards", progress.rewards);
    out << "flags " << progress.flags.size() << '\n';
    for (const auto& [id, value] : progress.flags) out << "flag " << hex_encode(id) << ' ' << value << '\n';
    out << "attempts " << progress.duel_attempts.size() << '\n';
    for (const auto& [id, value] : progress.duel_attempts) out << "attempt " << hex_encode(id) << ' ' << value << '\n';
    out << "has_last " << (progress.last_duel_result ? 1 : 0) << '\n';
    if (progress.last_duel_result) {
        const auto& result = *progress.last_duel_result;
        out << "last " << static_cast<int>(result.winner) << ' ' << hex_encode(result.rank) << ' '
            << hex_encode(result.reward_card_id) << ' ' << hex_encode(result.reward_name) << ' '
            << result.turns << ' ' << result.recorded_actions << '\n';
    }
    out << "has_duel " << (progress.active_duel ? 1 : 0) << '\n';
    if (progress.active_duel) out << "duel " << hex_encode(serialize_retail_free_duel(*progress.active_duel)) << '\n';
    if (!progress.equipped_deck.empty()) write_strings(out,"equipped",progress.equipped_deck);
    if (!progress.purchases.empty()) write_strings(out,"purchases",progress.purchases);
    if (!progress.received.empty()) write_strings(out,"received",progress.received);
    if (!progress.given.empty()) write_strings(out,"given",progress.given);
    if (progress.rematch) out << "rematch " << hex_encode(serialize_retail_free_duel(*progress.rematch)) << '\n';
    out << "END\n";
    return out.str();
}

Result<CampaignProgress> deserialize_campaign(
    const RetailCache& cache,
    const CampaignDefinition& definition,
    std::string_view bytes) {
    Reader reader(bytes);
    CampaignProgress progress;
    unsigned phase = 0;
    unsigned has_last = 0;
    unsigned has_duel = 0;
    if (!reader.label("FMCORE_CAMPAIGN") || !reader.number(progress.schema_version) || progress.schema_version != kSchemaVersion ||
        !reader.label("profile") || !reader.text(progress.profile_name) ||
        !reader.label("campaign") || !reader.text(progress.campaign_id) || !reader.text(progress.campaign_hash) ||
        !reader.label("locks") || !reader.text(progress.source_bin_sha256) || !reader.text(progress.payload_sha256) || !reader.text(progress.content_hash) ||
        !reader.label("provenance") || !reader.text(progress.seed_provenance) ||
        !reader.text(progress.starting_deck_source_status) || !reader.text(progress.starting_deck_provenance) ||
        !read_strings(reader, "starting_deck", progress.starting_deck) ||
        !reader.label("state") || !reader.number(progress.seed) || !reader.number(phase) || phase > static_cast<unsigned>(CampaignPhase::Failed) ||
        !reader.number(progress.revision) || !reader.text(progress.current_node_id) || !reader.number(progress.completed_duels) ||
        !read_strings(reader, "completed", progress.completed_node_ids) ||
        !read_strings(reader, "rewards", progress.rewards)) {
        return save_error<CampaignProgress>("Malformed campaign header or state");
    }
    progress.phase = static_cast<CampaignPhase>(phase);
    std::size_t flag_count = 0;
    if (!reader.label("flags") || !reader.count(flag_count)) return save_error<CampaignProgress>("Malformed campaign flags");
    for (std::size_t index = 0; index < flag_count; ++index) {
        std::string id;
        std::int64_t value = 0;
        if (!reader.label("flag") || !reader.text(id) || !reader.number(value) || !progress.flags.emplace(id, value).second) {
            return save_error<CampaignProgress>("Malformed or duplicate campaign flag");
        }
    }
    std::size_t attempt_count = 0;
    if (!reader.label("attempts") || !reader.count(attempt_count)) return save_error<CampaignProgress>("Malformed campaign attempts");
    for (std::size_t index = 0; index < attempt_count; ++index) {
        std::string id;
        std::size_t value = 0;
        if (!reader.label("attempt") || !reader.text(id) || !reader.number(value) || !progress.duel_attempts.emplace(id, value).second) {
            return save_error<CampaignProgress>("Malformed or duplicate campaign attempt");
        }
    }
    if (!reader.label("has_last") || !reader.number(has_last) || has_last > 1U) return save_error<CampaignProgress>("Malformed campaign result marker");
    if (has_last != 0U) {
        RetailFreeDuelResult result;
        int winner = -1;
        if (!reader.label("last") || !reader.number(winner) || winner < 0 || winner > 1 || !reader.text(result.rank) ||
            !reader.text(result.reward_card_id) || !reader.text(result.reward_name) || !reader.number(result.turns) || !reader.number(result.recorded_actions)) {
            return save_error<CampaignProgress>("Malformed campaign last-duel result");
        }
        result.winner = static_cast<std::int8_t>(winner);
        progress.last_duel_result = std::move(result);
    }
    if (!reader.label("has_duel") || !reader.number(has_duel) || has_duel > 1U) return save_error<CampaignProgress>("Malformed campaign duel marker");
    if (has_duel != 0U) {
        std::string duel_bytes;
        if (!reader.label("duel") || !reader.text(duel_bytes)) return save_error<CampaignProgress>("Malformed embedded campaign duel");
        auto duel = deserialize_retail_free_duel(cache, duel_bytes);
        if (!duel) {
            Result<CampaignProgress> result;
            result.errors = std::move(duel.errors);
            return result;
        }
        progress.active_duel = std::move(*duel.value);
    }
    bool end=reader.label("END");
    if (!end && reader.last_label_is("equipped")) {
        std::size_t size = 0;
        if (!reader.count(size) || size!=40) return save_error<CampaignProgress>("Invalid equipped deck");
        progress.equipped_deck.resize(size);
        for (auto& card : progress.equipped_deck) {
            if (!reader.text(card)) return save_error<CampaignProgress>("Invalid equipped card");
        }
        end=reader.label("END");
    }
    std::uint64_t spent=0;
    if (!end && reader.last_label_is("purchases")) {
        std::size_t count=0;
        if (progress.campaign_id!="native:story-v2" ||
            !reader.count(count) || !count || count>cache.cards().size() || !progress.flags.contains("star_chips"))
            return save_error<CampaignProgress>("Invalid password record");
        for (std::size_t i=0;i<count;++i) {
            std::string id;
            if (!reader.text(id) || !id.starts_with("retail:") || contains(progress.purchases,id))
                return save_error<CampaignProgress>("Invalid or duplicate password card");
            const auto* card=cache.card(id);
            if (!card || card->password.size()!=8 || !card->starchip_cost)
                return save_error<CampaignProgress>("Unavailable password card");
            spent+=card->starchip_cost;
            progress.purchases.push_back(id);
        }
        end=reader.label("END");
    }
    for (auto [label,cards] : {std::pair{"received",&progress.received},std::pair{"given",&progress.given}}) {
        if (end || !reader.last_label_is(label)) continue;
        std::size_t count=0;
        if (progress.campaign_id!="native:story-v2" || !reader.count(count) || !count)
            return save_error<CampaignProgress>("Invalid trade record");
        for (std::size_t i=0;i<count;++i) {
            std::string id;
            if (!reader.text(id) || !cache.card(id)) return save_error<CampaignProgress>("Invalid traded card");
            cards->push_back(std::move(id));
        }
        end=reader.label("END");
    }
    if (!end) {
        std::string duel;
        if (!reader.last_label_is("rematch") || !reader.text(duel) || !reader.label("END"))
            return save_error<CampaignProgress>("Missing campaign terminator");
        auto session=deserialize_retail_free_duel(cache,duel);
        if (!session) return save_error<CampaignProgress>("Invalid rematch replay");
        progress.rematch=std::move(session.value);
    }
    if (!reader.finished()) return save_error<CampaignProgress>("Malformed campaign terminator");

    // The result line only names the first card. The duel has all of them.
    if (progress.last_duel_result && progress.active_duel && progress.active_duel->result)
        progress.last_duel_result->spoils=progress.active_duel->result->spoils;

    const auto validation = validate_campaign_definition(cache, definition);
    if (!validation) {
        Result<CampaignProgress> result;
        result.errors = validation.errors;
        return result;
    }
    if (progress.flags.contains("drops") && (progress.flags.at("drops")<1 ||
        progress.flags.at("drops")>static_cast<std::int64_t>(kMaximumDrops)))
        return save_error<CampaignProgress>("Invalid number of cards for each win");
    // A duel from before the choice existed ends under its own rule.
    for (const auto* duel : {&progress.active_duel,&progress.rematch})
        if (*duel && (*duel)->drops && (*duel)->drops!=campaign_drops(progress))
            return save_error<CampaignProgress>("A duel does not match the cards for each win");
    if (progress.profile_name.empty() || progress.campaign_id != definition.id ||
        progress.campaign_hash != compute_campaign_hash(definition)) {
        return save_error<CampaignProgress>("Campaign profile or definition lock changed");
    }
    if (progress.source_bin_sha256 != cache.source_bin_sha256() || progress.payload_sha256 != cache.payload_sha256() ||
        progress.content_hash != cache.content().content_hash()) {
        return save_error<CampaignProgress>("Campaign retail content locks changed");
    }
    if (progress.seed_provenance.empty() || progress.starting_deck_source_status.empty() ||
        progress.starting_deck_provenance.empty() || progress.starting_deck.size() != 40U) {
        return save_error<CampaignProgress>("Campaign New Game deck provenance is missing or malformed");
    }
    for (const auto& id : progress.starting_deck) {
        const auto* card = cache.card(id);
        if (!card || !cache.content().playable(id)) {
            return save_error<CampaignProgress>("Campaign New Game deck is unavailable to the current native ruleset");
        }
    }
    const auto* current = current_campaign_node(definition, progress);
    if (!current) return save_error<CampaignProgress>("Campaign current node is missing");
    std::set<std::string, std::less<>> completed;
    std::size_t completed_duels = 0;
    for (const auto& id : progress.completed_node_ids) {
        const auto* node = campaign_node(definition, id);
        if (!node || !completed.insert(id).second) return save_error<CampaignProgress>("Campaign completed-node list is invalid");
        if (node->kind == CampaignNodeKind::Duel) ++completed_duels;
    }
    if (completed_duels != progress.completed_duels) return save_error<CampaignProgress>("Campaign completed-duel count is inconsistent");
    for (const auto& reward : progress.rewards) {
        if (!cache.card(reward)) return save_error<CampaignProgress>("Campaign reward references missing card");
    }
    for (const auto& [node_id, attempts] : progress.duel_attempts) {
        const auto* node = campaign_node(definition, node_id);
        if (!node || node->kind != CampaignNodeKind::Duel || attempts == 0U) return save_error<CampaignProgress>("Campaign attempt map is invalid");
    }
    if (!progress.given.empty()) {
        // A card can only be given away once per copy that was obtained.
        std::map<std::string,std::size_t> owned;
        for (const auto* cards : {&progress.starting_deck,&progress.rewards,&progress.purchases,&progress.received})
            for (const auto& id : *cards) ++owned[id];
        for (const auto& id : progress.given)
            if (!owned[id]--) return save_error<CampaignProgress>("Trade record exceeds the collection");
    }
    // Cards in the deck cannot be traded away.
    if (progress.equipped_deck.empty() && !progress.given.empty() &&
        !check_inventory(cache,progress,progress.starting_deck))
        return save_error<CampaignProgress>("Starting deck exceeds campaign inventory");
    const auto* expected_deck = &progress.starting_deck;
    if (!progress.equipped_deck.empty()) {
        if (progress.campaign_id!="native:story-v2" || !check_inventory(cache,progress,progress.equipped_deck))
            return save_error<CampaignProgress>("Equipped deck exceeds campaign inventory");
        expected_deck = &progress.equipped_deck;
    }
    const auto unlocked=unlocked_opponents(definition,progress);
    for (const auto& [key,count] : progress.flags) {
        if (!key.starts_with("free_win:") && !key.starts_with("free_loss:")) continue;
        if (count<1 || count>999 || progress.campaign_id!="native:story-v2" ||
            !contains(unlocked,key.substr(key.find(':')+1)))
            return save_error<CampaignProgress>("Invalid Free Duel record");
    }
    if (progress.rematch && (progress.campaign_id!="native:story-v2" || progress.active_duel ||
        (progress.phase!=CampaignPhase::Story && progress.phase!=CampaignPhase::Complete) ||
        (progress.rematch->opponent_id=="retail:duelist:39" && progress.rematch->replay.starting_decks[1]!=*expected_deck) ||
        progress.rematch->player_template_id!="campaign:rematch" ||
        progress.rematch->replay.starting_decks[0]!=*expected_deck ||
        !contains(unlocked,progress.rematch->opponent_id)))
        return save_error<CampaignProgress>("Invalid rematch opponent or deck");
    std::vector<std::string> loaner;
    if (progress.campaign_id == "native:story-v2" && progress.flags.contains("loaner")) {
        if (!progress.active_duel || progress.flags.at("loaner")!=1 || !progress.duel_attempts.contains(current->id) ||
            progress.duel_attempts.at(current->id)<2 || progress.active_duel->player_template_id!="campaign:loaner")
            return save_error<CampaignProgress>("Invalid campaign loaner marker");
        auto deck = generate_retail_weighted_deck(cache,current->opponent_id,
            duel_seed(progress,*current,progress.duel_attempts.at(current->id)) ^ 0x4c4f414eU);
        if (!deck) return save_error<CampaignProgress>("Missing loaner pool");
        loaner = std::move(*deck.value);
        expected_deck = &loaner;
    }
    int social = 0;
    if (progress.flags.contains("star_chips") && (progress.flags.at("star_chips")<0 ||
        spent+static_cast<std::uint64_t>(progress.flags.at("star_chips"))>5ULL*progress.rewards.size()))
        return save_error<CampaignProgress>("Invalid star chip balance");
    for (const auto* flag : {"after_seto","quick_game","after_jono","late_jono","late_home"}) {
        if (!progress.flags.contains(flag)) continue;
        const auto* expected = progress.flags.contains("late_home") ? "native:story-v2:return" : "native:story-v2:teana";
        if (++social>1 || progress.flags.at(flag)!=1 || current->id!=expected ||
            (progress.flags.contains("late_jono") && !completed.contains("native:story-v2:v3") && !progress.flags.contains("late_v2")) ||
            !completed.contains("native:story-v2:match7") ||
            (progress.flags.contains("after_jono") && !completed.contains("native:story-v2:match3")))
            return save_error<CampaignProgress>("Invalid evening duel checkpoint");
    }
    if (progress.flags.contains("curfew") && (progress.flags.at("curfew")!=1 ||
        current->id!="native:story-v2:palace" || completed.contains("native:story-v2:festival") ||
        completed.contains("native:story-v2:duel0") || completed.contains("native:story-v2:match7")))
        return save_error<CampaignProgress>("Invalid palace choice");
    for (const auto* flag : {"late_v1","late_v2"}) {
        if (progress.flags.contains(flag) && (progress.flags.at(flag)!=1 || !completed.contains("native:story-v2:match7") ||
            !completed.contains(flag[6]=='1' ? "native:story-v2:duel2" : "native:story-v2:duel3")))
            return save_error<CampaignProgress>("Invalid evening rematch");
    }
    if (progress.flags.contains("council_seen") &&
        (progress.campaign_id!="native:story-v2" || progress.flags.at("council_seen")!=1 ||
         !completed.contains("native:story-v2:festival") || !completed.contains("native:story-v2:shrine")))
        return save_error<CampaignProgress>("Invalid shrine council checkpoint");
    if (progress.flags.contains("rescue") &&
        (progress.flags.at("rescue") != 1 || progress.flags.contains("rescued") ||
         (current->id!="native:story-v2:match31" && current->id!="native:story-v2:match32") ||
         high_mages(progress)<2 || high_mages(progress)>=5))
        return save_error<CampaignProgress>("Invalid rescue checkpoint");
    if (progress.flags.contains("rescued") &&
        (progress.flags.at("rescued") != 1 || !completed.contains("native:story-v2:match32")))
        return save_error<CampaignProgress>("Invalid rescue completion");
    if (progress.flags.contains("offer") && (progress.flags.at("offer")!=1 ||
        current->id!="native:story-v2:match31" || progress.phase!=CampaignPhase::Reward ||
        high_mages(progress)!=5 || !progress.flags.contains("junction") || progress.flags.at("junction")!=3))
        return save_error<CampaignProgress>("Invalid secret passage choice");
    const bool exploration = progress.flags.contains("egypt");
    const bool has_map = progress.flags.contains("papyrus");
    const bool opened = progress.flags.contains("opened");
    for (const auto* flag : {"egypt","sadin","clue","papyrus","opened","shop_met","old_ground"}) {
        if (progress.flags.contains(flag) && (!exploration || progress.flags.at(flag)!=1 ||
            progress.campaign_id!="native:story-v2" || !completed.contains("native:story-v2:ruins")))
            return save_error<CampaignProgress>("Invalid exploration flag");
    }
    if ((has_map && (!progress.flags.contains("clue") || !completed.contains("native:story-v2:match18"))) ||
        (opened && !has_map)) return save_error<CampaignProgress>("Invalid papyrus checkpoint");
    if (progress.flags.contains("arrival")) {
        auto arrival = progress.flags.at("arrival");
        if (!exploration || progress.phase!=CampaignPhase::Story || arrival<1 || arrival>6 ||
            current->id!=(arrival==3 ? "native:story-v2:refuge" : "native:story-v2:temples") ||
            (arrival==4 && !progress.flags.contains("shop_met")) ||
            (arrival==5 && !completed.contains("native:story-v2:refuge")) ||
            (arrival==6 && std::none_of(completed.begin(),completed.end(),[](const auto& id) {
                return id.starts_with("native:story-v2:guest");
            })) ||
            (arrival==1 && !completed.contains("native:story-v2:match18")) ||
            (arrival==2 && !has_map) || progress.flags.contains("valley"))
            return save_error<CampaignProgress>("Invalid return to Egypt");
    }
    if (progress.flags.contains("greetings") && (!exploration || progress.flags.at("greetings")<0 ||
        progress.flags.at("greetings")>4095)) return save_error<CampaignProgress>("Invalid greetings");
    if (progress.flags.contains("company")) {
        const auto who = progress.flags.at("company");
        if (!exploration || who<1 || who>9 || progress.flags.contains("arrival") || progress.flags.contains("valley") ||
            (progress.phase==CampaignPhase::Story ? current->id!="native:story-v2:refuge" :
                who>4 || current->id!="native:story-v2:"+std::string(underground_duels[who-1])) ||
            (who>5 && !completed.contains("native:story-v2:"+std::string(underground_duels[who-6]))))
            return save_error<CampaignProgress>("Invalid underground conversation");
    }
    if (progress.flags.contains("drawing") && (!opened || progress.flags.at("drawing")!=1 ||
        !progress.flags.contains("valley"))) return save_error<CampaignProgress>("Invalid drawing checkpoint");
    if (progress.flags.contains("valley")) {
        const auto scene = progress.flags.at("valley");
        const bool first_chamber=(scene>=3 && scene<=7) || scene==21 || scene==22;
        if ((progress.flags.contains("drawing") && !first_chamber) ||
            (scene>=21 && !progress.flags.contains("drawing")) ||
            current->id!="native:story-v2:temples" || progress.phase!=CampaignPhase::Story ||
            scene<1 || scene>(exploration ? 22 : 7) ||
            (exploration && ((scene==1 && (!has_map || opened)) ||
            (scene>=8 && scene<=14 && has_map) || (scene==17 && !has_map) ||
            (((scene>=15 && scene!=17) || (scene>=2 && scene<=7)) && !opened))))
            return save_error<CampaignProgress>("Invalid valley checkpoint");
    }
    if (progress.flags.contains("junction") &&
        (current->id!="native:story-v2:match31" || progress.flags.at("junction")< -1 ||
         progress.flags.at("junction")>3 || (progress.flags.at("junction") && progress.phase!=CampaignPhase::Reward)))
        return save_error<CampaignProgress>("Invalid labyrinth junction");
    if (progress.flags.contains("maze_wins") || (progress.flags.contains("junction") && progress.flags.at("junction")==-1)) {
        if (!progress.flags.contains("maze_wins") || progress.flags.at("maze_wins")<1 ||
            progress.flags.at("maze_wins")>5 || current->id!="native:story-v2:match31" ||
            !completed.contains(current->id) || !progress.duel_attempts.contains(current->id) ||
            static_cast<std::size_t>(progress.flags.at("maze_wins"))>progress.duel_attempts.at(current->id))
            return save_error<CampaignProgress>("Invalid labyrinth victories");
    }
    if (progress.flags.contains("world_cursor") &&
        (progress.campaign_id!="native:story-v2" || progress.flags.at("world_cursor")<0 ||
         progress.flags.at("world_cursor")>8))
        return save_error<CampaignProgress>("Invalid world map position");
    if (progress.campaign_id=="native:story-v2" && progress.flags.contains("city_cursor") &&
        (progress.flags.at("city_cursor")<0 || progress.flags.at("city_cursor")>=5))
        return save_error<CampaignProgress>("Invalid city destination");
    if (progress.phase == CampaignPhase::Duel) {
        if (current->kind != CampaignNodeKind::Duel || !progress.active_duel || progress.active_duel->result ||
            progress.active_duel->opponent_id != current->opponent_id ||
            progress.active_duel->replay.starting_decks[0] != *expected_deck) {
            return save_error<CampaignProgress>("Campaign active duel does not match its node");
        }
    } else if (progress.phase == CampaignPhase::Reward || progress.phase == CampaignPhase::Failed) {
        const auto expected_winner = progress.phase == CampaignPhase::Reward ? 0 : 1;
        if (current->kind != CampaignNodeKind::Duel || !progress.active_duel || !progress.active_duel->result ||
            progress.active_duel->result->winner != expected_winner || !progress.last_duel_result ||
            *progress.last_duel_result != *progress.active_duel->result ||
            progress.active_duel->replay.starting_decks[0] != *expected_deck) {
            return save_error<CampaignProgress>("Campaign resolved duel state is inconsistent");
        }
    } else if (progress.active_duel) {
        return save_error<CampaignProgress>("Campaign has an active duel outside a duel phase");
    }
    if (progress.phase == CampaignPhase::Story && current->kind != CampaignNodeKind::Story) {
        return save_error<CampaignProgress>("Campaign story phase has the wrong node kind");
    }
    if (progress.phase == CampaignPhase::Complete && current->kind != CampaignNodeKind::Complete) {
        return save_error<CampaignProgress>("Campaign completion phase has the wrong node kind");
    }
    Result<CampaignProgress> result;
    result.value = std::move(progress);
    return result;
}

}  // namespace fmcore
