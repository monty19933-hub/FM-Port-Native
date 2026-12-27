#include "fmcore/fmcore.hpp"

#include "retail_json.hpp"
#include "battle_rng.hpp"
#include "digest.hpp"
#include "../../platform/native_io.hpp"

#include <algorithm>
#include <charconv>
#include <cstddef>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <limits>
#include <map>
#include <numeric>
#include <optional>
#include <set>
#include <sstream>
#include <string>
#include <string_view>
#include <utility>

namespace fmcore {
namespace {

constexpr unsigned starter_sizes[]={16,16,4,1,1,1,1};
constexpr std::size_t kMaximumRetailFileBytes = 64U * 1024U * 1024U;
constexpr std::string_view kRetailRulesetId = "retail:native-free-duel-rules";

void add_error(std::vector<Error>& errors, std::string code, std::string message) {
    errors.push_back({std::move(code), std::move(message)});
}

bool valid_sha256(std::string_view value) {
    return value.size() == 64U && std::all_of(value.begin(), value.end(), [](char ch) {
        return (ch >= '0' && ch <= '9') || (ch >= 'a' && ch <= 'f');
    });
}

bool valid_private_asset_path(std::string_view value) {
    if (value.empty()) return true;
    const auto path = fmplatform::path_from_utf8(value);
    if (path.is_absolute() || path.has_root_name() || path.has_root_directory()) return false;
    return std::none_of(path.begin(), path.end(), [](const auto& component) {
        return component == "..";
    });
}

Result<std::string> read_file(const std::filesystem::path& path) {
    Result<std::string> result;
    std::error_code error;
    const auto size = std::filesystem::file_size(path, error);
    if (error) {
        add_error(result.errors, "retail_cache_missing", "Cannot read '" + fmplatform::path_to_utf8(path) + "': " + error.message());
        return result;
    }
    if (size > kMaximumRetailFileBytes) {
        add_error(result.errors, "retail_cache_too_large", "Retail catalog file exceeds 64 MiB: '" + fmplatform::path_to_utf8(path) + "'");
        return result;
    }
    std::ifstream input(path, std::ios::binary);
    if (!input) {
        add_error(result.errors, "retail_cache_missing", "Cannot open '" + fmplatform::path_to_utf8(path) + "'");
        return result;
    }
    std::string bytes(static_cast<std::size_t>(size), '\0');
    if (size != 0U) input.read(bytes.data(), static_cast<std::streamsize>(size));
    if (!input || input.peek() != std::ifstream::traits_type::eof()) {
        add_error(result.errors, "retail_cache_io", "Failed to read complete file '" + fmplatform::path_to_utf8(path) + "'");
        return result;
    }
    result.value = std::move(bytes);
    return result;
}

CardDefinition card_definition(const RetailCardInfo& source) {
    CardDefinition card;
    card.id = source.id;
    card.name = source.name;
    card.description = source.description;
    card.kind = source.kind;
    card.attack = source.attack;
    card.defense = source.defense;
    card.guardian_primary = source.guardian_primary;
    card.guardian_secondary = source.guardian_secondary;
    card.tags = {
        "retail-id:" + std::to_string(source.retail_id),
        "level:" + std::to_string(source.level),
        "attribute:" + source.attribute,
        "monster-type:" + source.retail_type,
    };
    return card;
}

const RetailCardInfo* find_card(const std::vector<RetailCardInfo>& cards, std::string_view id) {
    const auto found = std::find_if(cards.begin(), cards.end(), [&](const RetailCardInfo& card) {
        return card.id == id;
    });
    return found == cards.end() ? nullptr : &*found;
}

Result<std::vector<std::string>> weighted_deck(
    const std::vector<RetailCardInfo>& cards,
    const RetailDuelistInfo& duelist,
    std::uint32_t seed) {
    Result<std::vector<std::string>> result;
    if (duelist.deck_weights.size() != cards.size()) {
        add_error(result.errors, "invalid_retail_weights", "Duelist '" + duelist.id + "' deck table does not match the card catalog");
        return result;
    }
    std::uint64_t total = 0;
    for (std::size_t index = 0; index < cards.size(); ++index) {
        if (cards[index].kind == CardKind::Monster) total += duelist.deck_weights[index];
    }
    if (total == 0U || total > std::numeric_limits<std::uint32_t>::max()) {
        add_error(result.errors, "invalid_retail_weights", "Duelist '" + duelist.id + "' has no usable native monster weights");
        return result;
    }
    PsxRng rng(seed);
    std::vector<std::string> deck;
    deck.reserve(40U);
    for (std::size_t draw = 0; draw < 40U; ++draw) {
        const auto selection = static_cast<std::uint64_t>(rng.rand15()) % total;
        std::uint64_t cumulative = 0;
        bool chosen = false;
        for (std::size_t index = 0; index < cards.size(); ++index) {
            if (cards[index].kind != CardKind::Monster) continue;
            cumulative += duelist.deck_weights[index];
            if (selection < cumulative) {
                deck.push_back(cards[index].id);
                chosen = true;
                break;
            }
        }
        if (!chosen) {
            add_error(result.errors, "invalid_retail_weights", "Weighted selection did not resolve a card for '" + duelist.id + "'");
            return result;
        }
    }
    result.value = std::move(deck);
    return result;
}

// USA 800245a0: produce the opponent after the player's 160 swaps.
// Unlike New Game there is no RNG advance per scanned card. A fourth
// copy consumes its roll but is never inserted. Keep the old template
// generator separate: fixed decks form part of existing pack locks.
bool deal_opponent(const RetailCache& cache,std::string_view id,MatchConfig& config) {
    const auto* ai=cache.opponent(id);
    if (!ai || ai->deck_weights.size()!=722 || cache.cards().size()<722) return false;
    std::array<unsigned,722> ends{}, copies{};
    unsigned total=0;
    for (unsigned i=0;i<ends.size();++i) {
        if (cache.cards()[i].retail_id!=i+1 || ai->deck_weights[i]>2048-total) return false;
        ends[i]=total+=ai->deck_weights[i];
    }
    if (total!=2048) return false;
    PsxRng rng(config.seed);
    for (unsigned i=0;i<320;++i) (void)rng.rand15();
    auto& deck=config.starting_decks[1];
    while (deck.size()<40 && config.opponent_rolls<kMaxOpponentRolls) {
        ++config.opponent_rolls;
        const auto it=std::upper_bound(ends.begin(),ends.end(),rng.rand15()&2047U);
        const auto index=static_cast<std::size_t>(it-ends.begin());
        if (copies[index]==3) continue;
        ++copies[index];
        deck.push_back(cache.cards()[index].id);
    }
    return deck.size()==40;
}

Status validate_parsed_retail(const detail::ParsedRetailData& parsed, const RetailCacheLoadOptions& options) {
    Status status;
    if (!valid_sha256(parsed.source_bin_sha256)) {
        add_error(status.errors, "invalid_source_hash", "Retail cache source BIN SHA-256 is invalid");
    } else if (options.require_supported_disc && parsed.source_bin_sha256 != kSupportedRetailBinSha256) {
        add_error(status.errors, "unsupported_disc", "Native play is locked to the supported USA SLUS_014.11 image");
    }
    if (options.require_supported_disc && parsed.profile != "usa-slus-01411-v1") {
        add_error(status.errors, "unsupported_profile", "Native play is locked to profile usa-slus-01411-v1");
    }
    if (!valid_sha256(parsed.payload_sha256)) {
        add_error(status.errors, "invalid_payload_hash", "Retail cache payload SHA-256 is invalid");
    } else if (options.require_supported_disc && parsed.normalized &&
        parsed.payload_sha256 != kSupportedRetailPayloadSha256) {
        add_error(status.errors, "unsupported_payload", "Native gameplay payload does not match the supported contract-v1 cache");
    }
    if (options.require_exact_retail_counts &&
        (parsed.cards.size() != 722U || parsed.opponents.size() != 39U || parsed.fusions.size() != 25131U)) {
        add_error(
            status.errors,
            "retail_count_mismatch",
            "Retail cache must contain exactly 722 cards, 39 duelists, and 25131 fusion rules");
    }
    if (parsed.cards.empty() || parsed.opponents.empty()) {
        add_error(status.errors, "retail_catalog_empty", "Retail cache has no cards or duelists");
        return status;
    }
    std::set<std::string, std::less<>> card_ids;
    for (const auto& card : parsed.cards) {
        if (!is_retail_id(card.id) || card.name.empty() || card.attack < 0 || card.defense < 0) {
            add_error(status.errors, "invalid_retail_card", "Invalid retail card definition '" + card.id + "'");
        }
        if (!valid_private_asset_path(card.thumbnail_path) || !valid_private_asset_path(card.full_art_path)) {
            add_error(status.errors, "invalid_asset_path", "Retail card '" + card.id + "' has an unsafe asset path");
        }
        if (!card_ids.insert(card.id).second) add_error(status.errors, "duplicate_id", "Retail card id '" + card.id + "' is repeated");
    }
    std::set<std::string, std::less<>> duelist_ids;
    for (const auto& duelist : parsed.opponents) {
        if (!is_retail_id(duelist.id) || duelist.name.empty()) {
            add_error(status.errors, "invalid_retail_duelist", "Invalid retail duelist definition '" + duelist.id + "'");
        }
        if (!duelist_ids.insert(duelist.id).second) add_error(status.errors, "duplicate_id", "Retail duelist id '" + duelist.id + "' is repeated");
        for (const auto* table : {&duelist.deck_weights, &duelist.drop_pools.sa_pow, &duelist.drop_pools.bcd_pow, &duelist.drop_pools.sa_tec}) {
            if (table->size() != parsed.cards.size()) {
                add_error(status.errors, "invalid_retail_weights", "Duelist '" + duelist.id + "' has a weight table with the wrong length");
            }
        }
        if (std::accumulate(duelist.deck_weights.begin(), duelist.deck_weights.end(), std::uint64_t{0}) == 0U) {
            add_error(status.errors, "invalid_retail_weights", "Duelist '" + duelist.id + "' has an empty deck pool");
        }
    }
    for (const auto& fusion : parsed.fusions) {
        if (!card_ids.contains(fusion.left_card_id) || !card_ids.contains(fusion.right_card_id) || !card_ids.contains(fusion.result_card_id)) {
            add_error(status.errors, "missing_card", "Retail fusion '" + fusion.id + "' references a missing card");
        }
    }
    return status;
}

void observe_events(RetailFreeDuelSession& session, const Action& action, const std::vector<Event>& events) {
    if (session.schema_version>=3) detail::battle_rng(session.duel_rng,action,events,session.match->config().rules>=2);
    auto& metrics = session.metrics[action.actor];
    if (action.actor == 0U) {
        ++session.player_actions;
        if (action.type == ActionType::Attack) ++session.player_attacks;
    } else {
        ++session.opponent_actions;
    }
    for (const auto& event : events) {
        if (event.type == EventType::MonsterDestroyed && event.actor == 0U) ++session.player_monsters_destroyed;
        if (event.type == EventType::TurnEnded) ++metrics.turns;
        if (event.type == EventType::CardPlayed) {
            if (event.detail=="trap" || event.detail=="fake_trap" || event.detail=="decoy_trap") { ++session.metrics[event.actor].traps; continue; }
            if (event.detail=="ritual_summon" || event.detail=="discard_trap") continue;
            if (event.detail=="set_magic") { ++metrics.sets; continue; }
            const bool combined=event.detail=="chain" || event.detail=="field_chain" || event.detail=="chain_magic";
            const bool chain_effect=(action.type==ActionType::Chain || action.type==ActionType::FieldChain) && !combined;
            if (((action.type==ActionType::Cast || action.type==ActionType::Activate) && !combined) ||
                action.type==ActionType::StockCast || chain_effect) {
                if (event.detail=="equip") ++metrics.equips;
                else if (event.detail!="equip_miss") ++metrics.spells;
                continue;
            }
            metrics.fusions += event.fusions;
            metrics.equips += event.equips;
            if (event.detail!="monster_played") ++metrics.combos;
            if (action.face_down || action.type==ActionType::StockSet ||
                event.set_replacement ||
                (action.type==ActionType::StockChain && event.detail=="monster_played")) ++metrics.sets;
        }
        if (event.type==EventType::MonsterDestroyed && event.actor!=action.actor && event.detail=="battle") {
            ++metrics.destroyed;
            if (std::none_of(events.begin(),events.end(),[](const Event& e) {
                return e.type==EventType::LifePointsChanged;
            })) ++session.metrics[event.actor].defense_losses;
        }
        if (event.type == EventType::LifePointsChanged && event.detail=="battle_damage") {
            // Damage to the targeted monster's owner excludes both direct
            // hits and defensive losses. A repelled attacker survives only
            // against a monster in defense position.
            if (event.actor!=action.actor) ++metrics.attack_wins;
            else if (std::none_of(events.begin(),events.end(),[](const Event& e) {
                return e.type==EventType::MonsterDestroyed;
            })) ++session.metrics[1-action.actor].defense_wins;
        }
    }
}

RetailFreeDuelResult compute_result(const RetailCache& cache, RetailFreeDuelSession& session) {
    RetailFreeDuelResult result;
    if (!session.match) return result;
    const auto& state = session.match->state();
    result.winner = state.winner;
    result.turns = state.turn_number;
    result.recorded_actions = session.replay.actions.size();
    if (session.versus()) {
        // The rank belongs to whoever won. Nobody receives a card.
        if (state.winner<0 || !cache.grading()) return result;
        const auto winner=static_cast<std::size_t>(state.winner);
        auto metrics=session.metrics[winner];
        metrics.draws=static_cast<int>(state.players[winner].draw_index);
        metrics.lp=state.players[winner].life_points;
        result.rank=DuelGrading::rank(cache.grading()->score(metrics,state.players[1-winner].life_points>0));
        return result;
    }
    if (state.winner == 0 && session.schema_version>=2 && cache.grading()) {
        auto metrics=session.metrics[0];
        metrics.draws=static_cast<int>(state.players[0].draw_index);
        metrics.lp=state.players[0].life_points;
        result.rank=DuelGrading::rank(cache.grading()->score(metrics,state.players[1].life_points>0));
    } else if (state.winner == 0) {
        const auto player_lp = state.players[0].life_points;
        if (state.turn_number <= 8U && player_lp >= 6000) result.rank = "S-POW";
        else if (state.turn_number <= 14U && player_lp >= 4000) result.rank = "A-POW";
        else if (state.turn_number <= 22U) result.rank = "B-POW";
        else if (state.turn_number <= 32U) result.rank = "C-POW";
        else result.rank = "D-POW";
    } else {
        result.rank = "D-POW";
        return result;
    }

    const auto* opponent = cache.opponent(session.opponent_id);
    if (!opponent) return result;
    const auto win=[&](const std::string& id) {
        if (result.reward_card_id.empty()) {
            result.reward_card_id = id;
            result.reward_name = cache.card(id)->name;
        }
        if (session.drops) result.spoils.push_back(id);
    };
    // The victory lettering before 80021840 consumes fourteen draws,
    // independent of confirmation time. Keep legacy rewards reproducible.
    auto rng=session.duel_rng;
    if (session.schema_version<3)
        rng=PsxRng(session.seed ^ 0xa5a55a5aU ^ static_cast<std::uint32_t>(session.replay.actions.size()));
    else for (unsigned i=0;i<14;++i) (void)rng.rand15();
    if (opponent->id.starts_with("mod:")) {
        // A guest's first deck slot is their signature prize. The shuffled
        // match order must not affect the prize or its replay verification.
        // Guests have no drop table, so further cards come from their deck.
        const auto& deck = cache.content().duelist(opponent->id)->deck;
        win(deck.front());
        for (unsigned i=1;i<session.drops;++i) win(deck[rng.rand15()%deck.size()]);
        return result;
    }
    for (unsigned i=0;i<std::max(1U,session.drops);++i) {
        const auto prize = session.drops ? RetailFreeDuelResult::draw_spoil(opponent->drop_pools,rng) :
            result.draw_prize(opponent->drop_pools,rng);
        if (prize && prize<=cache.cards().size()) win(cache.cards()[prize-1].id);
    }
    if (session.schema_version>=3) session.duel_rng=rng;
    return result;
}

void finish_if_complete(const RetailCache& cache, RetailFreeDuelSession& session) {
    if (session.result || !session.match || session.match->state().winner < 0) return;
    session.result = compute_result(cache, session);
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
    if ((value.size() % 2U) != 0U || value.size() > kMaximumRetailFileBytes * 2U) return std::nullopt;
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

class WireReader {
public:
    explicit WireReader(std::string_view bytes) : input_(std::string(bytes)) {}

    bool label(std::string_view expected) {
        last_.clear();
        return static_cast<bool>(input_ >> last_) && last_ == expected;
    }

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

    // Tells optional records apart after a label did not match.
    [[nodiscard]] bool last_label_is(std::string_view expected) const { return last_==expected; }

    bool end() {
        std::string extra;
        return !(input_ >> extra);
    }

private:
    std::istringstream input_;
    std::string last_;
};

template <typename T>
Result<T> wire_error(std::string message) {
    Result<T> result;
    add_error(result.errors, "invalid_free_duel_save", std::move(message));
    return result;
}

std::optional<DuelGrading> read_grading(const std::filesystem::path& root) {
    std::ifstream file(root/"files"/"DATA"/"WA_MRG.MRG",std::ios::binary);
    std::string bytes(200,'\0');
    if (!file.seekg(0xe9aed0).read(bytes.data(),200) ||
        detail::sha256(bytes)!="dffacc55349f6b565d9e9a70db20ce9fe5f5ef5702a5bcc7c35926b764af28e0")
        return std::nullopt;
    std::size_t offset=0;
    const auto word=[&]() {
        const int lo=static_cast<unsigned char>(bytes[offset++]);
        return lo+256*static_cast<std::int8_t>(bytes[offset++]);
    };
    DuelGrading table;
    for (auto& row:table.rows) {
        int last=0;
        for (auto& band:row) {
            band={word(),word()};
            if (band.limit<=last) return std::nullopt;
            last=band.limit;
        }
        if (last!=32767) return std::nullopt;
    }
    return table;
}

std::optional<RetailStrategy> read_strategy(const std::filesystem::path& root) {
    const auto slice = [&](const char* file, std::streamoff offset, std::size_t size, std::string_view sha) {
        std::string bytes(size,'\0');
        std::ifstream stream(root / "files" / file,std::ios::binary);
        if (!stream.seekg(offset).read(bytes.data(),static_cast<std::streamsize>(size)) ||
            detail::sha256(bytes)!=sha) bytes.clear();
        return bytes;
    };
    const auto hand = slice("DATA/WA_MRG.MRG",0xbbf000,0x1800,
        "0cda7f9ce737e35c5b010acc00a4d4c3b6424f66e9f377cbf0cfe0cdeb9465bb");
    const auto field = slice("DATA/WA_MRG.MRG",0xbc0800,0x1800,
        "d8bf4e5b8d135721ac2e2a45e45ca8c6b1d9d3ade9e5c9dbb668130f127e2fac");
    const auto settings = slice("SLUS_014.11",0x81ff0,360,
        "f4856db367387aece3b4433391f65c77f328272d1258ab7240a233757bbd274a");
    if (hand.empty() || field.empty() || settings.empty()) return std::nullopt;
    const auto word = [](const std::string& bytes, std::size_t i) {
        return static_cast<unsigned char>(bytes[i]) + 256*static_cast<unsigned char>(bytes[i+1]);
    };
    RetailStrategy strategy;
    for (std::size_t i=0; i<strategy.profiles.size(); ++i) {
        auto& profile = strategy.profiles[i];
        const auto pos = 9*(i+1);
        profile.opening_window = settings[pos];
        profile.low_life = 100*settings[pos+1];
        profile.reserve = settings[pos+2];
        profile.search_depth = 1+settings[pos+3];
        profile.response_depth = settings[pos+4];
        profile.back_row_caution = settings[pos+7];
        profile.blind_attack_chance = settings[pos+8];
        for (std::size_t p=0x1e; p<0x54; p+=9)
            if (word(hand,p+1)==static_cast<int>(i+1)) profile.sees_set = true;
        for (std::size_t j=0; j<2; ++j) {
            auto& branch = profile.branches[j];
            const auto start = (j==0 ? 0x47cU : 0x8c0U)+19*i;
            branch.chances = {word(hand,start+1),word(hand,start+9)};
            branch.destinations = {word(hand,start+6),word(hand,start+14),word(hand,start+17)};
        }
    }
    // Repeated item comparisons that jump to the same defend instruction.
    for (std::size_t p=0x904; p<0xabc; p+=22)
        strategy.blockers.push_back(static_cast<std::uint32_t>(word(field,p+1)));
    for (std::size_t p=0xc9d; p<0xce5; p+=9)
        strategy.hold_attack.push_back(static_cast<std::uint32_t>(word(field,p+1)));
    return strategy;
}

// Partial translations of the two 0x1800-byte scripts. No instructions
// from the cache are executed. Searches visit distinct slots in hand
// order, require successful intermediate recipes and prefer shorter ties.
std::optional<Action> scripted_summon(const RetailCache& cache, const Match& match,
                                      const RetailStrategy::Profile& profile,PsxRng& rng,unsigned duelist) {
    const auto& state=match.state();
    const auto& us = state.players[1];
    const auto& them = state.players[0];
    if (state.played_this_turn || us.hand.empty() || us.hand.size()>5) return std::nullopt;
    const auto power = [](const CardDefinition& c) { return std::max(c.attack,c.defense); };
    const auto& data = match.battle_content();
    // WA 24c / 10e0: select the strongest and weakest slots by live
    // stats, then compare the selected cards by ID. Even when choosing
    // the weakest, ties retain the first slot, not the last.
    struct Row {
        int strongest=-1;
        int weakest=10000;
        int weak_slot=-1;
        const CardDefinition* high=nullptr;
        const CardDefinition* low=nullptr;
    };
    const auto scan=[&](const PlayerState& player,bool opponent) {
        Row row;
        for (std::size_t i=0;i<player.field.size();++i) {
            const auto& slot=player.field[i];
            if (opponent && slot.face_down && !profile.sees_set) continue;
            const auto* card=data.card(slot.card_id);
            if (!card) continue;
            const int live=std::clamp(power(*card)+slot.equipment,0,9999);
            if (live>row.strongest) {
                row.strongest=live;
                row.high=card;
            }
            if (live<row.weakest) {
                row.weakest=live;
                row.low=card;
                row.weak_slot=static_cast<int>(i);
            }
        }
        return row;
    };
    const auto* threat=scan(them,true).high;
    const auto own=scan(us,false);
    const int theirs=threat ? power(*threat) : -1;
    const int ours=own.high ? power(*own.high) : -1;
    const int weakest=own.low ? power(*own.low) : 10000;
    const int weakest_slot=own.weak_slot;
    int best = -1;
    int best_slot = 0;
    for (int i=0; i<static_cast<int>(us.hand.size()); ++i) {
        const auto* card=data.card(us.hand[static_cast<std::size_t>(i)]);
        if (!card || card->kind!=CardKind::Monster) continue;
        const int score=power(*card);
        if (score>best) {
            best=score;
            best_slot=i;
        }
    }
    // When the other row is visible, WA 10e0 tries a single
    // monster before falling through to 113e. Otherwise 31d may
    // branch into a hand fusion or back-row search even on turn two.
    const bool opening=state.turn_number==2 && us.field.empty() && us.draw_index==5;
    const bool answer=ours<0 && theirs>=0;
    // The hand and the undrawn cards this rival may exchange for one of it.
    const auto available=us.hand.size()+(us.hand.size()==5 ?
        std::min(us.deck.size()-us.draw_index,static_cast<std::size_t>(std::max(5,profile.opening_window)-5)) : 0);
    const auto back_row=[&](bool respond=false) -> std::optional<Action> {
        const auto it=std::find(us.back_row.begin(),us.back_row.end(),std::string{});
        const int dest=static_cast<int>(it-us.back_row.begin());
        int priority=100;
        std::optional<Action> choice;
        for (std::size_t i=0;i<available;++i) {
            const bool stock=i>=us.hand.size();
            const auto index=stock ? us.draw_index+i-us.hand.size() : i;
            const auto& id=stock ? us.deck[index] : us.hand[i];
            const auto* def=data.card(id);
            if (!def || def->kind==CardKind::Monster || !data.playable(id)) continue;
            int value=def->kind==CardKind::Trap ? 40 : data.equipment(id) ? 41 :
                data.ritual_recipe(id) ? 43 : 42;
            bool cast=false;
            if (respond) {
                // 113e: when both rows have monsters, register 0b points
                // to the strongest known enemy. With no friendly monster
                // it instead reads an empty slot (Dragon, zero ATK).
                constexpr unsigned order[]={329,653,656,660,662,663,664,349,669,661,
                                            337,686,685,684,683,682,681,690,348,336};
                if (const auto* info=cache.card(id)) {
                    const auto n=info->retail_id;
                    const auto p=std::find(std::begin(order),std::end(order),n);
                    if (p==std::end(order)) continue;
                    if (p<std::begin(order)+7 && (answer ? n!=329 :
                            !threat || !data.targeted_by(n,threat->id))) continue;
                    if (n==661 && (answer || !threat || threat->attack<1500)) continue;
                    if (n==348 && them.attack_lock) continue;
                    if (n==336 && them.field.size()<=us.field.size()) continue;
                    value=static_cast<int>(p-std::begin(order));
                    cast=n<681;
                }
            }
            if (value>=priority || (!cast && it==us.back_row.end())) continue;
            priority=value;
            const auto type=cast ? (stock ? ActionType::StockCast : ActionType::Cast) :
                                   (stock ? ActionType::StockMagic : ActionType::SetMagic);
            choice=Action{type,1,static_cast<int>(index),cast ? -1 : dest};
        }
        return choice;
    };
    // Hand script 05e..24b: a damage card that ends the duel, then the
    // terrain the six mages are named for. 299: the feather duster.
    const auto cast=[&](unsigned number) -> std::optional<Action> {
        for (std::size_t i=0;i<available;++i) {
            const bool stock=i>=us.hand.size();
            const auto index=stock ? us.draw_index+i-us.hand.size() : i;
            const auto& id=stock ? us.deck[index] : us.hand[i];
            const auto* info=cache.card(id);
            if (info && info->retail_id==number && data.playable(id))
                return Action{stock ? ActionType::StockCast : ActionType::Cast,1,static_cast<int>(index),-1};
        }
        return std::nullopt;
    };
    const bool guarded=std::any_of(them.back_row.begin(),them.back_row.end(),[](const auto& id) { return !id.empty(); });
    if (match.config().rules>=2) {
        constexpr std::array<int,5> damage{50,100,200,500,1000};
        for (unsigned i=0;i<damage.size() && !guarded;++i)
            if (them.life_points<=damage[i])
                if (const auto blow=cast(343+i)) return blow;
        constexpr std::array<std::array<unsigned,2>,6> mages{{{21,5},{23,1},{25,3},{27,2},{29,4},{34,6}}};
        for (const auto& [mage,terrain]:mages)
            if (duelist==mage && state.terrain!=terrain)
                if (const auto ground=cast(329+terrain)) return ground;
    }
    // Search the window before deciding there is no monster to play.
    // A rival with five spells can still exchange one for a monster.
    std::array<const CardDefinition*,20> window{};
    unsigned count=0;
    for (const auto& id:us.hand) {
        const auto* card=data.card(id);
        window[count++]=card && card->kind==CardKind::Monster ? card : nullptr;
    }
    if (count==5) {
        for (auto i=us.draw_index; i<us.deck.size() && count<static_cast<unsigned>(profile.opening_window); ++i) {
            const auto* card=data.card(us.deck[i]);
            window[count]=card && card->kind==CardKind::Monster ? card : nullptr;
            if (window[count] && power(*card)>best) {
                best=power(*card);
                best_slot=static_cast<int>(count);
            }
            ++count;
        }
    }
    // 24c → 10e0: retain a single equal-or-stronger monster.
    // Otherwise try the defensive spell/trap list before fusion search.
    // 113e waits until fewer than 33 cards are left to draw.
    const auto undrawn=us.hand.size()+us.deck.size()-us.draw_index;
    if (theirs>=0 && ours<=theirs && (answer ? best<0 : best<theirs) && (match.config().rules<2 || undrawn<33+5)) {
        if (const auto reply=back_row(true)) return reply;
    }
    const auto single = [&]() -> std::optional<Action> {
        if (best<0) return back_row();
        const auto* card=window[static_cast<unsigned>(best_slot)];
        if (us.field.size()==5) {
            if (!own.low) return std::nullopt;
            const auto* fusion=data.fusion_result(own.low->id,card->id);
            if (fusion && fusion->kind!=CardKind::Monster) return std::nullopt;
            return Action{ActionType::CpuReplace,1,best_slot+1,weakest_slot,
                          fusion ? fusion->guardian_primary : card->guardian_primary};
        }
        if (opening && best_slot>=5) return Action{ActionType::StockSet,1,best_slot,-1,card->guardian_primary};
        if (best_slot>=5) return Action{ActionType::StockChain,1,best_slot+1,-1,card->guardian_primary};
        return Action{ActionType::Play,1,best_slot,-1,card->guardian_primary,true};
    };
    // 24c and 10e0: an empty field or a stronger visible opponent
    // can be answered with a single hand card. Hand ties take slot one.
    if (answer || (theirs>=0 && ours<=theirs && best>=theirs)) return single();
    int mode = 0xba5;
    if (theirs<0 || ours>theirs) {
        if (match.config().rules>=2 && guarded)
            if (const auto duster=cast(672); duster && rng.rand15()%100<profile.back_row_caution) return duster;
        if (us.life_points<profile.low_life) mode=0xfdb;
        else {
            const auto& branch = profile.branches[weakest>=theirs ? 0 : 1];
            // The field phase continues after these same draws.
            const auto choice = rng.rand15()%100<branch.chances[0] ? 0U :
                (rng.rand15()%100<branch.chances[1] ? 1U : 2U);
            mode=branch.destinations[choice];
        }
    }
    if (mode==0x1042) {
        if (auto card=back_row()) return card;
        return single();
    }
    if (best<0) return back_row();
    const int left=static_cast<int>(us.deck.size()-us.draw_index);
    // Hand script bfe..f65: with nothing stronger in the hand, the terrain
    // that suits its strongest monster on the table. The second choice
    // counts only without the first card.
    const auto settled=[&]() -> std::optional<Action> {
        struct Ground { std::string_view type; std::array<unsigned,2> terrains; };
        constexpr Ground grounds[]={{"dragon",{3,0}},{"spellcaster",{6,0}},{"zombie",{2,0}},{"warrior",{4,0}},
            {"beast-warrior",{4,1}},{"beast",{1,0}},{"winged beast",{3,0}},{"fiend",{6,0}},{"insect",{1,0}},
            {"dinosaur",{2,0}},{"fish",{5,0}},{"sea serpent",{5,0}},{"thunder",{3,5}},{"aqua",{5,0}},
            {"rock",{2,0}},{"plant",{1,0}}};
        const auto* info=match.config().rules>=2 && own.high && best<=ours ? cache.card(own.high->id) : nullptr;
        for (const auto& [type,terrains]:grounds) {
            if (!info || !std::equal(type.begin(),type.end(),info->retail_type.begin(),info->retail_type.end(),
                    [](char a,char b) { return a==(b>='A' && b<='Z' ? b-'A'+'a' : b); })) continue;
            for (const auto terrain:terrains) {
                const auto ground=terrain ? cast(329+terrain) : std::nullopt;
                if (ground && state.terrain!=terrain) return ground;
                if (ground) break;
            }
        }
        return single();
    };
    if (left<=profile.reserve) return settled();
    // Narrow field response first (0xfdb), then the regular search.
    // Store the original positions, not just the resulting monster:
    // displaced cards must go back to the exact stock slots.
    const auto plan = [&](int depth, bool response) -> std::optional<Action> {
        std::optional<Action> selected;
        int highest = 0;
        int shortest = 1;
        const auto search = [&](auto&& visit, const CardDefinition& start, int field, unsigned order,
                                unsigned digits, unsigned used, int length) -> void {
            if (length>=depth) return;
            for (unsigned j=0;j<count;++j) {
                if (!window[j] || (used&(1U<<j))) continue;
                const auto* fused=data.fusion_result(start.id,window[j]->id);
                if (!fused || fused->kind!=CardKind::Monster) continue;
                const auto path=(order<<5)|(j+1);
                const auto hand=digits*10+j+1;
                const auto mask=used|(1U<<j);
                const int value=power(*fused);
                const bool tie=value==highest && length+1<shortest;
                if (value>highest || tie) {
                    highest=value;
                    shortest=length+1;
                    const bool forced=field<0 && us.field.size()==5;
                    const auto type=forced ? ActionType::CpuReplaceChain : mask>=32 ? ActionType::StockChain :
                        field<0 ? ActionType::Chain : ActionType::FieldChain;
                    selected=Action{type,1,static_cast<int>(forced || mask>=32 ? path : hand),field,fused->guardian_primary};
                }
                visit(visit,*fused,field,path,hand,mask,length+1);
            }
        };
        // The response script retries the next weakest monster after
        // rejecting a single-material answer. Its recursive call starts
        // without a reserved hand slot. Ties keep board order.
        std::vector<int> slots;
        for (int i=0;i<static_cast<int>(us.field.size());++i) slots.push_back(i);
        const auto field_card=[&](int i) { return data.card(us.field[static_cast<std::size_t>(i)].card_id); };
        if (response) {
            std::stable_sort(slots.begin(),slots.end(),[&](int a,int b) {
                return power(*field_card(a))<power(*field_card(b));
            });
        }
        for (const int i:slots) {
            const auto* card=field_card(i);
            if (!card || card->kind!=CardKind::Monster) continue;
            if (response || power(*card)>highest) {
                highest=power(*card);
                selected.reset();
                shortest=1;
            }
            // Regular field roots and hand roots share the same scratch
            // array (72bb8 / 72ccc). Exclude the corresponding hand slot
            // during search only. It must NOT be spent by the action.
            search(search,*card,i,0,0,response ? 0U : 1U<<i,1);
            if (response && selected && shortest>2) return selected;
        }
        if (response) return std::nullopt;
        // Compare each single just before its descendants, not up front.
        // An equally strong later single doesn't displace an earlier fusion.
        for (unsigned j=0;j<count;++j) {
            if (!window[j]) continue;
            if (power(*window[j])>highest) {
                highest=power(*window[j]);
                selected.reset();
                shortest=1;
            }
            if (depth>2) search(search,*window[j],-1,j+1,j+1,1U<<j,1);
        }
        if (selected && selected->type==ActionType::CpuReplaceChain) {
            selected->target_index=weakest_slot;
            const auto* result=match.stock_chain_result(*selected);
            if (!result) return std::nullopt;
            selected->guardian=result->guardian_primary;
        }
        return selected;
    };
    if (mode==0xfdb) {
        if (const auto first=plan(profile.response_depth+1,true)) return first;
    }
    if (const auto choice=plan(profile.search_depth,false)) return choice;
    return settled();
}

// Opponent turns drain atomically. Keep temporary holds and random
// draws here, not in saves or the player's change-position action.
struct FieldTurn {
    PsxRng rng;
    unsigned held=0;
    unsigned spent=0; // Back row cards that were turned down.
    std::vector<OpponentLook> looks;
    const bool terrain_stats;
    explicit FieldTurn(const RetailFreeDuelSession& session)
        : rng(session.duel_rng), terrain_stats(session.schema_version>=4) {
        if (session.schema_version>=3) return;
        // Legacy saves and isolated decision probes have no live cursor.
        const auto& state=session.match->state();
        rng=PsxRng(state.rng_state);
        for (std::uint64_t t=2; t<state.turn_number; t+=2) (void)rng.rand15();
    }
    void remove(unsigned slot) {
        const auto below=(1U<<slot)-1;
        held=(held & below) | ((held>>1) & ~below);
    }
};

Action scripted_field(const RetailCache& cache, const Match& match,
                      const RetailStrategy::Profile& profile, FieldTurn& turn) {
    const auto& state=match.state();
    const auto& units = state.players[1].field;
    const auto& data=match.battle_content();
    // The script starts over after every card it turned down.
    const bool thorough=match.config().rules>=2;
    for (;;) {
        int looked=-1;
        if (const auto choice=cache.strategy()->choose_magic(profile,cache,data,state,turn.rng,turn.terrain_stats,
                thorough ? turn.spent : 0U,&looked)) return *choice;
        if (looked<0) break;
        const auto slot=static_cast<unsigned>(looked);
        if (!(turn.spent & (1U<<slot))) turn.looks.push_back({true,slot,OpponentLook::Reason::Refused});
        turn.spent|=1U<<slot;
        if (!thorough) break;
    }
    for (;;) {
        const auto before=turn.rng;
        const auto plan=cache.strategy()->choose_field(profile,cache,data,state,turn.rng,turn.held);
        if (plan.source<0) return Action{ActionType::EndTurn,1};
        const auto slot=static_cast<unsigned>(plan.source);
        if (!plan.strike) turn.held|=1U<<slot;
        if (units[slot].defending!=plan.defend) {
            // Turning upright and striking is one decision in the script.
            if (plan.strike) turn.rng=before;
            return Action{ActionType::ChangePosition,1,plan.source};
        }
        if (plan.strike) return Action{ActionType::Attack,1,plan.source,plan.target};
        turn.looks.push_back({false,slot,plan.defend ? OpponentLook::Reason::AlreadyDefending : OpponentLook::Reason::HoldsAttack});
    }
}

int action_score(const RetailCache& cache, const RetailFreeDuelSession& session, const Action& action) {
    if (!session.match) return std::numeric_limits<int>::min();
    const auto& state = session.match->state();
    const auto actor = action.actor;
    const auto other = static_cast<std::uint8_t>(1U - actor);
    const bool teana = actor == 1U && session.opponent_id == "retail:duelist:02" &&
        cache.source_bin_sha256()==kSupportedRetailBinSha256;
    if (action.type == ActionType::Chain) return std::numeric_limits<int>::min();
    // Workshop rivals and assisted play use a separate policy. Reserve
    // traps for their actual triggers; don't discard them on a tie with End.
    if (action.type==ActionType::SetMagic || action.type==ActionType::Cast || action.type==ActionType::Activate) {
        const auto& us=state.players[actor];
        const auto& them=state.players[other];
        const auto slot=static_cast<std::size_t>(action.source_index);
        const auto& id=action.type==ActionType::Activate ? us.back_row[slot] : us.hand[slot];
        const auto* card=cache.card(id);
        if (action.type==ActionType::SetMagic) return card->kind==CardKind::Trap ? 180000 : 0;
        if (card->kind==CardKind::Trap) return std::numeric_limits<int>::min();
        if (card->kind==CardKind::Ritual) return action.guardian!=GuardianStar::None ? 400000 : -150000;
        if (action.target_index>=0) {
            const auto& monster=us.field[static_cast<std::size_t>(action.target_index)];
            return cache.content().compatible(id,monster.card_id) ? 195000 : -150000;
        }
        if (card->retail_id==336) return them.field.size()>us.field.size() ? 300000 : -150000;
        if (card->retail_id==337) return them.field.empty() ? -150000 : 300000;
        return 160000;
    }
    if (action.type == ActionType::ChangePosition) {
        const auto& slot = state.players[actor].field.at(static_cast<std::size_t>(action.source_index));
        const auto* card = session.match->battle_content().card(slot.card_id);
        if (!card) return std::numeric_limits<int>::min();
        // A position change must never create a cycle during AI drain.
        // A set monster stays hidden. Consult exposed stats only.
        if (actor==0U) return slot.defending ? 50 : std::numeric_limits<int>::min();
        bool defend = teana && card->defense > card->attack + 1000;
        if (teana && !state.players[other].field.empty()) {
            const auto& target = state.players[other].field.front();
            if (!target.face_down) {
                const auto* known = session.match->battle_content().card(target.card_id);
                if (known && card->attack <= (target.defending ? known->defense : known->attack)) defend = true;
            }
        }
        if (!slot.defending && defend) return 170000;
        if (slot.defending && !defend) return 170000;
        return std::numeric_limits<int>::min();
    }
    if (action.type == ActionType::Fuse) {
        // Fusion policy is opt-in for Studio rivals only. Compare legal
        // results to ordinary summons without reading the opposing hand.
        const auto* rival = actor == 1 && session.opponent_id.starts_with("mod:")
            ? cache.opponent(session.opponent_id) : nullptr;
        if (!rival || rival->ai_level < 2) return std::numeric_limits<int>::min();
        const auto& hand = state.players[actor].hand;
        const auto* fused = session.match->battle_content().fusion_result(hand.at(static_cast<std::size_t>(action.source_index)),
                                                        hand.at(static_cast<std::size_t>(action.target_index)));
        return fused ? 199999 + fused->attack * 10 + fused->defense : std::numeric_limits<int>::min();
    }
    if (action.type == ActionType::Play) {
        const auto index = static_cast<std::size_t>(action.source_index);
        if (index >= state.players[actor].hand.size()) return std::numeric_limits<int>::min();
        const auto* card = session.match->battle_content().card(state.players[actor].hand[index]);
        if (teana && card) return 200000 + std::max(card->attack,card->defense);
        return card ? 200000 + card->attack * 10 + card->defense : 0;
    }
    if (action.type == ActionType::Attack) {
        const auto source = static_cast<std::size_t>(action.source_index);
        if (source >= state.players[actor].field.size()) return std::numeric_limits<int>::min();
        const auto& attacker_field = state.players[actor].field[source];
        const auto* attacker = session.match->battle_content().card(attacker_field.card_id);
        if (!attacker) return 0;
        if (action.target_index < 0) return 150000 + attacker->attack;
        const auto target = static_cast<std::size_t>(action.target_index);
        if (target >= state.players[other].field.size()) return std::numeric_limits<int>::min();
        const auto& defender_field = state.players[other].field[target];
        // The traced opening opponent attacked an unknown stronger target
        // but passed against exposed equal/stronger targets. Do not consult
        // the hidden card or its guardian when scoring this attack.
        if (defender_field.face_down) return 110000 + attacker->attack;
        const auto* defender = session.match->battle_content().card(defender_field.card_id);
        if (!defender) return 0;
        auto attack = attacker->attack+attacker_field.equipment;
        auto defense = (defender_field.defending ? defender->defense : defender->attack)+defender_field.equipment;
        if (guardian_advantage(attacker_field.guardian, defender_field.guardian)) attack += 500;
        if (guardian_advantage(defender_field.guardian, attacker_field.guardian)) defense += 500;
        const auto difference = attack - defense;
        if (difference > 0) return 120000 + difference + defender->attack;
        if (actor==1U || difference<0) return -110000 + difference;
        if (difference == 0) return 80000 + defender->attack;
        return difference;
    }
    return -100000;
}

}  // namespace

std::optional<Action> RetailStrategy::choose_magic(const Profile& profile,
        const RetailCache& cache, const ContentRegistry& data, const MatchState& state,
        PsxRng& rng, bool terrain_stats, unsigned spent, int* looked) const {
    const auto& us=state.players[1];
    const auto& them=state.players[0];
    // WA field 06e..874. Priority is by item, then by slot. A card that
    // fails its test is spent for this turn (8e3).
    constexpr unsigned equip=1001,ritual=1002;
    constexpr unsigned order[]={672,343,344,345,346,347,338,339,340,341,342,
        equip,ritual,350,348,320,329,653,656,660,662,663,664,349,669,661,
        337,330,331,332,333,334,335,336};
    const auto end=std::end(order);
    auto best=end;
    int source=-1;
    for (unsigned i=0;i<us.back_row.size();++i) {
        const auto& id=us.back_row[i];
        if (id.empty() || (spent & (1U<<i))) continue;
        const auto* info=cache.card(id);
        if (!info) continue;
        const auto key=data.equipment(id) ? equip : data.ritual_recipe(id) ? ritual : info->retail_id;
        const auto p=std::find(std::begin(order),best,key);
        if (p==best) continue;
        best=p;
        source=static_cast<int>(i);
    }
    if (best==end) return std::nullopt;
    if (looked) *looked=source;
    const auto k=*best;
    const auto activate=[&](bool use,int target=-1) -> std::optional<Action> {
        if (!use) return std::nullopt;
        return Action{ActionType::Activate,1,source,target};
    };
    const auto cautious=[&] {
        return std::any_of(them.back_row.begin(),them.back_row.end(),
            [](const auto& id) { return !id.empty(); }) && rng.rand15()%100<profile.back_row_caution;
    };
    if (k==672) return activate(cautious());
    if (k>=338 && k<=347)
        return activate(us.life_points<them.life_points && (us.life_points>profile.low_life || !cautious()));
    if (k==equip) {
        for (unsigned i=0;i<us.field.size();++i)
            if (data.compatible(us.back_row[static_cast<unsigned>(source)],us.field[i].card_id))
                return activate(true,static_cast<int>(i));
        return std::nullopt;
    }
    if (k==ritual) {
        // WA opcode 26 checks the live field and consumes each match once.
        // An incomplete first recipe also prevents trying a later one.
        const auto* result=data.ritual_result(us.back_row[static_cast<unsigned>(source)],us);
        if (!result) return std::nullopt;
        return Action{ActionType::Activate,1,source,-1,result->guardian_primary};
    }
    if (k==350)
        return activate(them.field.size()>us.field.size() && std::all_of(them.field.begin(),them.field.end(),
            [](const FieldCard& c) { return c.face_down; }));
    if ((k==320 && us.attack_lock) || (k==348 && them.attack_lock)) return std::nullopt;
    // WA selects slots by live stats including equips. 8002cbf4 then
    // looks up the ID again, adding 8002497c's active terrain modifier
    // but no equipment. Keep the unmodified lookup on v1-v3 replays.
    struct Side {
        std::array<int,5> attacks{};
        std::size_t size=0;
        const CardDefinition* chosen=nullptr;
        int power=-1;
    };
    const auto scan=[&](const PlayerState& player,bool opponent) {
        Side side;
        for (const auto& unit:player.field) {
            if (opponent && unit.face_down && !profile.sees_set) continue;
            const auto* card=data.card(unit.card_id);
            if (!card || side.size>=side.attacks.size()) continue;
            const int atk=std::clamp(card->attack+unit.equipment,0,9999);
            const int def=std::clamp(card->defense+unit.equipment,0,9999);
            side.attacks[side.size++]=atk;
            const int score=k==320 ? (opponent ? -atk : atk) : std::max(atk,def);
            if (side.chosen && score<=side.power) continue;
            side.power=score;
            side.chosen=terrain_stats ? card : cache.content().card(unit.card_id);
        }
        return side;
    };
    auto a=scan(us,false);
    auto b=scan(them,true);
    if (!b.chosen) return std::nullopt;
    if (k==320) {
        if (!a.chosen) return std::nullopt;
        if (a.chosen->attack-b.chosen->attack>=them.life_points) return activate(true);
        if (us.field.size()<them.field.size()) return std::nullopt;
        std::sort(a.attacks.rbegin(),a.attacks.rend());
        std::sort(b.attacks.rbegin(),b.attacks.rend());
        for (unsigned i=0;i<b.size && b.attacks[i];++i)
            if (a.attacks[i]<=b.attacks[i]) return std::nullopt;
        return activate(b.attacks[0]>0);
    }
    const auto ours=a.chosen ? std::max(a.chosen->attack,a.chosen->defense) : 0;
    const auto theirs=std::max(b.chosen->attack,b.chosen->defense);
    if (ours>theirs) return std::nullopt;
    switch (k) {
    case 348: return activate(ours<theirs);
    case 349: case 669: return activate(true);
    case 661: return activate(b.chosen->attack>=1500);
    case 337: return activate(them.field.size()>=us.field.size());
    case 336: return activate(them.field.size()>us.field.size());
    case 329: case 653: case 656: case 660: case 662: case 663: case 664:
        return activate(data.targeted_by(k,b.chosen->id));
    }
    if (k<330 || k>335 || state.terrain==k-329) return std::nullopt;
    // The script uses type 0 (Dragon) when there is no friendly target.
    const int own=data.terrain_modifier(a.chosen ? std::string_view(a.chosen->id) : "retail:0001",k-329);
    const int foe=data.terrain_modifier(b.chosen->id,k-329);
    return activate(own>=0 && foe<=0 && own>foe);
}

RetailStrategy::FieldChoice RetailStrategy::choose_field(const Profile& profile,
        const RetailCache& cache, const ContentRegistry& data, const MatchState& state,
        PsxRng& rng, unsigned held) const {
    const auto& us=state.players[1];
    const auto& foes=state.players[0].field;
    struct Candidate { int slot, power; std::uint32_t id; GuardianStar star; };
    std::array<Candidate,5> ready{};
    unsigned count=0;
    int strongest=-1;
    for (unsigned i=0;i<us.field.size() && i<ready.size();++i) {
        const auto& unit=us.field[i];
        if (unit.has_attacked || (held & (1U<<i))) continue;
        const auto* info=cache.card(unit.card_id);
        const auto* card=data.card(unit.card_id);
        if (!card) continue;
        const int power=std::clamp(card->attack+unit.equipment,0,9999);
        ready[count]={static_cast<int>(i),power,info ? info->retail_id : 0,unit.guardian};
        if (strongest<0 || power>ready[static_cast<unsigned>(strongest)].power)
            strongest=static_cast<int>(count);
        ++count;
    }
    if (!count) return {};
    // WA field 904: table order precedes slot order.
    for (const auto id:blockers)
        for (unsigned i=0; i<count; ++i)
            if (ready[i].id==id) return {ready[i].slot,-1,false,true};
    const auto& first=ready[static_cast<unsigned>(strongest)];
    if (!us.attack_lock) {
        // WA field: test for a finishing blow before the regular
        // strongest-target search. Working ATK selects both slots,
        // printed ATK supplies the inclusive LP test (no star bonus).
        // Hidden monsters stay invisible to ordinary duelists.
        const auto life=state.players[0].life_points;
        if (life>0) {
            int weakest=-1;
            int lowest=10000;
            for (unsigned j=0; j<foes.size(); ++j) {
                const auto& foe=foes[j];
                if (foe.defending || (foe.face_down && !profile.sees_set)) continue;
                const auto* card=data.card(foe.card_id);
                if (!card) continue;
                const int attack=std::clamp(card->attack+foe.equipment,0,9999);
                if (attack<lowest) {
                    weakest=static_cast<int>(j);
                    lowest=attack;
                }
            }
            if (weakest>=0) {
                const auto* source=data.card(us.field[static_cast<unsigned>(first.slot)].card_id);
                const auto* target=data.card(foes[static_cast<unsigned>(weakest)].card_id);
                if (source->attack-target->attack>=life)
                    return {first.slot,weakest,true};
            }
        }
        // B63 / BA3: exposed attackers first, then defenders. Keep the
        // first tied target, then the cheapest strict winner (71B64).
        for (const bool defending:{false,true}) {
            FieldChoice best;
            int highest=-1;
            for (unsigned j=0;j<foes.size();++j) {
                const auto& foe=foes[j];
                if (foe.defending!=defending || (foe.face_down && !profile.sees_set)) continue;
                const auto* card=data.card(foe.card_id);
                if (!card) continue;
                const int threat=std::clamp((defending ? card->defense : card->attack)+foe.equipment,0,9999);
                if (threat<=highest) continue;
                int cheapest=9999;
                for (unsigned k=0;k<count;++k) {
                    const auto& unit=ready[k];
                    const int bonus=guardian_advantage(unit.star,foe.guardian) ? 500 :
                        guardian_advantage(foe.guardian,unit.star) ? -500 : 0;
                    if (unit.power>=cheapest || unit.power+bonus<=threat) continue;
                    best={unit.slot,static_cast<int>(j),true};
                    highest=threat;
                    cheapest=unit.power;
                }
            }
            if (best.strike) return best;
        }
        // BE3 / C33: one roll per unknown slot, never read its identity.
        if (!profile.sees_set)
            for (unsigned j=0;j<foes.size();++j)
                if (foes[j].face_down && rng.rand15()%100<profile.blind_attack_chance)
                    return {first.slot,static_cast<int>(j),true};
        if (foes.empty()) return {first.slot,-1,true};
    }
    // C7F: a few monsters stay in attack even with no winning target.
    return {first.slot,-1,false,
        std::find(hold_attack.begin(),hold_attack.end(),first.id)==hold_attack.end()};
}

int DuelGrading::score(const DuelMetrics& m, bool deck_out) const {
    const std::array values{m.turns,m.attack_wins,m.defense_wins,m.sets,m.spells,
                            m.traps,m.draws,m.lp,m.fusions,m.equips};
    int value=50+(deck_out ? -40 : 2);
    for (std::size_t i=0; i<rows.size(); ++i) {
        for (const auto& band:rows[i]) {
            if (values[i]>=band.limit) continue;
            value+=band.points;
            break;
        }
    }
    return value;
}

std::string DuelGrading::rank(int score) {
    const int bounded=std::clamp(score,0,99);
    const int strength=bounded<50 ? 99-bounded : bounded;
    return std::string(1,"DCBAS"[(strength-50)/10])+(bounded<50 ? "-TEC" : "-POW");
}

int RetailFreeDuelResult::star_chips() const {
    if (winner!=0 || rank.empty()) return 0;
    const auto index=std::string_view("DCBAS").find(rank.front());
    return index==std::string_view::npos ? 0 : static_cast<int>(index)+1;
}

namespace {
// The one-based card number, or zero for an empty table.
std::size_t draw_from(const std::vector<std::uint32_t>& table, PsxRng& rng) {
    const auto total = std::accumulate(table.begin(), table.end(), std::uint64_t{0});
    if (!total) return 0;
    // All USA pools total 2048. Keep other totals for test catalogs.
    auto draw = rng.rand15() % total;
    for (std::size_t i = 0; i < table.size(); ++i) {
        if (draw < table[i]) return i+1;
        draw -= table[i];
    }
    return 0;
}
} // namespace

std::size_t RetailFreeDuelResult::draw_prize(const RetailDropPools& pools, PsxRng& rng) const {
    const int chips = star_chips();
    if (!chips) return 0;
    const auto& table = chips < 4 ? pools.bcd_pow :
        rank.ends_with("TEC") ? pools.sa_tec : pools.sa_pow;
    return draw_from(table,rng);
}

std::vector<std::string> RetailFreeDuelResult::prizes() const {
    if (!spoils.empty() || reward_card_id.empty()) return spoils;
    return {reward_card_id};
}

std::size_t RetailFreeDuelResult::draw_spoil(const RetailDropPools& pools, PsxRng& rng) {
    // Two draws, because the generator has only 32768 values: one draw over
    // all three tables would favor the cards at the front.
    const std::array tables{&pools.sa_pow,&pools.bcd_pow,&pools.sa_tec};
    return draw_from(*tables[rng.rand15()%tables.size()],rng);
}

std::optional<StarterDeck> RetailCache::starter_deck(std::uint32_t seed) const {
    if (starter_pools_[0].empty()) return std::nullopt;
    StarterDeck out;
    PsxRng rng(seed);
    std::array<unsigned,723> copies{};
    for (unsigned group=0;group<starter_pools_.size();++group) {
        for (unsigned remaining=starter_sizes[group];remaining;) {
            const auto number=starter_pools_[group][rng.rand15()&2047U];
            // The original advances even for zero-weight entries in its
            // linear scan, and even when rejecting a fourth copy.
            for (unsigned i=0;i<number;++i) (void)rng.rand15();
            if (copies[number]>=3) continue;
            ++copies[number];
            --remaining;
            out.cards.push_back("retail:"+std::to_string(10000+number).substr(1));
        }
    }
    out.calls=rng.calls();
    out.final_state=rng.state();
    return out;
}

unsigned RetailCache::campaign_terrain(std::string_view id) const noexcept {
    const auto* rival=opponent(id);
    return rival && rival->retail_id>0 && rival->retail_id<campaign_terrain_.size()
        ? campaign_terrain_[rival->retail_id] : 0;
}

const RetailCardInfo* RetailCache::card(std::string_view id) const noexcept {
    return find_card(id.starts_with("mod:") ? workshop_cards_ : cards_, id);
}

const RetailDuelistInfo* RetailCache::opponent(std::string_view id) const noexcept {
    const auto found = std::find_if(opponents_.begin(), opponents_.end(), [&](const RetailDuelistInfo& value) {
        return value.id == id;
    });
    return found == opponents_.end() ? nullptr : &*found;
}

Result<RetailCache> load_retail_cache(
    std::string_view cache_directory,
    const RetailCacheLoadOptions& options) {
    Result<RetailCache> result;
    if (cache_directory.empty()) {
        add_error(result.errors, "retail_cache_missing", "Retail cache path is empty");
        return result;
    }
    const auto root = fmplatform::path_from_utf8(cache_directory);
    std::error_code filesystem_error;
    if (!std::filesystem::is_directory(root, filesystem_error)) {
        add_error(result.errors, "retail_cache_missing", "Retail cache directory does not exist: '" + fmplatform::path_to_utf8(root) + "'");
        return result;
    }

    Result<detail::ParsedRetailData> parsed;
    const auto normalized_path = root / "catalog" / "native_content.json";
    if (std::filesystem::is_regular_file(normalized_path, filesystem_error)) {
        auto bytes = read_file(normalized_path);
        if (!bytes) {
            result.errors = std::move(bytes.errors);
            return result;
        }
        parsed = detail::parse_normalized_retail_json(*bytes.value);
    } else {
        auto summary = read_file(root / "catalog" / "summary.json");
        auto cards = read_file(root / "catalog" / "cards.json");
        auto duelists = read_file(root / "catalog" / "duelists.json");
        auto fusions = read_file(root / "catalog" / "fusions.json");
        for (const auto* read : {&summary, &cards, &duelists, &fusions}) {
            result.errors.insert(result.errors.end(), read->errors.begin(), read->errors.end());
        }
        if (!result.errors.empty()) return result;
        parsed = detail::parse_legacy_retail_json(*summary.value, *cards.value, *duelists.value, *fusions.value);
    }
    if (!parsed) {
        result.errors = std::move(parsed.errors);
        return result;
    }
    const auto validation = validate_parsed_retail(*parsed.value, options);
    if (!validation) {
        result.errors = validation.errors;
        return result;
    }

    ContentPack pack;
    pack.id = "retail:usa-slus-01411";
    pack.version = "1.0.0";
    pack.retail_base = true;
    pack.source_manifest_hash = parsed.value->payload_sha256;
    pack.cards.reserve(parsed.value->cards.size());
    for (const auto& source : parsed.value->cards) pack.cards.push_back(card_definition(source));
    pack.duelists.reserve(parsed.value->opponents.size());
    for (const auto& source : parsed.value->opponents) {
        DuelistDefinition duelist;
        duelist.id = source.id;
        duelist.name = source.name;
        duelist.ai_level = source.ai_level;
        const auto deck = weighted_deck(parsed.value->cards, source, 0x4d000000U ^ source.retail_id);
        if (!deck) {
            result.errors.insert(result.errors.end(), deck.errors.begin(), deck.errors.end());
        } else {
            duelist.deck = *deck.value;
        }
        pack.duelists.push_back(std::move(duelist));
    }
    pack.fusions = parsed.value->fusions;
    RulesetDefinition rules;
    rules.id = std::string(kRetailRulesetId);
    rules.name = "Native Free Duel Vertical Slice";
    rules.implemented_mechanics = {
        "retail-weighted-decks", "ps1-rng-shuffle", "monster-summon", "guardian-stars",
        "attack-resolution", "life-points", "deck-out", "deterministic-opponent-ai",
        "rank-and-retail-drop-pool-reward", "native-save-and-replay"
    };
    // Historical v1 metadata participates in save hashes. Live capabilities
    // (including successful two-card fusions) are advertised by the bridge.
    rules.unimplemented_retail_mechanics = {
        "fusion-input-ui", "defense-position", "terrain", "equip-resolution", "rituals",
        "spell-and-trap-resolution", "retail-ai-parity", "retail-rank-formula-parity"
    };
    pack.rulesets.push_back(std::move(rules));
    if (!result.errors.empty()) return result;
    RetailCache cache;
    std::vector<ContentPack> packs;
    packs.push_back(std::move(pack));
    if (!options.workshop_manifest.empty()) {
        auto studio = parse_workshop_manifest_json(options.workshop_manifest);
        if (!studio) {
            result.errors = std::move(studio.errors);
            return result;
        }
        auto& mod = studio.value->pack;
        if (!mod.id.starts_with("mod:") || mod.declares_retail_overrides || !studio.value->dependencies.empty() ||
            !mod.rulesets.empty() || !mod.modes.empty()) {
            add_error(result.errors, "unsupported_pack", "Studio requires standalone packs without overrides or custom modes");
            return result;
        }
        for (const auto& entry : mod.duelists) {
            if (entry.name.empty() || entry.name.size() > 128 || entry.deck.size() != 40 || entry.ai_level > 2) {
                add_error(result.errors, "invalid_roster", "Use a named 40-card deck and AI 0 (player), 1 or 2 for " + entry.id);
                return result;
            }
            for (const auto& id : entry.deck) {
                const auto* card = find_card(parsed.value->cards, id);
                if (card && card->kind != CardKind::Monster &&
                    (parsed.value->source_bin_sha256!=kSupportedRetailBinSha256 ||
                     !std::filesystem::exists(root/"files"/"DATA"/"WA_MRG.MRG"))) {
                    add_error(result.errors, "invalid_roster", "Reimport the USA disc to use this card in a Studio deck: " + id);
                    return result;
                }
            }
            if (entry.ai_level == 0) continue;
            RetailDuelistInfo rival;
            rival.id = entry.id;
            rival.name = entry.name;
            rival.ai_level = entry.ai_level;
            parsed.value->opponents.push_back(std::move(rival));
        }
        for (const auto& card : mod.cards) {
            if (card.kind != CardKind::Monster || card.name.empty() || card.attack > 9999 || card.defense > 9999 ||
                card.guardian_primary == GuardianStar::None || card.guardian_secondary == GuardianStar::None ||
                card.guardian_primary == card.guardian_secondary) {
                add_error(result.errors, "invalid_monster", "Check name, monster stats and two distinct stars for " + card.id);
                return result;
            }
            RetailCardInfo info;
            info.id = card.id;
            info.name = card.name;
            info.description = card.description;
            info.kind = card.kind;
            info.attack = card.attack;
            info.defense = card.defense;
            info.guardian_primary = card.guardian_primary;
            info.guardian_secondary = card.guardian_secondary;
            for (const auto& tag : card.tags) {
                if (tag.starts_with("monster_type:")) info.retail_type = tag.substr(13);
                if (tag.starts_with("attribute:")) info.attribute = tag.substr(10);
                if (tag.starts_with("level:")) {
                    const auto level = std::string_view(tag).substr(6);
                    std::from_chars(level.data(), level.data() + level.size(), info.level);
                }
            }
            cache.workshop_cards_.push_back(std::move(info));
        }
        for (const auto& rule : mod.fusions) {
            for (const auto& id : {rule.left_card_id, rule.right_card_id, rule.result_card_id}) {
                const auto* card = find_card(parsed.value->cards, id);
                if (card && card->kind != CardKind::Monster) {
                    add_error(result.errors, "unsupported_fusion", "Only monster cards can be used in Studio recipes: " + id);
                    return result;
                }
            }
        }
        packs.push_back(std::move(mod));
    }
    const auto registry = load_content(std::move(packs));
    if (!registry) {
        result.errors = registry.errors;
        return result;
    }

    cache.content_ = *registry.value;
    cache.cards_ = std::move(parsed.value->cards);
    cache.opponents_ = std::move(parsed.value->opponents);
    cache.fusion_count_ = parsed.value->fusions.size();
    cache.cache_directory_ = fmplatform::path_to_utf8(std::filesystem::weakly_canonical(root, filesystem_error));
    if (filesystem_error) cache.cache_directory_ = fmplatform::path_to_utf8(root.lexically_normal());
    cache.profile_ = std::move(parsed.value->profile);
    cache.source_bin_sha256_ = std::move(parsed.value->source_bin_sha256);
    cache.payload_sha256_ = std::move(parsed.value->payload_sha256);
    cache.used_normalized_contract_ = parsed.value->normalized;
    if (cache.source_bin_sha256_==kSupportedRetailBinSha256) {
        cache.strategy_=read_strategy(root);
        cache.grading_=read_grading(root);
        const auto archive=root/"files"/"DATA"/"WA_MRG.MRG";
        if (std::filesystem::exists(archive)) {
            // Read only the verified local ranges. No changes to the
            // v1 catalog, base content lock, or existing profile decks.
            std::ifstream wa(archive,std::ios::binary);
            std::string groups(7*0x5b8,'\0'), equips(0x2800,'\0');
            std::string rituals(250,'\0');
            if (!wa.seekg(0xf92bd4).read(groups.data(),static_cast<std::streamsize>(groups.size())) ||
                !wa.seekg(0xb85000).read(equips.data(),static_cast<std::streamsize>(equips.size())) ||
                !wa.seekg(0xb97800).read(rituals.data(),static_cast<std::streamsize>(rituals.size())) ||
                detail::sha256(rituals)!="d0acf46889871e0d47713af58efcfeccbac1f8207e592186a0d30e5fe66609cb" ||
                detail::sha256(groups)!="842e022e4a4bb2e5ecf633f5c5d80e3a041ab837cd3bbd65d01b67783a4d45a4" ||
                detail::sha256(equips)!="0b99ccb2d4c2ccf3e0fd41b6d35183294ab995f2b2b631b442e6673b5a7352ac" ||
                cache.cards_.size()!=722) {
                add_error(result.errors,"invalid_deck_data","Verify or reimport the USA starter, equipment and ritual tables");
                return result;
            }
            const auto word=[](const std::string& bytes,std::size_t i) {
                return static_cast<unsigned char>(bytes[i])+256U*static_cast<unsigned char>(bytes[i+1]);
            };
            std::array<std::string,723> ids;
            for (const auto& card:cache.cards_) {
                if (!card.retail_id || card.retail_id>=ids.size() || !ids[card.retail_id].empty()) {
                    add_error(result.errors,"invalid_card_id","Invalid USA card numbering");
                    return result;
                }
                ids[card.retail_id]=card.id;
            }
            std::set<unsigned> distinct;
            constexpr unsigned sizes[]={42,84,97,86,2,6,28};
            for (unsigned i=0;i<7;++i) {
                auto& pool=cache.starter_pools_[i];
                const auto start=i*0x5b8;
                unsigned nonzero=0;
                for (unsigned n=1;n<=722;++n) {
                    const auto count=word(groups,start+2*n);
                    if (!count) continue;
                    if (distinct.insert(n).second) ++nonzero;
                    pool.insert(pool.end(),count,static_cast<std::uint16_t>(n));
                }
                if (word(groups,start)!=starter_sizes[i] || pool.size()!=2048 || nonzero!=sizes[i]) {
                    add_error(result.errors,"invalid_starter","Unexpected USA New Game group");
                    return result;
                }
            }
            for (const auto& card:cache.cards_)
                if (card.kind!=CardKind::Monster) cache.content_.magic_ids_[card.id]=card.retail_id;
            for (unsigned p=0;p<240;p+=10) {
                auto& recipe=cache.content_.rituals_[ids.at(word(rituals,p))];
                for (unsigned j=0;j<4;++j) recipe[j]=ids.at(word(rituals,p+2+2*j));
            }
            for (unsigned i=0;i+4<=equips.size();) {
                const auto item=word(equips,i);
                if (!item) break;
                const auto count=word(equips,i+2);
                i+=4;
                if (item>=ids.size() || i+2*count>equips.size()) {
                    add_error(result.errors,"invalid_equip","Unexpected USA equipment header");
                    return result;
                }
                auto& compatible=cache.content_.equips_[ids[item]];
                for (unsigned j=0;j<count;++j,i+=2) compatible.push_back(ids.at(word(equips,i)));
            }
        }
        // Only import verified tables. Catalog-only fixtures predating the
        // disc-backed rules still support neutral matches and old replays.
        const auto path=root/"files"/"SLUS_014.11";
        if (std::filesystem::exists(path)) {
            std::ifstream file(path,std::ios::binary);
            std::string modifiers(120,'\0'), commands(0x1b00e0-0x1a1a00,'\0');
            if (!file.seekg(0x811d4).read(modifiers.data(),static_cast<std::streamsize>(modifiers.size())) ||
                !file.seekg(0x1a1a00).read(commands.data(),static_cast<std::streamsize>(commands.size())) ||
                detail::sha256(modifiers)!="6a233b3043cdb26abd871884071af8a776e251c45423e9eff077135268eb18a0" ||
                detail::sha256(commands)!="824d6c532d7b2b05cd5657c8625a396a8b8234c5bef9ceeab373eed3e9143a3d") {
                add_error(result.errors,"invalid_field_data","Verify or reimport the USA field tables");
                return result;
            }
            for (std::size_t i=0; i+8<=commands.size(); ++i) {
                if (static_cast<unsigned char>(commands[i])!=0xf8 || commands[i+1]!=13) continue;
                const unsigned id=static_cast<unsigned char>(commands[i+2]);
                if (id>0 && id<39) cache.campaign_terrain_[id]=static_cast<unsigned char>(commands[i+5]);
            }
            constexpr std::array<std::string_view,20> names{
                "dragon","spellcaster","zombie","warrior","beast-warrior","beast","winged beast","fiend",
                "fairy","insect","dinosaur","reptile","fish","sea serpent","machine","thunder","aqua",
                "pyro","rock","plant"};
            for (const auto* collection:{&cache.cards_,&cache.workshop_cards_}) {
                for (const auto& info:*collection) {
                    auto type=info.retail_type;
                    for (auto& c:type) if (c>='A' && c<='Z') c=char(c-'A'+'a');
                    const auto it=std::find(names.begin(),names.end(),type);
                    if (it==names.end() || info.kind!=CardKind::Monster) continue;
                    cache.content_.printed_stats_[info.id]={info.attack,info.defense};
                    auto& row=cache.content_.terrain_modifiers_[info.id];
                    const auto start=6*static_cast<std::size_t>(it-names.begin());
                    for (std::size_t j=0;j<6;++j)
                        row[j]=10*static_cast<std::int8_t>(modifiers[start+j]);
                }
            }
        }
    }
    result.value = std::move(cache);
    return result;
}

Result<std::vector<std::string>> generate_retail_weighted_deck(
    const RetailCache& cache,
    std::string_view duelist_id,
    std::uint32_t seed) {
    const auto* duelist = cache.opponent(duelist_id);
    if (!duelist) {
        Result<std::vector<std::string>> result;
        add_error(result.errors, "missing_duelist", "Retail duelist '" + std::string(duelist_id) + "' is not loaded");
        return result;
    }
    if (duelist_id.starts_with("mod:")) return {cache.content().duelist(duelist_id)->deck, {}};
    return weighted_deck(cache.cards(), *duelist, seed);
}

Result<RetailFreeDuelSession> create_retail_free_duel(
    const RetailCache& cache,
    std::string_view opponent_id,
    std::uint32_t seed,
    std::string_view player_template_id) {
    Result<RetailFreeDuelSession> result;
    if (!cache.opponent(opponent_id)) add_error(result.errors, "missing_duelist", "Opponent '" + std::string(opponent_id) + "' is not loaded");
    if (!cache.opponent(player_template_id)) add_error(result.errors, "missing_duelist", "Player template '" + std::string(player_template_id) + "' is not loaded");
    if (!result.errors.empty()) return result;
    const auto player_deck = generate_retail_weighted_deck(cache, player_template_id, seed ^ 0x13579bdfU);
    const auto opponent_deck = generate_retail_weighted_deck(cache, opponent_id, seed ^ 0x2468ace0U);
    if (!player_deck) result.errors.insert(result.errors.end(), player_deck.errors.begin(), player_deck.errors.end());
    if (!opponent_deck) result.errors.insert(result.errors.end(), opponent_deck.errors.begin(), opponent_deck.errors.end());
    if (!result.errors.empty()) return result;
    MatchConfig config;
    config.ruleset_id = std::string(kRetailRulesetId);
    config.seed = seed;
    config.starting_decks[0] = *player_deck.value;
    config.starting_decks[1] = *opponent_deck.value;
    auto match = create_match(cache.content(), config);
    if (!match) {
        result.errors = std::move(match.errors);
        return result;
    }
    RetailFreeDuelSession session;
    session.source_bin_sha256 = cache.source_bin_sha256();
    session.payload_sha256 = cache.payload_sha256();
    session.opponent_id = std::string(opponent_id);
    session.player_template_id = std::string(player_template_id);
    if (cache.grading()) session.schema_version=opponent_id.starts_with("mod:") ? 2 : 4;
    session.duel_rng=PsxRng(match.value->state().rng_state,match.value->state().rng_calls);
    session.seed = seed;
    session.replay = begin_replay(cache.content(), *match.value);
    session.match = std::move(*match.value);
    result.value = std::move(session);
    return result;
}

Result<RetailFreeDuelSession> create_retail_free_duel_with_deck(
    const RetailCache& cache,
    std::string_view opponent_id,
    std::uint32_t seed,
    const std::vector<std::string>& player_deck,
    std::string_view player_deck_source_id) {
    Result<RetailFreeDuelSession> result;
    if (!cache.opponent(opponent_id)) {
        add_error(result.errors, "missing_duelist", "Opponent '" + std::string(opponent_id) + "' is not loaded");
    }
    if (!is_namespaced_id(player_deck_source_id)) {
        add_error(result.errors, "invalid_id", "Player deck source id must be namespaced");
    }
    if (player_deck.size() != 40U) {
        add_error(result.errors, "invalid_deck_size", "Campaign New Game deck must contain exactly 40 cards");
    }
    for (const auto& id : player_deck) {
        const auto* card = cache.card(id);
        if (!card) {
            add_error(result.errors, "missing_card", "Campaign New Game deck references missing card '" + id + "'");
        } else if (!cache.content().playable(id)) {
            add_error(result.errors, "unsupported_campaign_deck_card", "Native campaign cannot yet play card '" + id + "'");
        }
    }
    if (!result.errors.empty()) return result;
    MatchConfig config;
    config.ruleset_id = std::string(kRetailRulesetId);
    config.seed = seed;
    if (player_deck_source_id=="campaign:new-game-deck" || player_deck_source_id=="campaign:loaner")
        config.terrain = cache.campaign_terrain(opponent_id);
    config.starting_decks[0] = player_deck;
    // The Free Duel mirror uses the same forty cards, not the weighted table.
    if (player_deck_source_id=="campaign:rematch" && opponent_id=="retail:duelist:39") {
        config.starting_decks[1]=player_deck;
    } else if (cache.grading() && !opponent_id.starts_with("mod:")) {
        if (!deal_opponent(cache,opponent_id,config)) {
            add_error(result.errors,"invalid_deck_weights","Cannot deal this opponent from the verified table");
            return result;
        }
    } else {
        auto deck=generate_retail_weighted_deck(cache,opponent_id,seed ^ 0x2468ace0U);
        if (!deck) return {std::nullopt,std::move(deck.errors)};
        config.starting_decks[1]=std::move(*deck.value);
    }
    auto match = create_match(cache.content(), config);
    if (!match) {
        result.errors = std::move(match.errors);
        return result;
    }
    RetailFreeDuelSession session;
    session.source_bin_sha256 = cache.source_bin_sha256();
    session.payload_sha256 = cache.payload_sha256();
    session.opponent_id = std::string(opponent_id);
    session.player_template_id = std::string(player_deck_source_id);
    if (cache.grading()) session.schema_version=opponent_id.starts_with("mod:") ? 2 : 4;
    session.duel_rng=PsxRng(match.value->state().rng_state,match.value->state().rng_calls);
    session.seed = seed;
    session.replay = begin_replay(cache.content(), *match.value);
    session.match = std::move(*match.value);
    result.value = std::move(session);
    return result;
}

namespace {
constexpr std::string_view kFirstPlayer = "versus:player-1";
constexpr std::string_view kSecondPlayer = "versus:player-2";

// Whose move the screen is waiting for. The computer never waits.
std::uint8_t person_to_move(const RetailFreeDuelSession& session) {
    return session.versus() && session.match ? session.match->state().active_player : std::uint8_t{0};
}
} // namespace

Result<RetailFreeDuelSession> create_versus_duel(
    const RetailCache& cache,
    std::uint32_t seed,
    const std::array<std::vector<std::string>,2>& decks,
    const std::array<std::int32_t,2>& life_points) {
    Result<RetailFreeDuelSession> result;
    if (!cache.grading()) add_error(result.errors,"missing_rules","Verify or reimport the USA duel tables");
    for (std::size_t player=0;player<2;++player) {
        const auto who="Player "+std::to_string(player+1);
        if (life_points[player]<1 || life_points[player]>kVersusLifePoints)
            add_error(result.errors,"invalid_life_points",who+" needs 1 to 8000 life points");
        if (decks[player].size()!=40U) {
            add_error(result.errors,"invalid_deck_size",who+" needs exactly 40 cards");
            continue;
        }
        for (const auto& id:decks[player]) {
            if (!cache.card(id) || !cache.content().playable(id)) {
                add_error(result.errors,"missing_card",who+" has an unavailable card '"+id+"'");
                break;
            }
        }
    }
    if (!result.errors.empty()) return result;
    MatchConfig config;
    config.ruleset_id=std::string(kRetailRulesetId);
    config.seed=seed;
    config.starting_decks=decks;
    config.life_points=life_points;
    auto match=create_match(cache.content(),config);
    if (!match) return {std::nullopt,std::move(match.errors)};
    RetailFreeDuelSession session;
    session.schema_version=kVersusSessionVersion;
    session.source_bin_sha256=cache.source_bin_sha256();
    session.payload_sha256=cache.payload_sha256();
    session.opponent_id=std::string(kSecondPlayer);
    session.player_template_id=std::string(kFirstPlayer);
    session.duel_rng=PsxRng(match.value->state().rng_state,match.value->state().rng_calls);
    session.seed=seed;
    session.replay=begin_replay(cache.content(),*match.value);
    session.match=std::move(*match.value);
    result.value=std::move(session);
    return result;
}

std::vector<Action> retail_player_legal_actions(const RetailFreeDuelSession& session) {
    const auto person = person_to_move(session);
    if (!session.match || session.result || session.match->state().active_player != person) return {};
    auto actions = session.match->legal_actions();
    actions.erase(std::remove_if(actions.begin(), actions.end(), [&](const Action& action) {
        return action.actor != person;
    }), actions.end());
    return actions;
}

std::string retail_action_id(const Action& action) {
    if (action.type==ActionType::StockCast) return "stock-cast:"+std::to_string(action.source_index);
    if (action.type==ActionType::StockMagic) return "stock-magic:"+std::to_string(action.source_index)+":"+std::to_string(action.target_index);
    if (action.type==ActionType::Cast || action.type==ActionType::SetMagic || action.type==ActionType::Activate) {
        const std::string mode=action.type==ActionType::Cast ? "cast:" : action.type==ActionType::Activate ? "activate:" : "place:";
        auto key=mode+std::to_string(action.source_index)+":"+std::to_string(action.target_index);
        if (action.guardian!=GuardianStar::None) key+=":"+std::to_string(static_cast<unsigned>(action.guardian));
        return key;
    }
    if (action.type==ActionType::CpuReplaceChain) return "cpu-replace-chain:"+std::to_string(action.source_index)+":"+std::to_string(action.target_index);
    if (action.type==ActionType::CpuReplace) return "cpu-replace:"+std::to_string(action.source_index)+":"+std::to_string(action.target_index);
    if (action.type == ActionType::StockChain) return "stock-chain:"+std::to_string(action.source_index)+":"+std::to_string(action.target_index);
    if (action.type == ActionType::StockSet) return "stock-set:" + std::to_string(action.source_index);
    if (action.type == ActionType::EndTurn) return "end";
    if (action.type == ActionType::ChangePosition) return "position:" + std::to_string(action.source_index);
    if (action.type == ActionType::Attack) {
        return "attack:" + std::to_string(action.source_index) + ":" + std::to_string(action.target_index);
    }
    const auto guardian = [&]() -> std::string_view {
        switch (action.guardian) {
        case GuardianStar::Sun: return "sun";
        case GuardianStar::Moon: return "moon";
        case GuardianStar::Venus: return "venus";
        case GuardianStar::Mercury: return "mercury";
        case GuardianStar::Mars: return "mars";
        case GuardianStar::Jupiter: return "jupiter";
        case GuardianStar::Saturn: return "saturn";
        case GuardianStar::Uranus: return "uranus";
        case GuardianStar::Pluto: return "pluto";
        case GuardianStar::Neptune: return "neptune";
        case GuardianStar::None: return "none";
        }
        return "none";
    }();
    if (action.type == ActionType::FieldChain) {
        return "field:" + std::to_string(action.target_index) + ":" + std::to_string(action.source_index) + ":" + std::string(guardian);
    }
    if (action.type == ActionType::Chain) {
        return "chain:" + std::to_string(action.source_index) + ":" + std::string(guardian);
    }
    if (action.type == ActionType::Fuse) {
        return "fuse:" + std::to_string(action.source_index) + ":" + std::to_string(action.target_index) + ":" + std::string(guardian);
    }
    return (action.face_down ? "set:" : "play:") + std::to_string(action.source_index) + ":" + std::string(guardian);
}

Result<Action> parse_retail_action_id(
    const RetailFreeDuelSession& session,
    std::string_view action_id) {
    Result<Action> result;
    const bool combine = action_id.starts_with("chain:") || action_id.starts_with("field:");
    const auto legal = session.match && !session.result && session.match->state().active_player==person_to_move(session)
        ? session.match->legal_actions(combine) : std::vector<Action>{};
    const bool face_down = action_id.starts_with("set:");
    const auto found = std::find_if(legal.begin(), legal.end(), [&](const Action& action) {
        auto candidate = action;
        if (face_down && candidate.type==ActionType::Play) candidate.face_down = true;
        return retail_action_id(candidate) == action_id;
    });
    if (found == legal.end()) {
        add_error(result.errors, "illegal_action", "Action id '" + std::string(action_id) + "' is not legal in the current state");
        return result;
    }
    result.value = *found;
    result.value->face_down = face_down;
    return result;
}

static Action choose_action(const RetailCache& cache, const RetailFreeDuelSession& session,
                            std::uint8_t actor, FieldTurn* current) {
    if (!session.match || session.match->state().winner >= 0 || session.match->state().active_player != actor) {
        return {ActionType::EndTurn, actor, -1, -1, GuardianStar::None};
    }
    // Only the automated test player uses this search. A live player
    // always submits an explicit move, and rivals have separate policies.
    if (actor==0 && !session.match->state().played_this_turn) {
        const auto& state = session.match->state();
        const auto& player = state.players[0];
        int best = -1000000;
        std::optional<Action> pick;
        for (const auto& action : session.match->legal_actions()) {
            if (action.type!=ActionType::Play && action.type!=ActionType::Chain && action.type!=ActionType::FieldChain) continue;
            // A lone hand spell goes to Cast/Set, not the monster cursor.
            // Its intermediate field result is needed to preview longer
            // chains, but the test player must not submit it by itself.
            if (action.type==ActionType::FieldChain && action.source_index<10) {
                const auto& id=player.hand[static_cast<std::size_t>(action.source_index-1)];
                if (session.match->battle_content().card(id)->kind!=CardKind::Monster) continue;
            }
            Match::ChainInfo info;
            const auto* card = action.type==ActionType::Play ?
                session.match->battle_content().card(player.hand[static_cast<std::size_t>(action.source_index)]) :
                session.match->chain_result(action.source_index,action.target_index,nullptr,&info);
            if (!card || card->kind!=CardKind::Monster) continue;
            int boost = 0;
            int threat = -1;
            for (const auto& enemy : state.players[1].field) {
                if (enemy.face_down) continue;
                const auto* foe = session.match->battle_content().card(enemy.card_id);
                if (!foe) continue;
                const int strength = (enemy.defending ? foe->defense : foe->attack)+enemy.equipment;
                if (strength<=threat) continue;
                threat = strength;
                boost = guardian_advantage(action.guardian,enemy.guardian) ? 500 :
                    (guardian_advantage(enemy.guardian,action.guardian) ? -500 : 0);
            }
            int score = 100*(card->attack+boost+info.equipment)+card->defense+info.equipment;
            if (action.type!=ActionType::Play) score -= 10*static_cast<int>(std::to_string(action.source_index).size());
            if (action.type==ActionType::FieldChain) {
                const auto* old = session.match->battle_content().card(player.field[static_cast<std::size_t>(action.target_index)].card_id);
                if (old) score -= 10*old->attack+1;
            }
            if (score>best) { pick=action; best=score; }
        }
        if (pick) return *pick;
    }
    if (actor==1 && cache.strategy()) {
        const auto* ai=cache.opponent(session.opponent_id);
        if (ai && ai->retail_id>=1 && ai->retail_id<=39 && !ai->id.starts_with("mod:")) {
            const auto& profile=cache.strategy()->profiles[ai->retail_id-1];
            const auto& match=*session.match;
            FieldTurn preview(session);
            auto& turn=current ? *current : preview;
            if (const auto summon=scripted_summon(cache,match,profile,turn.rng,ai->retail_id)) return *summon;
            return scripted_field(cache,match,profile,turn);
        }
    }
    const auto legal = session.match->legal_actions(false);
    if (legal.empty()) return {ActionType::EndTurn, actor, -1, -1, GuardianStar::None};
    auto selected = *std::max_element(legal.begin(), legal.end(), [&](const Action& left, const Action& right) {
        const auto left_score = action_score(cache, session, left);
        const auto right_score = action_score(cache, session, right);
        if (left_score != right_score) return left_score < right_score;
        return retail_action_id(left) > retail_action_id(right);
    });
    // In the observed opening the opponent sets its monster. If it
    // immediately attacks, combat reveals it; passing keeps it concealed.
    if (actor==1U && selected.type==ActionType::Play) selected.face_down = true;
    return selected;
}

Action choose_retail_deterministic_action(
    const RetailCache& cache, const RetailFreeDuelSession& session, std::uint8_t actor) {
    return choose_action(cache,session,actor,nullptr);
}

RetailFreeDuelStep apply_retail_player_action(
    const RetailCache& cache,
    RetailFreeDuelSession& session,
    const Action& action) {
    RetailFreeDuelStep step;
    if (!session.match) {
        step.error = Error{"missing_match", "Native Free Duel session has no match"};
        return step;
    }
    if (session.result) {
        step.error = Error{"match_complete", "Native Free Duel has already ended"};
        step.state_hash = session.match->state_hash();
        step.result = session.result;
        return step;
    }
    if (action.actor != person_to_move(session) || session.match->state().active_player != action.actor) {
        step.error = Error{"wrong_actor", "Only the native player can submit this action"};
        step.state_hash = session.match->state_hash();
        return step;
    }
    auto applied = apply_and_record(*session.match, action, session.replay);
    if (!applied.accepted) {
        step.error = applied.error;
        step.state_hash = applied.state_hash;
        return step;
    }
    const auto append_events=[&](const std::vector<Event>& events,const PsxRng& rng) {
        for (const auto& event:events) {
            step.events.push_back(event);
            if (event.type==EventType::AttackDeclared) step.events.back().battle_seed=rng.state();
        }
    };
    step.accepted = true;
    append_events(applied.events,session.duel_rng);
    observe_events(session, action, applied.events);
    finish_if_complete(cache, session);

    if (session.result || session.versus() || session.match->state().active_player!=1U) {
        step.state_hash = session.match->state_hash();
        step.result = session.result;
        return step;
    }
    FieldTurn turn(session);
    while (!session.result && session.match->state().active_player == 1U) {
        const auto opponent_action = choose_action(cache,session,1U,&turn);
        const auto before=session.match->state().players[1].field.size();
        auto opponent_result = apply_and_record(*session.match, opponent_action, session.replay);
        if (!opponent_result.accepted) {
            step.accepted = false;
            step.error = opponent_result.error;
            break;
        }
        if (opponent_action.type==ActionType::Attack &&
                session.match->state().players[1].field.size()<before)
            turn.remove(static_cast<unsigned>(opponent_action.source_index));
        step.opponent_actions.push_back(opponent_action);
        step.opponent_looks.push_back(std::exchange(turn.looks,{}));
        append_events(opponent_result.events,turn.rng);
        if (session.schema_version>=3) session.duel_rng=turn.rng;
        observe_events(session, opponent_action, opponent_result.events);
        if (session.schema_version>=3) turn.rng=session.duel_rng;
        finish_if_complete(cache, session);
    }
    step.state_hash = session.match->state_hash();
    step.result = session.result;
    return step;
}

Status autoplay_retail_free_duel(
    const RetailCache& cache,
    RetailFreeDuelSession& session,
    std::size_t maximum_actions) {
    Status status;
    for (std::size_t index = 0; index < maximum_actions && !session.result; ++index) {
        if (!session.match) {
            add_error(status.errors, "missing_match", "Native Free Duel session has no match");
            return status;
        }
        if (session.versus() || session.match->state().active_player != 0U) {
            add_error(status.errors, "unexpected_actor", "Opponent AI was not drained to the player's turn");
            return status;
        }
        const auto action = choose_retail_deterministic_action(cache, session, 0U);
        const auto step = apply_retail_player_action(cache, session, action);
        if (!step.accepted) {
            add_error(status.errors, step.error ? step.error->code : "autoplay_failed", step.error ? step.error->message : "Native autoplay action failed");
            return status;
        }
    }
    if (!session.result) add_error(status.errors, "action_limit", "Native autoplay did not finish within the action limit");
    return status;
}

std::string serialize_retail_free_duel(const RetailFreeDuelSession& session) {
    std::ostringstream out;
    out << "FMCORE_FREE_DUEL " << session.schema_version << '\n';
    out << "source " << hex_encode(session.source_bin_sha256) << '\n';
    out << "payload " << hex_encode(session.payload_sha256) << '\n';
    out << "opponent " << hex_encode(session.opponent_id) << '\n';
    out << "player_template " << hex_encode(session.player_template_id) << '\n';
    out << "seed " << session.seed << '\n';
    out << "stats " << session.player_actions << ' ' << session.opponent_actions << ' '
        << session.player_attacks << ' ' << session.player_monsters_destroyed << '\n';
    out << "has_result " << (session.result ? 1 : 0) << '\n';
    if (session.result) {
        out << "result " << static_cast<int>(session.result->winner) << ' '
            << hex_encode(session.result->rank) << ' '
            << hex_encode(session.result->reward_card_id) << ' '
            << hex_encode(session.result->reward_name) << ' '
            << session.result->turns << ' ' << session.result->recorded_actions << '\n';
    }
    out << "replay " << hex_encode(serialize_replay(session.replay)) << '\n';
    if (session.drops) {
        out << "drops " << session.drops << ' ' << (session.result ? session.result->spoils.size() : 0U);
        if (session.result) for (const auto& id : session.result->spoils) out << ' ' << hex_encode(id);
        out << '\n';
    }
    out << "END\n";
    return out.str();
}

Result<RetailFreeDuelSession> deserialize_retail_free_duel(
    const RetailCache& cache,
    std::string_view bytes) {
    WireReader reader(bytes);
    RetailFreeDuelSession session;
    unsigned has_result = 0;
    if (!reader.label("FMCORE_FREE_DUEL") || !reader.number(session.schema_version) ||
        (session.schema_version!=1 && ((session.schema_version<2 || session.schema_version>kVersusSessionVersion) || !cache.grading())) ||
        !reader.label("source") || !reader.text(session.source_bin_sha256) ||
        !reader.label("payload") || !reader.text(session.payload_sha256) ||
        !reader.label("opponent") || !reader.text(session.opponent_id) ||
        !reader.label("player_template") || !reader.text(session.player_template_id) ||
        !reader.label("seed") || !reader.number(session.seed) ||
        !reader.label("stats") || !reader.number(session.player_actions) || !reader.number(session.opponent_actions) ||
        !reader.number(session.player_attacks) || !reader.number(session.player_monsters_destroyed) ||
        !reader.label("has_result") || !reader.number(has_result) || has_result > 1U) {
        return wire_error<RetailFreeDuelSession>("Malformed Native Free Duel header or statistics");
    }
    if (has_result != 0U) {
        RetailFreeDuelResult result;
        int winner = -1;
        if (!reader.label("result") || !reader.number(winner) || winner < 0 || winner > 1 ||
            !reader.text(result.rank) || !reader.text(result.reward_card_id) || !reader.text(result.reward_name) ||
            !reader.number(result.turns) || !reader.number(result.recorded_actions)) {
            return wire_error<RetailFreeDuelSession>("Malformed Native Free Duel result");
        }
        result.winner = static_cast<std::int8_t>(winner);
        session.result = std::move(result);
    }
    std::string replay_bytes;
    bool complete = reader.label("replay") && reader.text(replay_bytes);
    if (complete && !reader.label("END")) {
        std::size_t won = 0;
        complete = reader.last_label_is("drops") && !session.versus() &&
            reader.number(session.drops) && session.drops>=1U && session.drops<=kMaximumDrops &&
            reader.number(won) && won<=session.drops && (session.result || !won);
        for (std::size_t i=0; complete && i<won; ++i) {
            std::string id;
            complete = reader.text(id);
            session.result->spoils.push_back(std::move(id));
        }
        complete = complete && reader.label("END");
    }
    if (!complete || !reader.end()) {
        return wire_error<RetailFreeDuelSession>("Malformed Native Free Duel replay or terminator");
    }
    if (session.source_bin_sha256 != cache.source_bin_sha256() || session.payload_sha256 != cache.payload_sha256()) {
        return wire_error<RetailFreeDuelSession>("Native Free Duel save belongs to a different retail cache");
    }
    const bool versus=session.versus();
    if (versus ? session.opponent_id!=kSecondPlayer || session.player_template_id!=kFirstPlayer :
        !cache.opponent(session.opponent_id) ||
        (!cache.opponent(session.player_template_id) && !session.player_template_id.starts_with("campaign:"))) {
        return wire_error<RetailFreeDuelSession>("Native Free Duel save references an unavailable duelist");
    }
    auto replay = deserialize_replay(replay_bytes);
    if (!replay) {
        Result<RetailFreeDuelSession> result;
        result.errors = std::move(replay.errors);
        return result;
    }
    session.replay = std::move(*replay.value);
    const auto verification = verify_replay(cache.content(), session.replay);
    if (!verification.valid) {
        Result<RetailFreeDuelSession> result;
        result.errors = verification.errors;
        return result;
    }
    MatchConfig config;
    config.ruleset_id = session.replay.ruleset_id;
    config.seed = session.replay.seed;
    config.terrain = session.replay.terrain;
    config.opponent_rolls = session.replay.opponent_rolls;
    config.typed_removal = session.replay.typed_removal;
    config.rules = session.replay.rules;
    config.life_points = session.replay.life_points;
    if (versus ? config.opponent_rolls || config.terrain || config.seed!=session.seed ||
            std::any_of(config.life_points.begin(),config.life_points.end(),
                [](auto lp) { return lp<1 || lp>kVersusLifePoints; }) :
            config.life_points!=std::array<std::int32_t,2>{})
        return wire_error<RetailFreeDuelSession>("Duel rules do not match this kind of duel");
    if (config.opponent_rolls) {
        MatchConfig expected;
        expected.seed=session.seed;
        if (config.seed!=session.seed || session.opponent_id.starts_with("mod:") ||
            (session.player_template_id=="campaign:rematch" && session.opponent_id=="retail:duelist:39") ||
            !deal_opponent(cache,session.opponent_id,expected) || expected.opponent_rolls!=config.opponent_rolls ||
            expected.starting_decks[1]!=session.replay.starting_decks[1])
            return wire_error<RetailFreeDuelSession>("Opponent deal does not match the recorded seed");
    }
    if (config.terrain && config.terrain!=cache.campaign_terrain(session.opponent_id))
        return wire_error<RetailFreeDuelSession>("Terrain does not match this encounter");
    config.starting_decks = session.replay.starting_decks;
    auto recreated = create_match(cache.content(), config);
    if (!recreated) {
        Result<RetailFreeDuelSession> result;
        result.errors = std::move(recreated.errors);
        return result;
    }
    const auto stored_player_actions = session.player_actions;
    const auto stored_opponent_actions = session.opponent_actions;
    const auto stored_player_attacks = session.player_attacks;
    const auto stored_player_monsters_destroyed = session.player_monsters_destroyed;
    session.player_actions = 0U;
    session.opponent_actions = 0U;
    session.player_attacks = 0U;
    session.player_monsters_destroyed = 0U;
    session.match=std::move(*recreated.value);
    session.duel_rng=PsxRng(session.match->state().rng_state,session.match->state().rng_calls);
    std::optional<FieldTurn> turn;
    for (const auto& action : session.replay.actions) {
        // The generic replay has already checked legality and match hashes.
        // Re-run each v3+ decision as well: even a failed blind attack check
        // advances the script. Do not accept a client-supplied RNG offset.
        if (session.schema_version>=3 && !versus && action.actor==1) {
            if (!turn) turn.emplace(session);
            if (choose_action(cache,session,1,&*turn)!=action)
                return wire_error<RetailFreeDuelSession>("Opponent action does not match the recorded duel stream");
            session.duel_rng=turn->rng;
        } else turn.reset();
        const auto before=session.match->state().players[1].field.size();
        const auto applied = session.match->apply_action(action);
        if (!applied.accepted) return wire_error<RetailFreeDuelSession>("Native Free Duel replay contains an illegal action");
        observe_events(session, action, applied.events);
        if (turn) {
            turn->rng=session.duel_rng;
            if (action.type==ActionType::Attack && session.match->state().players[1].field.size()<before)
                turn->remove(static_cast<unsigned>(action.source_index));
        }
    }
    if (session.player_actions != stored_player_actions ||
        session.opponent_actions != stored_opponent_actions ||
        session.player_attacks != stored_player_attacks ||
        session.player_monsters_destroyed != stored_player_monsters_destroyed) {
        return wire_error<RetailFreeDuelSession>("Native Free Duel statistics do not match the replay");
    }
    if (session.match->state().winner >= 0) {
        const auto expected = compute_result(cache, session);
        if (!session.result || *session.result != expected) return wire_error<RetailFreeDuelSession>("Native Free Duel result does not match replay state");
    } else if (session.result) {
        return wire_error<RetailFreeDuelSession>("Native Free Duel save has a result before the match ended");
    }
    Result<RetailFreeDuelSession> result;
    result.value = std::move(session);
    return result;
}

ReplayVerification verify_retail_free_duel_replay(
    const RetailCache& cache,
    const RetailFreeDuelSession& session) {
    return verify_replay(cache.content(), session.replay);
}

}  // namespace fmcore
