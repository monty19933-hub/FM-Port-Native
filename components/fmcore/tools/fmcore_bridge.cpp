#include "fmcore/fmcore.hpp"
#include "../../platform/native_io.hpp"

#include <algorithm>
#include <array>
#include <charconv>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <iterator>
#include <numeric>
#include <optional>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

namespace {

std::string json_string(std::string_view value) {
    std::ostringstream out;
    out << '"';
    for (const unsigned char byte : value) {
        switch (byte) {
        case '"': out << "\\\""; break;
        case '\\': out << "\\\\"; break;
        case '\b': out << "\\b"; break;
        case '\f': out << "\\f"; break;
        case '\n': out << "\\n"; break;
        case '\r': out << "\\r"; break;
        case '\t': out << "\\t"; break;
        default:
            if (byte < 0x20U) {
                constexpr char hex[] = "0123456789abcdef";
                out << "\\u00" << hex[(byte >> 4U) & 0x0fU] << hex[byte & 0x0fU];
            } else {
                out << static_cast<char>(byte);
            }
        }
    }
    out << '"';
    return out.str();
}

std::string string_array(const std::vector<std::string>& values) {
    std::ostringstream out;
    out << '[';
    for (std::size_t index = 0; index < values.size(); ++index) {
        if (index != 0U) out << ',';
        out << json_string(values[index]);
    }
    out << ']';
    return out.str();
}

std::string event_name(fmcore::EventType type) {
    switch (type) {
    case fmcore::EventType::CardPlayed: return "card_played";
    case fmcore::EventType::AttackDeclared: return "attack_declared";
    case fmcore::EventType::MonsterDestroyed: return "monster_destroyed";
    case fmcore::EventType::LifePointsChanged: return "life_points_changed";
    case fmcore::EventType::CardsDrawn: return "cards_drawn";
    case fmcore::EventType::TurnEnded: return "turn_ended";
    case fmcore::EventType::MatchEnded: return "match_ended";
    case fmcore::EventType::PositionChanged: return "position_changed";
    }
    return "unknown";
}

std::string guardian_name(fmcore::GuardianStar star) {
    switch (star) {
    case fmcore::GuardianStar::None: return "none";
    case fmcore::GuardianStar::Sun: return "sun";
    case fmcore::GuardianStar::Moon: return "moon";
    case fmcore::GuardianStar::Venus: return "venus";
    case fmcore::GuardianStar::Mercury: return "mercury";
    case fmcore::GuardianStar::Mars: return "mars";
    case fmcore::GuardianStar::Jupiter: return "jupiter";
    case fmcore::GuardianStar::Saturn: return "saturn";
    case fmcore::GuardianStar::Uranus: return "uranus";
    case fmcore::GuardianStar::Pluto: return "pluto";
    case fmcore::GuardianStar::Neptune: return "neptune";
    }
    return "unknown";
}

void print_error(std::string_view code, std::string_view message) {
    std::cout << "{\"schema\":\"fmcore.bridge.v1\",\"ok\":false,\"error\":{\"code\":"
              << json_string(code) << ",\"message\":" << json_string(message) << "}}\n";
}

void print_manifest_errors(const std::vector<fmcore::Error>& errors) {
    std::cout << "{\"schema\":\"fmcore.manifest-validation.v1\",\"ok\":false,\"errors\":[";
    for (std::size_t index = 0U; index < errors.size(); ++index) {
        if (index != 0U) std::cout << ',';
        std::cout << "{\"code\":" << json_string(errors[index].code)
                  << ",\"message\":" << json_string(errors[index].message) << '}';
    }
    std::cout << "]}\n";
}

void print_retail_errors(std::string_view schema, const std::vector<fmcore::Error>& errors) {
    std::cout << "{\"schema\":" << json_string(schema) << ",\"ok\":false,\"errors\":[";
    for (std::size_t index = 0U; index < errors.size(); ++index) {
        if (index != 0U) std::cout << ',';
        std::cout << "{\"code\":" << json_string(errors[index].code)
                  << ",\"message\":" << json_string(errors[index].message) << '}';
    }
    std::cout << "]}\n";
}

std::string read_file(std::string_view path) {
    std::ifstream input(fmplatform::path_from_utf8(path), std::ios::binary);
    if (!input) throw std::runtime_error("cannot open manifest file '" + std::string(path) + "'");
    return {
        std::istreambuf_iterator<char>(input),
        std::istreambuf_iterator<char>()
    };
}

std::uint32_t parse_seed(std::string_view text) {
    std::uint64_t parsed = 0;
    const auto result = std::from_chars(text.data(), text.data() + text.size(), parsed, 10);
    if (result.ec != std::errc{} || result.ptr != text.data() + text.size() ||
        parsed > 0xffffffffULL) {
        throw std::invalid_argument("seed must be a decimal unsigned 32-bit integer");
    }
    return static_cast<std::uint32_t>(parsed);
}

int draft_preview(std::uint32_t seed) {
    auto loaded = fmcore::load_content({fmcore::make_original_sample_pack()});
    if (!loaded) {
        print_error("content_load_failed", loaded.errors.empty() ? "unknown content error" : loaded.errors.front().message);
        return 2;
    }
    constexpr std::string_view mode_id = "mod:fmcore-sample:draft-gauntlet";
    auto created = fmcore::create_draft_gauntlet(*loaded.value, mode_id, seed);
    if (!created) {
        print_error("draft_create_failed", created.errors.empty() ? "unknown draft error" : created.errors.front().message);
        return 2;
    }

    auto draft = std::move(*created.value);
    const auto* mode = loaded.value->mode(mode_id);
    if (mode == nullptr) {
        print_error("mode_missing", "the sample Draft Gauntlet mode disappeared after content validation");
        return 2;
    }
    std::vector<std::vector<std::string>> offers;
    std::vector<std::vector<std::string>> selected;
    while (draft.stage == fmcore::DraftStage::Drafting) {
        offers.push_back(draft.current_offer);
        const std::vector<std::size_t> picks = {0U, 1U, 2U, 3U};
        std::vector<std::string> selected_cards;
        for (const auto index : picks) selected_cards.push_back(draft.current_offer[index]);
        selected.push_back(std::move(selected_cards));
        const auto status = fmcore::choose_draft_cards(*loaded.value, draft, picks);
        if (!status) {
            print_error("draft_pick_failed", status.errors.empty() ? "unknown pick error" : status.errors.front().message);
            return 2;
        }
    }

    auto config = fmcore::draft_match_config(*loaded.value, draft);
    if (!config) {
        print_error("match_config_failed", config.errors.empty() ? "unknown match configuration error" : config.errors.front().message);
        return 2;
    }
    auto match = fmcore::create_match(*loaded.value, *config.value);
    if (!match) {
        print_error("match_create_failed", match.errors.empty() ? "unknown match error" : match.errors.front().message);
        return 2;
    }

    const auto initial_hash = fmcore::state_hash(*match.value);
    const auto actions = fmcore::legal_actions(*match.value);
    const auto action_it = std::find_if(actions.begin(), actions.end(), [](const fmcore::Action& action) {
        return action.type == fmcore::ActionType::Play;
    });
    if (action_it == actions.end()) {
        print_error("no_play_action", "the deterministic opening state exposed no playable card");
        return 2;
    }
    const auto action = *action_it;
    auto replay = fmcore::begin_replay(*loaded.value, *match.value);
    const auto action_result = fmcore::apply_and_record(*match.value, action, replay);
    if (!action_result.accepted) {
        print_error("action_rejected", action_result.error ? action_result.error->message : "unknown action rejection");
        return 2;
    }
    const auto replay_check = fmcore::verify_replay(*loaded.value, replay);
    const auto save = fmcore::save_draft("bridge-preview", *loaded.value, draft);
    const auto save_wire = fmcore::serialize_save(save);
    const auto save_round_trip = fmcore::deserialize_save(save_wire);

    std::ostringstream out;
    out << "{\"schema\":\"fmcore.bridge.v1\",\"ok\":true"
        << ",\"engine_version\":" << json_string(fmcore::kEngineVersion)
        << ",\"mode_id\":" << json_string(mode_id)
        << ",\"seed\":" << seed
        << ",\"content_hash\":" << json_string(loaded.value->content_hash())
        << ",\"encounters\":" << string_array(mode->encounter_ids)
        << ",\"pack_locks\":[";
    for (std::size_t index = 0; index < loaded.value->pack_locks().size(); ++index) {
        if (index != 0U) out << ',';
        const auto& lock = loaded.value->pack_locks()[index];
        out << "{\"id\":" << json_string(lock.id)
            << ",\"version\":" << json_string(lock.version)
            << ",\"content_hash\":" << json_string(lock.content_hash) << '}';
    }
    out << "],\"draft\":{\"pack_count\":" << offers.size()
        << ",\"cards_per_pack\":5,\"picks_per_pack\":4"
        << ",\"deck_size\":" << draft.deck.size()
        << ",\"rng_state\":" << draft.rng_state
        << ",\"rng_calls\":" << draft.rng_calls
        << ",\"offers\":[";
    for (std::size_t index = 0; index < offers.size(); ++index) {
        if (index != 0U) out << ',';
        out << string_array(offers[index]);
    }
    out << "],\"selected\":[";
    for (std::size_t index = 0; index < selected.size(); ++index) {
        if (index != 0U) out << ',';
        out << string_array(selected[index]);
    }
    out << "],\"deck\":" << string_array(draft.deck) << '}'
        << ",\"match\":{\"initial_state_hash\":" << json_string(initial_hash)
        << ",\"action\":{\"type\":\"play\",\"actor\":" << static_cast<unsigned>(action.actor)
        << ",\"source_index\":" << action.source_index
        << ",\"guardian\":" << json_string(guardian_name(action.guardian)) << '}'
        << ",\"events\":[";
    for (std::size_t index = 0; index < action_result.events.size(); ++index) {
        if (index != 0U) out << ',';
        const auto& event = action_result.events[index];
        out << "{\"type\":" << json_string(event_name(event.type))
            << ",\"actor\":" << static_cast<unsigned>(event.actor)
            << ",\"other_player\":" << static_cast<unsigned>(event.other_player)
            << ",\"card_id\":" << json_string(event.card_id)
            << ",\"value\":" << event.value
            << ",\"detail\":" << json_string(event.detail) << '}';
    }
    out << "],\"final_state_hash\":" << json_string(action_result.state_hash)
        << ",\"replay_verified\":" << (replay_check.valid ? "true" : "false")
        << ",\"checkpoint_count\":" << replay.checkpoints.size() << '}'
        << ",\"save_round_trip\":" << (save_round_trip && *save_round_trip.value == save ? "true" : "false")
        << "}\n";
    std::cout << out.str();
    return 0;
}

int validate_manifest(std::string_view path) {
    const auto bytes = read_file(path);
    const auto parsed = fmcore::parse_workshop_manifest_json(bytes);
    if (!parsed) {
        print_manifest_errors(parsed.errors);
        return 2;
    }
    const auto loaded = fmcore::load_workshop_manifests({bytes});
    if (!loaded) {
        print_manifest_errors(loaded.errors);
        return 2;
    }
    const auto lock = std::find_if(
        loaded.value->pack_locks().begin(),
        loaded.value->pack_locks().end(),
        [&](const fmcore::PackLock& candidate) { return candidate.id == parsed.value->pack.id; });
    if (lock == loaded.value->pack_locks().end()) {
        print_manifest_errors({{"pack_lock_missing", "Loaded manifest did not produce a gameplay pack lock"}});
        return 2;
    }
    const auto& pack = parsed.value->pack;
    std::cout << "{\"schema\":\"fmcore.manifest-validation.v1\",\"ok\":true"
              << ",\"id\":" << json_string(pack.id)
              << ",\"version\":" << json_string(pack.version)
              << ",\"outer_sha256\":" << json_string(parsed.value->outer_sha256)
              << ",\"gameplay_hash\":" << json_string(lock->content_hash)
              << ",\"counts\":{\"cards\":" << pack.cards.size()
              << ",\"duelists\":" << pack.duelists.size()
              << ",\"fusions\":" << pack.fusions.size()
              << ",\"rulesets\":" << pack.rulesets.size()
              << ",\"modes\":" << pack.modes.size()
              << "}}\n";
    return 0;
}

std::string card_kind_name(fmcore::CardKind kind) {
    switch (kind) {
    case fmcore::CardKind::Monster: return "monster";
    case fmcore::CardKind::Spell: return "spell";
    case fmcore::CardKind::Trap: return "trap";
    case fmcore::CardKind::Ritual: return "ritual";
    }
    return "unknown";
}

std::string action_type_name(fmcore::ActionType type) {
    switch (type) {
    case fmcore::ActionType::Play: return "play";
    case fmcore::ActionType::Attack: return "attack";
    case fmcore::ActionType::EndTurn: return "end_turn";
    case fmcore::ActionType::Fuse: return "fuse";
    case fmcore::ActionType::Chain: return "chain";
    case fmcore::ActionType::FieldChain: return "field_chain";
    case fmcore::ActionType::StockSet: return "stock_set";
    case fmcore::ActionType::StockChain: return "stock_chain";
    case fmcore::ActionType::Cast: return "cast";
    case fmcore::ActionType::SetMagic: return "set_magic";
    case fmcore::ActionType::Activate: return "activate";
    case fmcore::ActionType::StockMagic: return "stock_magic";
    case fmcore::ActionType::StockCast: return "stock_cast";
    case fmcore::ActionType::CpuReplaceChain: return "cpu_replace_chain";
    case fmcore::ActionType::CpuReplace: return "cpu_replace";
    case fmcore::ActionType::ChangePosition: return "position";
    }
    return "unknown";
}

std::string card_view(const fmcore::RetailCache& cache, std::string_view id, const fmcore::Match* match=nullptr, int equipment=0) {
    const auto* battle=match ? match->battle_content().card(id) : nullptr;
    const auto* card = cache.card(id);
    if (!card) return "{\"id\":" + json_string(id) + "}";
    std::ostringstream out;
    out << "{\"id\":" << json_string(card->id)
        << ",\"playable\":" << (cache.content().playable(id) ? "true" : "false");
    if (const auto* recipe=cache.content().ritual_recipe(id)) {
        out << ",\"ritual_recipe\":[";
        for (unsigned i=0;i<4;++i) out << (i ? "," : "") << json_string((*recipe)[i]);
        out << "]";
    }
    out
        << ",\"retail_id\":" << card->retail_id
        << ",\"name\":" << json_string(card->name)
        << ",\"description\":" << json_string(card->description)
        << ",\"kind\":" << json_string(card_kind_name(card->kind))
        << ",\"retail_type\":" << json_string(card->retail_type)
        << ",\"attack\":" << (battle ? std::clamp(battle->attack+equipment,0,9999) : card->attack)
        << ",\"defense\":" << (battle ? std::clamp(battle->defense+equipment,0,9999) : card->defense)
        << ",\"printed_attack\":" << card->attack
        << ",\"printed_defense\":" << card->defense
        << ",\"level\":" << card->level
        << ",\"attribute\":" << json_string(card->attribute)
        << ",\"password\":" << json_string(card->password)
        << ",\"starchip_cost\":" << card->starchip_cost
        << ",\"guardian_primary\":" << json_string(guardian_name(card->guardian_primary))
        << ",\"guardian_secondary\":" << json_string(guardian_name(card->guardian_secondary))
        << ",\"thumbnail\":" << json_string(card->thumbnail_path)
        << ",\"full_art\":" << json_string(card->full_art_path) << '}';
    return out.str();
}

// Two people share the screen, so everything is described from the side of
// whoever is playing: they are player 0 of the view.
std::string event_array(const std::vector<fmcore::Event>& events, unsigned front = 0) {
    std::ostringstream out;
    out << '[';
    for (std::size_t index = 0; index < events.size(); ++index) {
        if (index != 0U) out << ',';
        const auto& event = events[index];
        out << "{\"type\":" << json_string(event_name(event.type))
            << ",\"actor\":" << (event.actor ^ front)
            << ",\"other_player\":" << (event.other_player ^ front)
            << ",\"card_id\":" << json_string(event.card_id)
            << ",\"value\":" << event.value;
        if (event.type==fmcore::EventType::AttackDeclared) out << ",\"battle_seed\":" << event.battle_seed;
        if (event.star!=fmcore::GuardianStar::None)
            out << ",\"star\":" << json_string(guardian_name(event.star))
                << ",\"star_defends\":" << (event.star_defends ? "true" : "false");
        out
            << ",\"detail\":" << json_string(event.detail) << '}';
    }
    out << ']';
    return out.str();
}

std::string action_view(
    const fmcore::RetailCache& cache,
    const fmcore::RetailFreeDuelSession& session,
    const fmcore::Action& action) {
    std::string card_id;
    std::string card_name;
    if (session.match) {
        const auto& state = session.match->state();
        if (action.type==fmcore::ActionType::Activate) {
            card_id=state.players[action.actor].back_row.at(static_cast<std::size_t>(action.source_index));
        } else if ((action.type==fmcore::ActionType::Cast || action.type==fmcore::ActionType::SetMagic ||
                    action.type == fmcore::ActionType::Play) && action.source_index >= 0 &&
            static_cast<std::size_t>(action.source_index) < state.players[action.actor].hand.size()) {
            card_id = state.players[action.actor].hand[static_cast<std::size_t>(action.source_index)];
        } else if (action.type == fmcore::ActionType::Fuse) {
            const auto& hand = state.players[action.actor].hand;
            if (auto* result = cache.content().fusion_result(hand.at(static_cast<std::size_t>(action.source_index)),
                                                            hand.at(static_cast<std::size_t>(action.target_index)))) {
                card_id = result->id;
            }
        } else if ((action.type == fmcore::ActionType::Attack || action.type == fmcore::ActionType::ChangePosition) && action.source_index >= 0 &&
            static_cast<std::size_t>(action.source_index) < state.players[action.actor].field.size()) {
            card_id = state.players[action.actor].field[static_cast<std::size_t>(action.source_index)].card_id;
        }
    }
    if (const auto* card = cache.card(card_id)) card_name = card->name;
    const auto* summon=action.guardian!=fmcore::GuardianStar::None && session.match &&
        (action.type==fmcore::ActionType::Activate || action.type==fmcore::ActionType::Cast)
        ? session.match->ritual_result(card_id) : nullptr;
    std::string label;
    if (action.type == fmcore::ActionType::Play) label = "Play " + card_name + " (" + guardian_name(action.guardian) + ")";
    else if (action.type == fmcore::ActionType::Fuse) label = "Fuse into " + card_name + " (" + guardian_name(action.guardian) + ")";
    else if (action.type == fmcore::ActionType::Attack) label = "Attack with " + card_name;
    else if (action.type == fmcore::ActionType::ChangePosition) label = "Change position: " + card_name;
    else if (summon) label="Summon "+summon->name+" ("+guardian_name(action.guardian)+")";
    else if (action.type==fmcore::ActionType::SetMagic) label="Set "+card_name+" in back row "+std::to_string(action.target_index+1);
    else if (action.type==fmcore::ActionType::Cast || action.type==fmcore::ActionType::Activate)
        label="Use "+card_name+(action.target_index<0 ? "" : " on slot "+std::to_string(action.target_index+1));
    else label = "End Turn";
    std::ostringstream out;
    out << "{\"id\":" << json_string(fmcore::retail_action_id(action))
        << ",\"type\":" << json_string(action_type_name(action.type))
        << ",\"source\":" << action.source_index
        << ",\"target\":" << action.target_index
        << ",\"guardian\":" << json_string(guardian_name(action.guardian))
        << ",\"card_id\":" << json_string(card_id)
        << ",\"card_name\":" << json_string(card_name)
        << ",\"ritual_result\":" << json_string(summon ? summon->id : "")
        << ",\"label\":" << json_string(label) << '}';
    return out.str();
}

std::string result_view(const std::optional<fmcore::RetailFreeDuelResult>& result) {
    if (!result) return "null";
    std::ostringstream out;
    out << "{\"winner\":" << static_cast<int>(result->winner)
        << ",\"rank\":" << json_string(result->rank)
        << ",\"star_chips\":" << result->star_chips()
        << ",\"reward_card_id\":" << json_string(result->reward_card_id)
        << ",\"reward_name\":" << json_string(result->reward_name)
        << ",\"rewards\":" << string_array(result->prizes())
        << ",\"turns\":" << result->turns
        << ",\"actions\":" << result->recorded_actions << '}';
    return out.str();
}

bool path_is_inside_cache(std::string_view cache_path, std::string_view session_path) {
    std::error_code error;
    auto cache = std::filesystem::weakly_canonical(fmplatform::path_from_utf8(cache_path), error);
    if (error) cache = std::filesystem::absolute(fmplatform::path_from_utf8(cache_path)).lexically_normal();
    error.clear();
    auto session = std::filesystem::weakly_canonical(fmplatform::path_from_utf8(session_path).parent_path(), error);
    if (error) session = std::filesystem::absolute(fmplatform::path_from_utf8(session_path).parent_path()).lexically_normal();
    auto cache_it = cache.begin();
    auto session_it = session.begin();
    for (; cache_it != cache.end(); ++cache_it, ++session_it) {
        if (session_it == session.end() || !fmplatform::path_component_equal(*cache_it, *session_it)) return false;
    }
    return true;
}

void write_file_atomically(std::string_view path_text, std::string_view bytes) {
    const auto path = fmplatform::path_from_utf8(path_text);
    if (path.filename().empty()) throw std::runtime_error("session path must name a file");
    std::error_code error;
    if (!path.parent_path().empty()) std::filesystem::create_directories(path.parent_path(), error);
    if (error) throw std::runtime_error("cannot create session directory: " + error.message());
    auto temporary = path;
    temporary += ".tmp";
    {
        std::ofstream output(temporary, std::ios::binary | std::ios::trunc);
        if (!output) throw std::runtime_error("cannot create session temporary file '" + fmplatform::path_to_utf8(temporary) + "'");
        output.write(bytes.data(), static_cast<std::streamsize>(bytes.size()));
        output.flush();
        if (!output) throw std::runtime_error("cannot write session temporary file '" + fmplatform::path_to_utf8(temporary) + "'");
    }
    fmplatform::replace_file(temporary, path);
}

int retail_catalog(std::string_view cache_path) {
    auto loaded = fmcore::load_retail_cache(cache_path);
    if (!loaded) {
        print_retail_errors("fmcore.retail-catalog.v1", loaded.errors);
        return 2;
    }
    const auto& cache = *loaded.value;
    std::ostringstream out;
    out << "{\"schema\":\"fmcore.retail-catalog.v1\",\"ok\":true"
        << ",\"engine_version\":" << json_string(fmcore::kEngineVersion)
        << ",\"cache_contract\":" << json_string(cache.used_normalized_contract() ? "fm.native-content.v1" : "legacy-split-v1")
        << ",\"profile\":" << json_string(cache.profile())
        << ",\"source_bin_sha256\":" << json_string(cache.source_bin_sha256())
        << ",\"payload_sha256\":" << json_string(cache.payload_sha256())
        << ",\"content_hash\":" << json_string(cache.content().content_hash())
        << ",\"default_player_template\":\"retail:duelist:39\""
        << ",\"mechanics\":{\"implemented\":[\"retail-weighted-monster-decks\",\"ps1-rng-shuffle\",\"monster-summon\",\"two-card-monster-fusion\",\"ordered-monster-chains\",\"mixed-fusion-chains\",\"field-monster-chains\",\"guardian-stars\",\"battle-and-life-points\",\"defense-position\",\"campaign-starting-terrain\",\"field-magic\",\"equipment\",\"set-magic\",\"seven-group-starter\",\"retail-opponent-rolls\",\"rituals\",\"traps\",\"stock-magic\",\"deck-out\",\"deterministic-opponent-ai\",\"rank-and-retail-drop-reward\",\"native-save-and-replay\"]"
        << ",\"simplified\":[\"template decks use monsters; story and profile duels use mixed decks\",\"partial retail stock and field logic; special effects and attack choices are provisional\",\"verified USA sessions use retail grading thresholds with partial combat metrics; older sessions use legacy grading\"]"
        << ",\"unavailable\":[\"custom special effects\"]}"
        << ",\"counts\":{\"cards\":" << cache.cards().size()
        << ",\"opponents\":" << cache.opponents().size()
        << ",\"fusions\":" << cache.fusion_count() << "}"
        << ",\"opponents\":[";
    for (std::size_t index = 0; index < cache.opponents().size(); ++index) {
        if (index != 0U) out << ',';
        const auto& opponent = cache.opponents()[index];
        out << "{\"id\":" << json_string(opponent.id)
            << ",\"retail_id\":" << opponent.retail_id
            << ",\"name\":" << json_string(opponent.name)
            << ",\"ai_level\":" << opponent.ai_level << '}';
    }
    out << "],\"cards\":[";
    for (std::size_t index = 0; index < cache.cards().size(); ++index) {
        if (index != 0U) out << ',';
        out << card_view(cache, cache.cards()[index].id);
    }
    out << "]}\n";
    std::cout << out.str();
    return 0;
}

// The numbers next to the cards that only their owner may read.
struct TableView {
    unsigned front = 0;                      // Who sits in front: player 0 of the view.
    bool versus = false;                    // Two people play.
    const fmcore::RetailFreeDuelSession* session = nullptr;
    const std::set<int>* open = nullptr;    // Cards of a hidden hand that are used now.
    int open_back = -1;                     // The same for the back row.
};

void append_state(std::ostringstream& out, const fmcore::RetailCache& cache, const fmcore::Match& match, const TableView& view) {
    const auto& state = match.state();
    const auto front = view.front;
    out << "{\"terrain\":" << state.terrain;
    if (view.session && view.session->schema_version>=3)
        out << ",\"duel_rng_state\":" << view.session->duel_rng.state()
            << ",\"duel_rng_calls\":" << view.session->duel_rng.calls();
    // Animation events and intermediate fusions may reference a card
    // no longer in either hand or field. Never modify the base catalog.
    if (state.terrain) {
        out << ",\"field_stats\":{";
        bool separator=false;
        for (const auto* collection : {&cache.cards(),&cache.workshop_cards()}) {
          for (const auto& base : *collection) {
            const auto* battle=match.battle_content().card(base.id);
            if (!battle || (base.attack==battle->attack && base.defense==battle->defense)) continue;
            if (separator) out << ',';
            out << json_string(base.id) << ":[" << battle->attack << ',' << battle->defense << ']';
            separator=true;
          }
        }
        out << '}';
    }
    out << ",\"turn\":" << state.turn_number
        << ",\"active_player\":" << (state.active_player ^ front)
        << ",\"winner\":";
    if (state.winner < 0) out << "null"; else out << (static_cast<unsigned>(state.winner) ^ front);
    out << ",\"viewer\":" << front << ",\"played\":" << (state.played_this_turn ? "true" : "false");
    out << ",\"players\":[";
    for (std::size_t view_index = 0; view_index < state.players.size(); ++view_index) {
        const auto player_index = view_index ^ front;
        if (view_index != 0U) out << ',';
        const auto& player = state.players[player_index];
        out << "{\"index\":" << player_index
            << ",\"life_points\":" << player.life_points
            << ",\"deck_remaining\":" << (player.deck.size() - player.draw_index)
            << ",\"hand_count\":" << player.hand.size();
        if (view.session && view.session->result && view.session->schema_version>=2) {
            const auto& session=*view.session;
            const auto& m=session.metrics[player_index];
            int attack=0, defense=0;
            for (const auto& id:session.replay.starting_decks[player_index]) {
                const auto* card=cache.content().card(id);
                attack+=card->attack;
                defense+=card->defense;
            }
            const int size=static_cast<int>(session.replay.starting_decks[player_index].size());
            out << ",\"statistics\":{\"turns\":" << m.turns
                << ",\"combat\":[" << attack/size << ',' << m.destroyed << ',' << m.attack_wins << ','
                << defense/size << ',' << m.defense_losses << ',' << m.defense_wins
                << "],\"arts\":[" << m.combos << ',' << m.sets << ',' << m.fusions << ','
                << m.equips << ",0," << m.spells << ',' << m.traps << "]}";
        }
        // The computer keeps its cards to itself: they have no number.
        const bool numbered = view.versus || player_index == 0U;
        out << ",\"hand_numbers\":[";
        for (std::size_t index = 0; view_index == 0U && index < player.hand_numbers.size(); ++index)
            out << (index ? "," : "") << (numbered ? player.hand_numbers[index] : 0U);
        out << "],\"back_numbers\":[";
        for (std::size_t index = 0; index < player.back_row.size(); ++index)
            out << (index ? "," : "") << (player.back_row[index].empty() || !numbered ? 0U : player.back_numbers[index]);
        out << "],\"field_numbers\":[";
        for (std::size_t index = 0; index < player.field.size(); ++index)
            out << (index ? "," : "") << (numbered ? player.field[index].number : 0U);
        out << ']';
        if (view_index == 0U) {
            out << ",\"hand\":[";
            for (std::size_t index = 0; index < player.hand.size(); ++index) {
                if (index != 0U) out << ',';
                if (view.open && !view.open->contains(static_cast<int>(index))) out << "{\"hidden\":true}";
                else out << card_view(cache, player.hand[index], &match);
            }
            out << ']';
        }
        out << ",\"attack_lock\":" << player.attack_lock << ",\"back_row\":[";
        for (std::size_t i=0;i<player.back_row.size();++i) {
            if (i) out << ',';
            if (player.back_row[i].empty()) out << "null";
            else if (view_index==0 && (!view.open || view.open_back==static_cast<int>(i)))
                out << card_view(cache,player.back_row[i],&match);
            else out << "{\"face_down\":true}";
        }
        out << "],\"field\":[";
        for (std::size_t index = 0; index < player.field.size(); ++index) {
            if (index != 0U) out << ',';
            const auto& field = player.field[index];
            out << "{\"slot\":" << index
                << ",\"guardian\":" << json_string(guardian_name(field.guardian))
                << ",\"has_attacked\":" << (field.has_attacked ? "true" : "false")
                << ",\"face_down\":" << (field.face_down ? "true" : "false")
                << ",\"defending\":" << (field.defending ? "true" : "false")
                << ",\"card\":" << card_view(cache, field.card_id, &match,field.equipment) << '}';
        }
        out << "]}";
    }
    out << "]}";
}

// What an ordered choice of cards leads to:
// [order, card, action, monster, bonus, last step, ritual, still the same card]
std::string chain_view(const fmcore::Match& match, const fmcore::Action& action, std::string_view id) {
    fmcore::Match::ChainInfo info;
    const auto* card = match.chain_result(action.source_index,action.target_index,nullptr,&info);
    if (!card) return {};
    std::ostringstream out;
    out << "[" << action.source_index << "," << json_string(card->id) << "," << json_string(id);
    const auto* ritual = match.ritual_result(card->id,nullptr,action.target_index);
    out << "," << action.target_index << "," << info.equipment << ","
        << json_string(info.recipe ? "recipe" : info.equipped ? "equip" : info.retained ? "retain" : "replace");
    const bool kept=info.kept && !info.missed && match.config().rules>=1;
    if (ritual || kept) out << "," << json_string(ritual ? ritual->id : "");
    if (kept) out << ",true";
    out << "]";
    return out.str();
}

// The same for one equip card on one monster.
std::string mount_view(const fmcore::Match& match, const fmcore::Action& action, std::string_view id) {
    fmcore::Match::ChainInfo info;
    const auto* card = match.equip_result(action,&info);
    if (!card || match.config().rules<1) return {};
    const auto* ritual = match.ritual_result(card->id,nullptr,action.target_index);
    std::ostringstream out;
    out << "[" << -action.source_index-(action.type==fmcore::ActionType::Activate ? 11 : 1) << "," << json_string(card->id)
        << "," << json_string(id) << "," << action.target_index << "," << info.equipment << ","
        << json_string(info.recipe ? "recipe" : info.equipped ? "equip" : "retain") << "," << json_string(ritual ? ritual->id : "")
        << "," << (info.equipped ? "true" : "false") << "]";
    return out.str();
}

// One duel action and the computer's answer, taken apart for the table. The
// computer's moves are described from its own seat and as the moves a player
// would make. Cards it does not use stay hidden. `before` is the match the
// player acted on; nothing in here is saved.
std::string table_view(const fmcore::RetailCache& cache, fmcore::Match before, const fmcore::Action& mine,
                       const std::vector<fmcore::Event>& events, const std::vector<fmcore::Action>& answers,
                       const std::vector<std::vector<fmcore::OpponentLook>>& looks) {
    auto& match = before;
    auto from = events.begin();
    const auto next = [&](const fmcore::Action& action) {
        const auto count = static_cast<std::ptrdiff_t>(match.apply_action(action).events.size());
        const auto first = from;
        from += std::min(count,events.end()-from);
        return std::vector<fmcore::Event>(first,from);
    };
    std::ostringstream out;
    out << "{\"events\":" << event_array(next(mine)) << ",\"steps\":[";
    for (std::size_t i=0;i<answers.size();++i) {
        const auto& answer = answers[i];
        std::optional<fmcore::Match> swapped;
        const auto type = answer.type;
        if (type==fmcore::ActionType::StockSet || type==fmcore::ActionType::StockMagic || type==fmcore::ActionType::StockCast ||
            type==fmcore::ActionType::StockChain || type==fmcore::ActionType::CpuReplace || type==fmcore::ActionType::CpuReplaceChain)
            swapped = match;
        const auto move = swapped ? swapped->exchange(answer) : answer;
        const auto& shown = swapped ? *swapped : match;
        const auto id = fmcore::retail_action_id(move);
        std::set<int> open;
        int open_back = -1;
        std::string chains;
        const bool chain = move.type==fmcore::ActionType::Chain || move.type==fmcore::ActionType::FieldChain;
        if (chain) {
            const auto digits = std::to_string(move.source_index);
            for (std::size_t n=1;n<=digits.size();++n) {
                open.insert(digits[n-1]-'1');
                auto part = move;
                part.source_index = std::stoi(digits.substr(0,n));
                const auto row = chain_view(shown,part,n==digits.size() ? id : std::string{});
                if (!row.empty()) chains += (chains.empty() ? "" : ",")+row;
            }
        } else if (move.type==fmcore::ActionType::Activate) open_back = move.source_index;
        else if (move.type==fmcore::ActionType::Play || move.type==fmcore::ActionType::SetMagic || move.type==fmcore::ActionType::Cast)
            open.insert(move.source_index);
        const bool mounts = (move.type==fmcore::ActionType::Cast || move.type==fmcore::ActionType::Activate) && move.target_index>=0;
        fmcore::RetailFreeDuelSession table;
        table.match = shown;
        if (i) out << ',';
        out << "{\"id\":" << json_string(id) << ",\"looks\":[";
        for (std::size_t n=0; i<looks.size() && n<looks[i].size(); ++n) {
            const auto& look = looks[i][n];
            out << (n ? "," : "") << '[' << (look.back_row ? 1 : 0) << ',' << look.slot << ',' << static_cast<int>(look.reason) << ']';
        }
        out << "],\"state\":";
        append_state(out,cache,shown,{1U,false,nullptr,&open,open_back});
        out << ",\"legal_actions\":[" << (chain ? "" : action_view(cache,table,move))
            << "],\"chains\":[" << chains << "],\"mounts\":[" << (mounts ? mount_view(shown,move,id) : "")
            << "],\"events\":" << event_array(next(answer),1U) << '}';
    }
    out << "],\"state\":";
    append_state(out,cache,match,{0U,false,nullptr,nullptr,-1});
    out << '}';
    return out.str();
}

std::string duel_json(
    const fmcore::RetailCache& cache,
    const fmcore::RetailFreeDuelSession& session,
    std::string_view session_path,
    const std::vector<fmcore::Event>& events,
    const std::vector<fmcore::Action>& opponent_actions,
    bool reloaded,
    unsigned acted = 0,
    std::string_view table = {}) {
    const auto verification = fmcore::verify_retail_free_duel_replay(cache, session);
    const auto& state = session.match->state();
    const auto* player_template = cache.opponent(session.player_template_id);
    const auto* rival = cache.opponent(session.opponent_id);
    const bool versus = session.versus();
    const unsigned front = versus ? state.active_player : 0U;
    std::ostringstream out;
    out << "{\"schema\":\"fmcore.retail-duel.v1\",\"ok\":true"
        << ",\"engine_version\":" << json_string(fmcore::kEngineVersion)
        << ",\"session_version\":" << session.schema_version
        << ",\"session_file\":" << json_string(session_path)
        << ",\"reloaded\":" << (reloaded ? "true" : "false")
        << ",\"opponent_id\":" << json_string(session.opponent_id)
        << ",\"opponent_name\":" << json_string(rival ? rival->name : "Player 2")
        << ",\"player_template_id\":" << json_string(session.player_template_id)
        << ",\"player_template_name\":" << json_string(player_template ? player_template->name : versus ? "Player 1" : "Campaign New Game Deck")
        << ",\"seed\":" << session.seed
        << ",\"cache_contract\":" << json_string(cache.used_normalized_contract() ? "fm.native-content.v1" : "legacy-split-v1")
        << ",\"profile\":" << json_string(cache.profile())
        << ",\"source_bin_sha256\":" << json_string(session.source_bin_sha256)
        << ",\"payload_sha256\":" << json_string(session.payload_sha256)
        << ",\"content_hash\":" << json_string(cache.content().content_hash())
        << ",\"state_hash\":" << json_string(session.match->state_hash())
        << ",\"state\":";
    append_state(out,cache,*session.match,{front,versus,&session,nullptr,-1});
    out << ",\"starting_decks\":[" << string_array(session.replay.starting_decks[0]) << ',' << string_array(session.replay.starting_decks[1]) << ']'
        << ",\"legal_actions\":[";
    const auto legal = fmcore::retail_player_legal_actions(session);
    bool comma = false;
    for (const auto& action : legal) {
        if (action.type==fmcore::ActionType::Chain || action.type==fmcore::ActionType::FieldChain) continue;
        if (comma) out << ',';
        out << action_view(cache,session,action);
        comma = true;
    }
    // Keep ordered choices out of the ordinary command menu.
    // Primary guardian is always listed before secondary for each order.
    out << "],\"chains\":[";
    comma = false;
    for (const auto& action : legal) {
        if (action.type!=fmcore::ActionType::Chain && action.type!=fmcore::ActionType::FieldChain) continue;
        const auto row = chain_view(*session.match,action,fmcore::retail_action_id(action));
        if (row.empty()) continue;
        if (comma) out << ',';
        out << row;
        comma = true;
    }
    // What an equip card makes of a monster, in the same form: the order is
    // the card's place, counted down from -1 in the hand and -11 behind it.
    out << "],\"mounts\":[";
    comma = false;
    for (const auto& action : legal) {
        if ((action.type!=fmcore::ActionType::Cast && action.type!=fmcore::ActionType::Activate) || action.target_index<0) continue;
        const auto row = mount_view(*session.match,action,fmcore::retail_action_id(action));
        if (row.empty()) continue;
        if (comma) out << ',';
        out << row;
        comma = true;
    }
    out << "]"
        << ",\"events\":" << event_array(events,acted);
    if (!table.empty()) out << ",\"table\":" << table;
    out << ",\"opponent_actions\":[";
    for (std::size_t index = 0; index < opponent_actions.size(); ++index) {
        if (index != 0U) out << ',';
        out << "{\"id\":" << json_string(fmcore::retail_action_id(opponent_actions[index]))
            << ",\"type\":" << json_string(action_type_name(opponent_actions[index].type)) << '}';
    }
    out << "]"
        << ",\"result\":" << result_view(session.result)
        << ",\"replay\":{\"actions\":" << session.replay.actions.size()
        << ",\"checkpoints\":" << session.replay.checkpoints.size()
        << ",\"verified\":" << (verification.valid ? "true" : "false") << '}'
        << ",\"save\":{\"path\":" << json_string(session_path)
        << ",\"reloaded\":" << (reloaded ? "true" : "false") << "}}";
    return out.str();
}

void print_duel(
    const fmcore::RetailCache& cache,
    const fmcore::RetailFreeDuelSession& session,
    std::string_view session_path,
    const std::vector<fmcore::Event>& events,
    const std::vector<fmcore::Action>& opponent_actions,
    bool reloaded,
    unsigned acted = 0,
    std::string_view table = {}) {
    std::cout << duel_json(cache, session, session_path, events, opponent_actions, reloaded, acted, table) << '\n';
}

fmcore::Result<fmcore::RetailFreeDuelSession> load_duel_session(
    const fmcore::RetailCache& cache,
    std::string_view path) {
    fmcore::Result<fmcore::RetailFreeDuelSession> result;
    try {
        return fmcore::deserialize_retail_free_duel(cache, read_file(path));
    } catch (const std::exception& error) {
        result.errors.push_back({"session_io", error.what()});
        return result;
    }
}

int retail_duel_new(
    std::string_view cache_path,
    std::string_view opponent_id,
    std::uint32_t seed,
    std::string_view session_path,
    std::string_view player_template) {
    if (path_is_inside_cache(cache_path, session_path)) {
        print_retail_errors("fmcore.retail-duel.v1", {{"immutable_cache", "Session files must be stored outside the immutable retail cache"}});
        return 2;
    }
    auto cache = fmcore::load_retail_cache(cache_path);
    if (!cache) {
        print_retail_errors("fmcore.retail-duel.v1", cache.errors);
        return 2;
    }
    auto session = fmcore::create_retail_free_duel(*cache.value, opponent_id, seed, player_template);
    if (!session) {
        print_retail_errors("fmcore.retail-duel.v1", session.errors);
        return 2;
    }
    session.value->drops = 1;
    write_file_atomically(session_path, fmcore::serialize_retail_free_duel(*session.value));
    print_duel(*cache.value, *session.value, session_path, {}, {}, false);
    return 0;
}

int retail_duel_status(std::string_view cache_path, std::string_view session_path,
                       const fmcore::RetailCacheLoadOptions& options = {}) {
    if (path_is_inside_cache(cache_path, session_path)) {
        print_retail_errors("fmcore.retail-duel.v1", {{"immutable_cache", "Session files must be stored outside the immutable retail cache"}});
        return 2;
    }
    auto cache = fmcore::load_retail_cache(cache_path, options);
    if (!cache) {
        print_retail_errors("fmcore.retail-duel.v1", cache.errors);
        return 2;
    }
    auto session = load_duel_session(*cache.value, session_path);
    if (!session) {
        print_retail_errors("fmcore.retail-duel.v1", session.errors);
        return 2;
    }
    print_duel(*cache.value, *session.value, session_path, {}, {}, true);
    return 0;
}

int retail_duel_save(
    std::string_view cache_path,
    std::string_view session_path,
    std::string_view destination_path) {
    if (path_is_inside_cache(cache_path, session_path) || path_is_inside_cache(cache_path, destination_path)) {
        print_retail_errors("fmcore.retail-duel.v1", {{"immutable_cache", "Session files must be stored outside the immutable retail cache"}});
        return 2;
    }
    auto cache = fmcore::load_retail_cache(cache_path);
    if (!cache) {
        print_retail_errors("fmcore.retail-duel.v1", cache.errors);
        return 2;
    }
    auto session = load_duel_session(*cache.value, session_path);
    if (!session) {
        print_retail_errors("fmcore.retail-duel.v1", session.errors);
        return 2;
    }
    write_file_atomically(destination_path, fmcore::serialize_retail_free_duel(*session.value));
    auto reloaded = load_duel_session(*cache.value, destination_path);
    if (!reloaded) {
        print_retail_errors("fmcore.retail-duel.v1", reloaded.errors);
        return 2;
    }
    print_duel(*cache.value, *reloaded.value, destination_path, {}, {}, true);
    return 0;
}

int retail_duel_action(
    std::string_view cache_path,
    std::string_view session_path,
    std::string_view action_id,
    const fmcore::RetailCacheLoadOptions& options = {}) {
    if (path_is_inside_cache(cache_path, session_path)) {
        print_retail_errors("fmcore.retail-duel.v1", {{"immutable_cache", "Session files must be stored outside the immutable retail cache"}});
        return 2;
    }
    auto cache = fmcore::load_retail_cache(cache_path, options);
    if (!cache) {
        print_retail_errors("fmcore.retail-duel.v1", cache.errors);
        return 2;
    }
    auto session = load_duel_session(*cache.value, session_path);
    if (!session) {
        print_retail_errors("fmcore.retail-duel.v1", session.errors);
        return 2;
    }
    auto action = fmcore::parse_retail_action_id(*session.value, action_id);
    if (!action) {
        print_retail_errors("fmcore.retail-duel.v1", action.errors);
        return 2;
    }
    const auto before = session.value->match;
    const auto step = fmcore::apply_retail_player_action(*cache.value, *session.value, *action.value);
    if (!step.accepted) {
        print_retail_errors("fmcore.retail-duel.v1", {step.error.value_or(fmcore::Error{"action_failed", "Native action failed"})});
        return 2;
    }
    write_file_atomically(session_path, fmcore::serialize_retail_free_duel(*session.value));
    print_duel(*cache.value, *session.value, session_path, step.events, step.opponent_actions, true,
               session.value->versus() ? action.value->actor : 0U,
               session.value->versus() ? std::string{} :
                   table_view(*cache.value,*before,*action.value,step.events,step.opponent_actions,step.opponent_looks));
    return 0;
}

int workshop_duel(std::string_view op, std::string_view root, std::string_view manifest,
                  std::string_view session, std::string_view argument, std::uint32_t seed = 0x41535452U,
                  const std::vector<std::string>& additions = {}) {
    constexpr auto schema = "fmcore.retail-duel.v1";
    fmcore::RetailCacheLoadOptions options;
    options.workshop_manifest = read_file(manifest);
    if (options.workshop_manifest.empty() || (op != "validate" &&
        (!session.ends_with(".fmtest") || path_is_inside_cache(root, session)))) {
        print_retail_errors(schema, {{"invalid_preview", "Use a nonempty manifest and a separate .fmtest outside the cache"}});
        return 2;
    }
    if (op == "load") return retail_duel_status(root, session, options);
    if (op == "action") return retail_duel_action(root, session, argument, options);
    auto loaded = fmcore::load_retail_cache(root, options);
    if (!loaded) {
        print_retail_errors(schema, loaded.errors);
        return 2;
    }
    if (op == "validate") {
        std::cout << "{\"ok\":true,\"schema\":\"fmcore.workshop.v1\"}\n";
        return 0;
    }
    const auto& cache = *loaded.value;
    constexpr auto source = "retail:duelist:39";
    auto deck = fmcore::generate_retail_weighted_deck(cache, source, seed ^ 0x13579bdfU);
    if (!deck) {
        print_retail_errors(schema, deck.errors);
        return 2;
    }
    const auto opponent = op == "free" ? argument : "retail:duelist:01";
    if (op == "free") {
        if (additions.size() > deck.value->size()) {
            print_retail_errors(schema, {{"invalid_deck", "Choose at most 40 cards"}});
            return 2;
        }
        std::copy(additions.begin(), additions.end(), deck.value->begin());
    } else {
        // Only the Playtest button seeds the opening hand. Free Duel uses
        // the supplied deck order, and both modes replay the normal shuffle.
        std::vector<std::size_t> order(40);
        std::iota(order.begin(), order.end(), 0U);
        fmcore::PsxRng(seed).shuffle_fm_40(order);
        if (const auto* recipe = cache.content().fusion(argument)) {
            (*deck.value)[order[0]] = recipe->left_card_id;
            (*deck.value)[order[1]] = recipe->right_card_id;
        } else {
            (*deck.value)[order[0]] = argument;
        }
    }
    auto duel = fmcore::create_retail_free_duel_with_deck(cache, opponent, seed, *deck.value, source);
    if (!duel) {
        print_retail_errors(schema, duel.errors);
        return 2;
    }
    duel.value->drops = 1;
    write_file_atomically(session, fmcore::serialize_retail_free_duel(*duel.value));
    print_duel(cache, *duel.value, session, {}, {}, false);
    return 0;
}

int retail_duel_autoplay(
    std::string_view cache_path,
    std::string_view opponent_id,
    std::uint32_t seed,
    std::string_view session_path,
    std::string_view player_template) {
    if (path_is_inside_cache(cache_path, session_path)) {
        print_retail_errors("fmcore.retail-duel.v1", {{"immutable_cache", "Session files must be stored outside the immutable retail cache"}});
        return 2;
    }
    auto cache = fmcore::load_retail_cache(cache_path);
    if (!cache) {
        print_retail_errors("fmcore.retail-duel.v1", cache.errors);
        return 2;
    }
    auto session = fmcore::create_retail_free_duel(*cache.value, opponent_id, seed, player_template);
    if (!session) {
        print_retail_errors("fmcore.retail-duel.v1", session.errors);
        return 2;
    }
    session.value->drops = 1;
    const auto played = fmcore::autoplay_retail_free_duel(*cache.value, *session.value);
    if (!played) {
        print_retail_errors("fmcore.retail-duel.v1", played.errors);
        return 2;
    }
    write_file_atomically(session_path, fmcore::serialize_retail_free_duel(*session.value));
    auto reloaded = load_duel_session(*cache.value, session_path);
    if (!reloaded) {
        print_retail_errors("fmcore.retail-duel.v1", reloaded.errors);
        return 2;
    }
    print_duel(*cache.value, *reloaded.value, session_path, {}, {}, true);
    return 0;
}

std::string campaign_phase_name(fmcore::CampaignPhase phase) {
    switch (phase) {
    case fmcore::CampaignPhase::Story: return "story";
    case fmcore::CampaignPhase::Duel: return "duel";
    case fmcore::CampaignPhase::Reward: return "reward";
    case fmcore::CampaignPhase::Complete: return "complete";
    case fmcore::CampaignPhase::Failed: return "failed";
    }
    return "unknown";
}

std::string campaign_kind_name(fmcore::CampaignNodeKind kind) {
    switch (kind) {
    case fmcore::CampaignNodeKind::Story: return "story";
    case fmcore::CampaignNodeKind::Duel: return "duel";
    case fmcore::CampaignNodeKind::Complete: return "complete";
    }
    return "unknown";
}

std::string campaign_source_status(fmcore::CampaignSourceStatus status) {
    switch (status) {
    case fmcore::CampaignSourceStatus::Provisional: return "provisional";
    case fmcore::CampaignSourceStatus::Traced: return "traced";
    case fmcore::CampaignSourceStatus::RetailVerified: return "retail_verified";
    }
    return "unknown";
}

std::string campaign_parity_status(fmcore::CampaignSourceStatus status) {
    switch (status) {
    case fmcore::CampaignSourceStatus::Provisional: return "provisional";
    case fmcore::CampaignSourceStatus::Traced: return "trace_captured";
    case fmcore::CampaignSourceStatus::RetailVerified: return "retail_verified";
    }
    return "unknown";
}

std::string campaign_node_view(
    const fmcore::RetailCache& cache,
    const fmcore::CampaignNodeDefinition& node) {
    const auto* opponent = cache.opponent(node.opponent_id);
    std::ostringstream out;
    out << "{\"id\":" << json_string(node.id)
        << ",\"title\":" << json_string(node.title)
        << ",\"location\":" << json_string(node.location)
        << ",\"summary\":" << json_string(node.summary)
        << ",\"kind\":" << json_string(campaign_kind_name(node.kind))
        << ",\"source_status\":" << json_string(campaign_source_status(node.source_status))
        << ",\"parity_status\":" << json_string(campaign_parity_status(node.source_status))
        << ",\"provenance\":" << json_string(node.provenance)
        << ",\"chapter\":" << node.chapter
        << ",\"index\":" << node.index
        << ",\"opponent_id\":" << json_string(node.opponent_id)
        << ",\"opponent_name\":" << json_string(opponent ? opponent->name : "") << '}';
    return out.str();
}

std::string campaign_json(
    const fmcore::RetailCache& cache,
    const fmcore::CampaignDefinition& definition,
    const fmcore::CampaignProgress& progress,
    std::string_view save_path,
    const std::vector<fmcore::Event>& events,
    const std::vector<fmcore::Action>& opponent_actions,
    const std::optional<fmcore::CampaignTransition>& transition,
    bool reloaded,
    std::string_view table = {}) {
    const auto* node = fmcore::current_campaign_node(definition, progress);
    const auto choices = fmcore::available_campaign_choices(cache, definition, progress);
    std::ostringstream out;
    out << "{\"schema\":\"fmcore.retail-campaign.v1\",\"ok\":true"
        << ",\"engine_version\":" << json_string(fmcore::kEngineVersion)
        << ",\"profile_name\":" << json_string(progress.profile_name)
        << ",\"campaign_id\":" << json_string(progress.campaign_id)
        << ",\"campaign_name\":" << json_string(definition.name)
        << ",\"campaign_hash\":" << json_string(progress.campaign_hash)
        << ",\"campaign_source_status\":" << json_string(campaign_source_status(definition.source_status))
        << ",\"campaign_parity_status\":" << json_string(campaign_parity_status(definition.source_status))
        << ",\"campaign_provenance\":" << json_string(definition.provenance)
        << ",\"seed\":" << progress.seed
        << ",\"seed_provenance\":" << json_string(progress.seed_provenance)
        << ",\"phase\":" << json_string(campaign_phase_name(progress.phase))
        << ",\"revision\":" << progress.revision
        << ",\"chapter\":" << (node ? node->chapter : 0U)
        << ",\"index\":" << (node ? node->index : 0U)
        << ",\"completed_duels\":" << progress.completed_duels
        << ",\"city_cursor\":" << (progress.flags.contains("city_cursor") ? progress.flags.at("city_cursor") : 1)
        << ",\"world_cursor\":" << (progress.flags.contains("world_cursor") ? progress.flags.at("world_cursor") : 0)
        << ",\"maze_wins\":" << (progress.flags.contains("maze_wins") ? progress.flags.at("maze_wins") : 0)
        << ",\"star_chips\":" << (progress.flags.contains("star_chips") ? progress.flags.at("star_chips") : 0)
        << ",\"drops\":" << fmcore::campaign_drops(progress)
        << ",\"junction\":" << (progress.flags.contains("junction") ? progress.flags.at("junction") : 0)
        << ",\"valley\":" << (progress.flags.contains("valley") ? progress.flags.at("valley") : 0)
        << ",\"arrival\":" << (progress.flags.contains("arrival") ? progress.flags.at("arrival") : 0)
        << ",\"late_jono\":" << (progress.flags.contains("late_jono") ? "true" : "false")
        << ",\"late_home\":" << (progress.flags.contains("late_home") ? "true" : "false")
        << ",\"council_seen\":" << (progress.flags.contains("council_seen") ? "true" : "false")
        << ",\"conversation\":" << campaign_conversation(progress)
        << ",\"shrines_open\":" << (campaign_shrines_open(progress) ? "true" : "false")
        << ",\"shop_met\":" << (progress.flags.contains("shop_met") ? "true" : "false")
        << ",\"exploration\":" << (progress.flags.contains("egypt") ? "true" : "false")
        << ",\"rescue\":" << (progress.flags.contains("rescue") ? "true" : "false")
        << ",\"rescued\":" << (progress.flags.contains("rescued") ? "true" : "false")
        << ",\"offer\":" << (progress.flags.contains("offer") ? "true" : "false")
        << ",\"completed_nodes\":" << string_array(progress.completed_node_ids)
        << ",\"rewards\":" << string_array(progress.rewards)
        << ",\"purchases\":" << string_array(progress.purchases)
        << ",\"inventory\":" << string_array(fmcore::campaign_inventory(progress))
        << ",\"duelist_code\":" << fmcore::duelist_code(progress)
        << ",\"unlocked_opponents\":" << string_array(fmcore::unlocked_opponents(definition,progress))
        << ",\"rematch_records\":{";
    bool first_record=true;
    const auto count=[&](const std::string& key) {
        const auto it=progress.flags.find(key);
        return it==progress.flags.end() ? 0 : it->second;
    };
    for (const auto& id : fmcore::unlocked_opponents(definition,progress)) {
        if (!first_record) out << ',';
        first_record=false;
        out << json_string(id) << ":[" << count("free_win:"+id) << ',' << count("free_loss:"+id) << ']';
    }
    out << '}'
        << ",\"rematch\":" << (progress.rematch ? duel_json(cache,*progress.rematch,save_path,events,opponent_actions,reloaded) : "null")
        << ",\"starting_deck\":" << string_array(progress.starting_deck)
        << ",\"equipped_deck\":" << string_array(progress.equipped_deck.empty() ? progress.starting_deck : progress.equipped_deck)
        << ",\"starting_deck_source_status\":" << json_string(progress.starting_deck_source_status)
        << ",\"starting_deck_provenance\":" << json_string(progress.starting_deck_provenance)
        << ",\"source_bin_sha256\":" << json_string(progress.source_bin_sha256)
        << ",\"payload_sha256\":" << json_string(progress.payload_sha256)
        << ",\"content_hash\":" << json_string(progress.content_hash)
        << ",\"node\":" << (node ? campaign_node_view(cache, *node) : "null")
        << ",\"available_choices\":[";
    for (std::size_t index = 0; index < choices.size(); ++index) {
        if (index != 0U) out << ',';
        const auto& choice = choices[index];
        const auto* opponent = cache.opponent(choice.opponent_id);
        out << "{\"id\":" << json_string(choice.id)
            << ",\"label\":" << json_string(choice.label)
            << ",\"kind\":" << json_string(campaign_kind_name(choice.kind))
            << ",\"edge_id\":" << json_string(choice.edge_id)
            << ",\"source_status\":" << json_string(campaign_source_status(choice.source_status))
            << ",\"parity_status\":" << json_string(campaign_parity_status(choice.source_status))
            << ",\"provenance\":" << json_string(choice.provenance)
            << ",\"target_node_id\":" << json_string(choice.target_node_id)
            << ",\"opponent_id\":" << json_string(choice.opponent_id)
            << ",\"opponent_name\":" << json_string(opponent ? opponent->name : "")
            << ",\"unlocked\":" << (choice.unlocked ? "true" : "false")
            << ",\"blocked_reasons\":[";
        for (std::size_t reason = 0; reason < choice.blocked_reasons.size(); ++reason) {
            if (reason != 0U) out << ',';
            out << "{\"code\":" << json_string(choice.blocked_reasons[reason].code)
                << ",\"message\":" << json_string(choice.blocked_reasons[reason].message) << '}';
        }
        out << "]}";
    }
    out << "]"
        << ",\"transition\":";
    if (!transition) {
        out << "null";
    } else {
        out << "{\"edge_id\":" << json_string(transition->edge_id)
            << ",\"source_status\":" << json_string(campaign_source_status(transition->source_status))
            << ",\"parity_status\":" << json_string(campaign_parity_status(transition->source_status))
            << ",\"provenance\":" << json_string(transition->provenance)
            << ",\"from_node_id\":" << json_string(transition->from_node_id)
            << ",\"to_node_id\":" << json_string(transition->to_node_id)
            << ",\"from_phase\":" << json_string(campaign_phase_name(transition->from_phase))
            << ",\"to_phase\":" << json_string(campaign_phase_name(transition->to_phase))
            << ",\"reward_card_id\":" << json_string(transition->reward_card_id)
            << ",\"campaign_complete\":" << (transition->campaign_complete ? "true" : "false") << '}';
    }
    if (!table.empty()) out << ",\"table\":" << table;
    out << ",\"events\":" << event_array(events)
        << ",\"opponent_actions\":[";
    for (std::size_t index = 0; index < opponent_actions.size(); ++index) {
        if (index != 0U) out << ',';
        out << "{\"id\":" << json_string(fmcore::retail_action_id(opponent_actions[index]))
            << ",\"type\":" << json_string(action_type_name(opponent_actions[index].type)) << '}';
    }
    out << "]"
        << ",\"last_duel_result\":" << result_view(progress.last_duel_result)
        << ",\"duel\":";
    if (progress.active_duel) {
        out << duel_json(cache, *progress.active_duel, save_path, events, opponent_actions, reloaded);
    } else {
        out << "null";
    }
    out << ",\"save\":{\"path\":" << json_string(save_path)
        << ",\"reloaded\":" << (reloaded ? "true" : "false") << "}}";
    return out.str();
}

fmcore::Result<fmcore::CampaignProgress> load_campaign(
    const fmcore::RetailCache& cache,
    fmcore::CampaignDefinition& definition,
    std::string_view save_path) {
    fmcore::Result<fmcore::CampaignProgress> result;
    try {
        const auto bytes = read_file(save_path);
        const auto ready=[](fmcore::Result<fmcore::CampaignProgress> save) {
            fmcore::adopt_campaign_drops(*save.value);
            return save;
        };
        auto progress = fmcore::deserialize_campaign(cache, definition, bytes);
        if (progress) return ready(std::move(progress));
        // No migration or rewrite: both definitions have independent hash locks.
        auto opening = fmcore::make_opening_campaign();
        auto restored = fmcore::deserialize_campaign(cache, opening, bytes);
        if (!restored) {
            opening = fmcore::make_story_campaign(cache);
            restored = fmcore::deserialize_campaign(cache, opening, bytes);
            if (!restored) return progress;
        }
        definition = std::move(opening);
        return ready(std::move(restored));
    } catch (const std::exception& error) {
        result.errors.push_back({"campaign_io", error.what()});
        return result;
    }
}

int retail_campaign_new(
    std::string_view cache_path,
    std::string_view profile_name,
    std::uint32_t seed,
    std::string_view save_path, bool opening, std::string_view drops,
    const fmcore::RetailCacheLoadOptions& options = {}, std::string_view starter = {}) {
    if (path_is_inside_cache(cache_path, save_path)) {
        print_retail_errors("fmcore.retail-campaign.v1", {{"immutable_cache", "Campaign saves must be stored outside the immutable retail cache"}});
        return 2;
    }
    auto cache = fmcore::load_retail_cache(cache_path, options);
    if (!cache) {
        print_retail_errors("fmcore.retail-campaign.v1", cache.errors);
        return 2;
    }
    const auto definition = opening ? fmcore::make_story_campaign(*cache.value) : fmcore::make_provisional_native_campaign(*cache.value);
    fmcore::CampaignCreateOptions create;
    create.profile_name = profile_name;
    create.seed = seed;
    create.drops = parse_seed(drops);
    if (!create.drops || create.drops>fmcore::kMaximumDrops) {
        print_retail_errors("fmcore.retail-campaign.v1", {{"invalid_drops", "Choose 1 to 15 cards for each win"}});
        return 2;
    }
    if (!starter.empty() && starter != "auto") {
        const auto* deck = cache.value->content().duelist(starter);
        if (!deck || !starter.starts_with("mod:") || deck->ai_level != 0) {
            print_retail_errors("fmcore.retail-campaign.v1", {{"invalid_starter", "Select a player deck in this pack"}});
            return 2;
        }
        create.new_game_deck = deck->deck;
        create.new_game_deck_source_status = "workshop";
        create.new_game_deck_provenance = deck->id;
    } else if (!cache.value->workshop_cards().empty()) {
        auto deck = fmcore::generate_retail_weighted_deck(*cache.value, "retail:duelist:39", seed ^ 0x4e47564dU);
        if (!deck) {
            print_retail_errors("fmcore.retail-campaign.v1", deck.errors);
            return 2;
        }
        std::size_t slot = 0;
        for (const auto& card : cache.value->workshop_cards()) {
            if (slot == deck.value->size()) break;
            deck.value->at(slot++) = card.id;
        }
        create.new_game_deck = std::move(*deck.value);
        create.new_game_deck_source_status = "workshop";
        create.new_game_deck_provenance = "Studio monsters in pack order, filled from the native starter pool";
    }
    auto progress = fmcore::create_campaign(*cache.value, definition, std::move(create));
    if (!progress) {
        print_retail_errors("fmcore.retail-campaign.v1", progress.errors);
        return 2;
    }
    write_file_atomically(save_path, fmcore::serialize_campaign(*progress.value));
    std::cout << campaign_json(*cache.value, definition, *progress.value, save_path, {}, {}, std::nullopt, false) << '\n';
    return 0;
}

int retail_campaign_status(std::string_view cache_path, std::string_view save_path, const fmcore::RetailCacheLoadOptions& options = {},
                           const std::vector<std::string>& deck = {}, std::uint32_t expected_revision = 0,
                           std::optional<std::string_view> password = std::nullopt,
                           std::string_view operation = {}, std::string_view value = {}) {
    if (path_is_inside_cache(cache_path, save_path)) {
        print_retail_errors("fmcore.retail-campaign.v1", {{"immutable_cache", "Campaign saves must be stored outside the immutable retail cache"}});
        return 2;
    }
    auto cache = fmcore::load_retail_cache(cache_path, options);
    if (!cache) {
        print_retail_errors("fmcore.retail-campaign.v1", cache.errors);
        return 2;
    }
    auto definition = fmcore::make_provisional_native_campaign(*cache.value);
    auto progress = load_campaign(*cache.value, definition, save_path);
    if (!progress) {
        print_retail_errors("fmcore.retail-campaign.v1", progress.errors);
        return 2;
    }
    fmcore::RetailFreeDuelStep step;
    std::string table;
    const bool mutate=!deck.empty() || password || !operation.empty();
    if (mutate) {
        if (progress.value->revision != expected_revision) {
            print_retail_errors("fmcore.retail-campaign.v1", {{"stale_revision", "The campaign has changed. Reload before editing."}});
            return 2;
        }
        auto& state=*progress.value;
        fmcore::Status status;
        if (operation=="challenge") {
            status=fmcore::start_rematch(*cache.value,definition,state,value);
        } else if (operation=="rematch") {
            const auto before=state.rematch ? state.rematch->match : std::nullopt;
            const auto action=state.rematch ? fmcore::parse_retail_action_id(*state.rematch,value) : fmcore::Result<fmcore::Action>{};
            step=fmcore::play_rematch(*cache.value,state,value);
            if (step.accepted && before && action)
                table=table_view(*cache.value,*before,*action.value,step.events,step.opponent_actions,step.opponent_looks);
            if (!step.accepted) status.errors.push_back(step.error.value_or(fmcore::Error{"illegal_action","Rematch action rejected"}));
        } else if (operation=="leave") {
            status=fmcore::leave_rematch(state);
        } else if (password) {
            status=fmcore::exchange_password(*cache.value,state,*password);
        } else {
            status=fmcore::equip_campaign_deck(*cache.value,state,deck);
        }
        if (!status) {
            print_retail_errors("fmcore.retail-campaign.v1",status.errors);
            return 2;
        }
        write_file_atomically(save_path,fmcore::serialize_campaign(*progress.value));
    }
    std::cout << campaign_json(*cache.value, definition, *progress.value, save_path,step.events,step.opponent_actions,std::nullopt,!mutate,table) << '\n';
    return 0;
}

int retail_campaign_choose(
    std::string_view cache_path,
    std::string_view save_path,
    std::string_view choice_id, const fmcore::RetailCacheLoadOptions& options = {},
    std::optional<std::uint32_t> revision = std::nullopt, const std::vector<std::string>& deck = {}) {
    if (path_is_inside_cache(cache_path, save_path)) {
        print_retail_errors("fmcore.retail-campaign.v1", {{"immutable_cache", "Campaign saves must be stored outside the immutable retail cache"}});
        return 2;
    }
    auto cache = fmcore::load_retail_cache(cache_path, options);
    if (!cache) {
        print_retail_errors("fmcore.retail-campaign.v1", cache.errors);
        return 2;
    }
    auto definition = fmcore::make_provisional_native_campaign(*cache.value);
    auto progress = load_campaign(*cache.value, definition, save_path);
    if (!progress) {
        print_retail_errors("fmcore.retail-campaign.v1", progress.errors);
        return 2;
    }
    if (revision && *revision!=progress.value->revision) {
        print_retail_errors("fmcore.retail-campaign.v1", {{"stale_revision", "The campaign has changed. Reload before dueling."}});
        return 2;
    }
    auto transition = revision ?
        fmcore::prepare_campaign_duel(*cache.value,definition,*progress.value,choice_id,deck) :
        fmcore::choose_campaign_choice(*cache.value, definition, *progress.value, choice_id);
    if (!transition) {
        print_retail_errors("fmcore.retail-campaign.v1", transition.errors);
        return 2;
    }
    write_file_atomically(save_path, fmcore::serialize_campaign(*progress.value));
    std::cout << campaign_json(*cache.value, definition, *progress.value, save_path, {}, {}, *transition.value, true) << '\n';
    return 0;
}

int retail_campaign_action(
    std::string_view cache_path,
    std::string_view save_path,
    std::string_view action_id, const fmcore::RetailCacheLoadOptions& options = {}) {
    if (path_is_inside_cache(cache_path, save_path)) {
        print_retail_errors("fmcore.retail-campaign.v1", {{"immutable_cache", "Campaign saves must be stored outside the immutable retail cache"}});
        return 2;
    }
    auto cache = fmcore::load_retail_cache(cache_path, options);
    if (!cache) {
        print_retail_errors("fmcore.retail-campaign.v1", cache.errors);
        return 2;
    }
    auto definition = fmcore::make_provisional_native_campaign(*cache.value);
    auto progress = load_campaign(*cache.value, definition, save_path);
    if (!progress) {
        print_retail_errors("fmcore.retail-campaign.v1", progress.errors);
        return 2;
    }
    const auto& duel = progress.value->active_duel;
    const auto before = duel ? duel->match : std::nullopt;
    const auto move = duel ? fmcore::parse_retail_action_id(*duel,action_id) : fmcore::Result<fmcore::Action>{};
    auto action = fmcore::apply_campaign_action(*cache.value, definition, *progress.value, action_id);
    if (!action.accepted) {
        print_retail_errors("fmcore.retail-campaign.v1", {action.error.value_or(fmcore::Error{"campaign_action_failed", "Campaign action failed"})});
        return 2;
    }
    write_file_atomically(save_path, fmcore::serialize_campaign(*progress.value));
    std::cout << campaign_json(
        *cache.value,
        definition,
        *progress.value,
        save_path,
        action.events,
        action.opponent_actions,
        action.transition,
        true,
        before && move ? table_view(*cache.value,*before,*move.value,action.events,action.opponent_actions,action.opponent_looks) : std::string{}) << '\n';
    return 0;
}

// Load two different saves for the 2P DUEL and TRADE pages.
struct SavePair {
    std::array<fmcore::CampaignDefinition,2> definitions;
    std::array<fmcore::CampaignProgress,2> saves;
    std::vector<fmcore::Error> errors;
};

SavePair load_pair(const fmcore::RetailCache& cache, const std::array<std::string_view,2>& paths) {
    SavePair pair;
    for (std::size_t player=0;player<2;++player) {
        pair.definitions[player]=fmcore::make_provisional_native_campaign(cache);
        auto loaded=load_campaign(cache,pair.definitions[player],paths[player]);
        if (!loaded) {
            pair.errors=std::move(loaded.errors);
            for (auto& error : pair.errors) error.message="Player "+std::to_string(player+1)+": "+error.message;
            return pair;
        }
        pair.saves[player]=std::move(*loaded.value);
    }
    if (fmcore::duelist_code(pair.saves[0])==fmcore::duelist_code(pair.saves[1]))
        pair.errors.push_back({"same_duelist","Both saves have the same duelist code"});
    return pair;
}

// Both files are written next to the saves and read back before either save
// is replaced. If the second one cannot be replaced, the first is put back.
int retail_trade(std::string_view cache_path, const std::array<std::string_view,2>& paths,
                 const std::array<std::uint32_t,2>& revisions,
                 const std::array<std::vector<std::string>,2>& offers) {
    constexpr auto schema="fmcore.retail-trade.v1";
    const auto fail=[&](const std::vector<fmcore::Error>& errors) {
        print_retail_errors(schema,errors);
        return 2;
    };
    for (const auto path : paths) if (path_is_inside_cache(cache_path,path))
        return fail({{"immutable_cache","Campaign saves must be stored outside the immutable retail cache"}});
    auto cache=fmcore::load_retail_cache(cache_path);
    if (!cache) return fail(cache.errors);
    const std::array<std::string,2> before{read_file(paths[0]),read_file(paths[1])};
    auto pair=load_pair(*cache.value,paths);
    if (!pair.errors.empty()) return fail(pair.errors);
    for (std::size_t player=0;player<2;++player) if (pair.saves[player].revision!=revisions[player])
        return fail({{"stale_revision","A save has changed. Load both saves again."}});
    const auto status=fmcore::trade_campaign_cards(*cache.value,pair.saves[0],pair.saves[1],offers);
    if (!status) return fail(status.errors);
    std::array<std::string,2> staged;
    const auto discard=[&] {
        for (const auto& file : staged) {
            std::error_code ignored;
            if (!file.empty()) std::filesystem::remove(fmplatform::path_from_utf8(file),ignored);
        }
    };
    for (std::size_t player=0;player<2;++player) {
        staged[player]=std::string(paths[player])+".trade";
        const auto bytes=fmcore::serialize_campaign(pair.saves[player]);
        write_file_atomically(staged[player],bytes);
        auto definition=pair.definitions[player];
        const auto check=load_campaign(*cache.value,definition,staged[player]);
        if (!check || fmcore::serialize_campaign(*check.value)!=bytes) {
            discard();
            return fail({{"trade_not_saved","The trade could not be written. Nothing was changed."}});
        }
    }
    bool replaced=false;
    try {
        fmplatform::replace_file(fmplatform::path_from_utf8(staged[0]),fmplatform::path_from_utf8(paths[0]));
        replaced=true;
        fmplatform::replace_file(fmplatform::path_from_utf8(staged[1]),fmplatform::path_from_utf8(paths[1]));
    } catch (const std::exception&) {
        if (replaced) write_file_atomically(paths[0],before[0]);
        discard();
        return fail({{"trade_not_saved","A save could not be replaced. Nothing was changed."}});
    }
    std::cout << "{\"schema\":\"" << schema << "\",\"ok\":true,\"players\":[";
    for (std::size_t player=0;player<2;++player)
        std::cout << (player ? "," : "") << campaign_json(*cache.value,pair.definitions[player],pair.saves[player],
            paths[player],{},{},std::nullopt,false);
    std::cout << "]}\n";
    return 0;
}

int versus_new(std::string_view cache_path, const std::array<std::string_view,2>& paths,
               const std::array<std::int32_t,2>& life_points, std::uint32_t seed, std::string_view session_path) {
    constexpr auto schema="fmcore.retail-duel.v1";
    const auto fail=[&](const std::vector<fmcore::Error>& errors) {
        print_retail_errors(schema,errors);
        return 2;
    };
    if (path_is_inside_cache(cache_path,session_path))
        return fail({{"immutable_cache","Session files must be stored outside the immutable retail cache"}});
    auto cache=fmcore::load_retail_cache(cache_path);
    if (!cache) return fail(cache.errors);
    const auto pair=load_pair(*cache.value,paths);
    if (!pair.errors.empty()) return fail(pair.errors);
    std::array<std::vector<std::string>,2> decks;
    for (std::size_t player=0;player<2;++player) {
        const auto& save=pair.saves[player];
        decks[player]=save.equipped_deck.empty() ? save.starting_deck : save.equipped_deck;
    }
    auto session=fmcore::create_versus_duel(*cache.value,seed,decks,life_points);
    if (!session) return fail(session.errors);
    write_file_atomically(session_path,fmcore::serialize_retail_free_duel(*session.value));
    print_duel(*cache.value,*session.value,session_path,{},{},false);
    return 0;
}

int retail_campaign_autoplay(std::string_view cache_path, std::string_view save_path, const fmcore::RetailCacheLoadOptions& options = {}) {
    if (path_is_inside_cache(cache_path, save_path)) {
        print_retail_errors("fmcore.retail-campaign.v1", {{"immutable_cache", "Campaign saves must be stored outside the immutable retail cache"}});
        return 2;
    }
    auto cache = fmcore::load_retail_cache(cache_path, options);
    if (!cache) {
        print_retail_errors("fmcore.retail-campaign.v1", cache.errors);
        return 2;
    }
    auto definition = fmcore::make_provisional_native_campaign(*cache.value);
    auto progress = load_campaign(*cache.value, definition, save_path);
    if (!progress) {
        print_retail_errors("fmcore.retail-campaign.v1", progress.errors);
        return 2;
    }
    const auto played = fmcore::autoplay_campaign(*cache.value, definition, *progress.value);
    if (!played) {
        print_retail_errors("fmcore.retail-campaign.v1", played.errors);
        return 2;
    }
    write_file_atomically(save_path, fmcore::serialize_campaign(*progress.value));
    auto reloaded = load_campaign(*cache.value, definition, save_path);
    if (!reloaded) {
        print_retail_errors("fmcore.retail-campaign.v1", reloaded.errors);
        return 2;
    }
    std::cout << campaign_json(*cache.value, definition, *reloaded.value, save_path, {}, {}, std::nullopt, true) << '\n';
    return 0;
}

void print_usage() {
    std::cerr << "Usage: fmcore-bridge draft-preview [decimal-seed]\n"
                 "       fmcore-bridge validate-manifest <manifest.json>\n"
                 "       fmcore-bridge retail-catalog <cache-dir>\n"
                 "       fmcore-bridge workshop-duel validate <cache-dir> <manifest>\n"
                 "       fmcore-bridge workshop-duel new|action|load <cache-dir> <manifest> <session.fmtest> [card-or-recipe-id|action-id]\n"
                 "       fmcore-bridge workshop-duel free <cache-dir> <manifest> <session.fmtest> <opponent-id> <seed> [card-id ...]\n"
                 "       fmcore-bridge retail-duel new <cache-dir> <opponent-id> <decimal-seed> <session-file> [player-template-id]\n"
                 "       fmcore-bridge retail-duel status <cache-dir> <session-file>\n"
                 "       fmcore-bridge retail-duel load <cache-dir> <session-file>\n"
                 "       fmcore-bridge retail-duel save <cache-dir> <session-file> <destination-file>\n"
                 "       fmcore-bridge retail-duel action <cache-dir> <session-file> <action-id>\n"
                 "       fmcore-bridge retail-duel autoplay <cache-dir> <opponent-id> <decimal-seed> <session-file> [player-template-id]\n";
    std::cerr << "       fmcore-bridge workshop-campaign opening <cache-dir> <manifest> <save.fmstory> <name> <seed> <deck-id|auto> [cards-per-win]\n"
                 "       fmcore-bridge workshop-campaign status|choose|action|autoplay <cache-dir> <manifest> <save.fmstory> [id]\n"
                 "       fmcore-bridge retail-campaign new|opening <cache-dir> <profile-name> <decimal-seed> <save-file> [cards-per-win]\n"
                 "       fmcore-bridge retail-campaign status <cache-dir> <save-file>\n"
                 "       fmcore-bridge retail-campaign challenge|rematch|leave <cache-dir> <save-file> <revision> [opponent-id|action-id]\n"
                 "       fmcore-bridge retail-campaign exchange <cache-dir> <save-file> <revision> <password>\n"
                 "       fmcore-bridge workshop-campaign exchange <cache-dir> <manifest> <save.fmstory> <revision> <password>\n"
                 "       fmcore-bridge retail-campaign deck <cache-dir> <save-file> <revision> <40 card IDs>\n"
                 "       fmcore-bridge workshop-campaign deck <cache-dir> <manifest> <save.fmstory> <revision> <40 card IDs>\n"
                 "       fmcore-bridge retail-trade <cache-dir> <save-1> <save-2> <revision-1> <revision-2> <count-1> <card IDs of player 1, then 2>\n"
                 "       fmcore-bridge versus-duel new <cache-dir> <save-1> <save-2> <life-points-1> <life-points-2> <seed> <session-file>\n"
                 "       fmcore-bridge versus-duel status|action <cache-dir> <session-file> [action-id]\n"
                 "       fmcore-bridge retail-campaign choose <cache-dir> <save-file> <choice-id>\n"
                 "       fmcore-bridge retail-campaign action <cache-dir> <save-file> <action-id>\n"
                 "       fmcore-bridge retail-campaign autoplay <cache-dir> <save-file>\n";
}

}  // namespace

#ifdef _WIN32
int wmain(int argc, wchar_t** wide_argv) {
    fmplatform::Utf8Arguments arguments(argc, wide_argv);
    char** argv = arguments.data();
#else
int main(int argc, char** argv) {
#endif
    if (argc < 2) {
        print_usage();
        return 64;
    }
    try {
        const std::string_view command(argv[1]);
        if (command == "draft-preview" && argc <= 3) {
            const auto seed = argc == 3 ? parse_seed(argv[2]) : 0x10203040U;
            return draft_preview(seed);
        }
        if (command == "validate-manifest" && argc == 3) return validate_manifest(argv[2]);
        if (command == "retail-catalog" && argc == 3) return retail_catalog(argv[2]);
        if (command == "workshop-duel" && argc >= 5) {
            const std::string_view op(argv[2]);
            if (op == "free" && argc >= 8) {
                return workshop_duel(op, argv[3], argv[4], argv[5], argv[6], parse_seed(argv[7]),
                                     std::vector<std::string>(argv + 8, argv + argc));
            }
            if ((op == "validate" && argc == 5) || (op == "load" && argc == 6) ||
                ((op == "action" || op == "new") && argc == 7)) {
                return workshop_duel(op, argv[3], argv[4], argc >= 6 ? argv[5] : "", argc >= 7 ? argv[6] : "");
            }
        }
        if (command == "retail-duel" && argc >= 3) {
            const std::string_view operation(argv[2]);
            if (operation == "new" && (argc == 7 || argc == 8)) {
                return retail_duel_new(argv[3], argv[4], parse_seed(argv[5]), argv[6], argc == 8 ? argv[7] : "retail:duelist:39");
            }
            if (operation == "status" && argc == 5) return retail_duel_status(argv[3], argv[4]);
            if (operation == "load" && argc == 5) return retail_duel_status(argv[3], argv[4]);
            if (operation == "save" && argc == 6) return retail_duel_save(argv[3], argv[4], argv[5]);
            if (operation == "action" && argc == 6) return retail_duel_action(argv[3], argv[4], argv[5]);
            if (operation == "autoplay" && (argc == 7 || argc == 8)) {
                return retail_duel_autoplay(argv[3], argv[4], parse_seed(argv[5]), argv[6], argc == 8 ? argv[7] : "retail:duelist:39");
            }
        }
        if (command == "retail-trade" && argc >= 8) {
            const auto first=parse_seed(argv[7]);
            if (first<=static_cast<std::uint32_t>(argc-8))
                return retail_trade(argv[2],{argv[3],argv[4]},{parse_seed(argv[5]),parse_seed(argv[6])},
                    {std::vector<std::string>(argv+8,argv+8+first),std::vector<std::string>(argv+8+first,argv+argc)});
        }
        if (command == "versus-duel" && argc >= 5) {
            const std::string_view operation(argv[2]);
            const auto points=[](std::string_view text) { return static_cast<std::int32_t>(std::min(parse_seed(text),10000U)); };
            if (operation == "new" && argc == 10)
                return versus_new(argv[3],{argv[4],argv[5]},{points(argv[6]),points(argv[7])},parse_seed(argv[8]),argv[9]);
            if (operation == "status" && argc == 5) return retail_duel_status(argv[3],argv[4]);
            if (operation == "action" && argc == 6) return retail_duel_action(argv[3],argv[4],argv[5]);
        }
        if (command == "workshop-campaign" && argc >= 6) {
            const std::string_view op = argv[2], root = argv[3], save = argv[5];
            fmcore::RetailCacheLoadOptions options;
            options.workshop_manifest = read_file(argv[4]);
            if (options.workshop_manifest.empty() || !save.ends_with(".fmstory")) {
                print_retail_errors("fmcore.retail-campaign.v1", {{"invalid_slot", "Use a pack manifest and a separate .fmstory save"}});
                return 2;
            }
            if (op == "opening" && (argc == 9 || argc == 10))
                return retail_campaign_new(root, argv[6], parse_seed(argv[7]), save, true, argc == 10 ? argv[9] : "1", options, argv[8]);
            if (op == "status" && argc == 6) return retail_campaign_status(root, save, options);
            if (op == "exchange" && argc == 8) return retail_campaign_status(root,save,options,{},parse_seed(argv[6]),argv[7]);
            if (op == "deck" && argc == 47) return retail_campaign_status(root,save,options,
                std::vector<std::string>(argv+7,argv+argc),parse_seed(argv[6]));
            if (op=="prepare" && argc==48) return retail_campaign_choose(root,save,argv[7],options,
                parse_seed(argv[6]),std::vector<std::string>(argv+8,argv+argc));
            if (op == "choose" && argc == 7) return retail_campaign_choose(root, save, argv[6], options);
            if (op == "action" && argc == 7) return retail_campaign_action(root, save, argv[6], options);
            if (op == "autoplay" && argc == 6) return retail_campaign_autoplay(root, save, options);
        }
        if (command == "retail-campaign" && argc >= 3) {
            const std::string_view operation(argv[2]);
            if ((operation == "new" || operation == "opening") && (argc == 7 || argc == 8)) {
                return retail_campaign_new(argv[3], argv[4], parse_seed(argv[5]), argv[6], operation == "opening", argc == 8 ? argv[7] : "1");
            }
            if (operation == "status" && argc == 5) return retail_campaign_status(argv[3], argv[4]);
            if ((operation=="challenge" || operation=="rematch") && argc==7)
                return retail_campaign_status(argv[3],argv[4],{},{},parse_seed(argv[5]),std::nullopt,operation,argv[6]);
            if (operation=="leave" && argc==6)
                return retail_campaign_status(argv[3],argv[4],{},{},parse_seed(argv[5]),std::nullopt,operation);
            if (operation == "exchange" && argc == 7) return retail_campaign_status(argv[3],argv[4],{},{},parse_seed(argv[5]),argv[6]);
            if (operation == "deck" && argc == 46) return retail_campaign_status(argv[3],argv[4],{},
                std::vector<std::string>(argv+6,argv+argc),parse_seed(argv[5]));
            if (operation=="prepare" && argc==47) return retail_campaign_choose(argv[3],argv[4],argv[6],{},
                parse_seed(argv[5]),std::vector<std::string>(argv+7,argv+argc));
            if (operation == "choose" && argc == 6) return retail_campaign_choose(argv[3], argv[4], argv[5]);
            if (operation == "action" && argc == 6) return retail_campaign_action(argv[3], argv[4], argv[5]);
            if (operation == "autoplay" && argc == 5) return retail_campaign_autoplay(argv[3], argv[4]);
        }
        print_usage();
        return 64;
    } catch (const std::exception& error) {
        if (argc >= 2 && std::string_view(argv[1]) == "validate-manifest") {
            print_manifest_errors({{"io_error", error.what()}});
        } else if (argc >= 2 && std::string_view(argv[1]) == "retail-catalog") {
            print_retail_errors("fmcore.retail-catalog.v1", {{"io_error", error.what()}});
        } else if (argc >= 2 && std::string_view(argv[1]) == "retail-trade") {
            print_retail_errors("fmcore.retail-trade.v1", {{"io_error", error.what()}});
        } else if (argc >= 2 && (std::string_view(argv[1]) == "retail-duel" || std::string_view(argv[1]) == "versus-duel")) {
            print_retail_errors("fmcore.retail-duel.v1", {{"io_error", error.what()}});
        } else if (argc >= 2 && (std::string_view(argv[1]) == "retail-campaign" || std::string_view(argv[1]) == "workshop-campaign")) {
            print_retail_errors("fmcore.retail-campaign.v1", {{"io_error", error.what()}});
        } else {
            print_error("invalid_argument", error.what());
        }
        return 64;
    }
}
