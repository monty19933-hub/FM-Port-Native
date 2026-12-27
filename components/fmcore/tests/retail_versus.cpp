#include "fmcore/fmcore.hpp"

#include <algorithm>
#include <iostream>
#include <map>
#include <set>
#include <string>
#include <string_view>
#include <vector>

// Main menu modes for two saves: TRADE and 2P DUEL.
namespace {
int failures = 0;
#define CHECK(...) do { if (!(__VA_ARGS__)) { ++failures; \
    std::cerr << __FILE__ << ':' << __LINE__ << ": " #__VA_ARGS__ "\n"; } } while (false)

using namespace fmcore;
using Cards = std::vector<std::string>;

CampaignProgress save(const RetailCache& cache, const CampaignDefinition& story, std::string name, std::uint32_t seed) {
    CampaignCreateOptions options;
    options.profile_name = std::move(name);
    options.seed = seed;
    auto made = create_campaign(cache, story, std::move(options));
    if (!made) {
        for (const auto& e : made.errors) std::cerr << e.code << ": " << e.message << '\n';
        std::exit(1);
    }
    return std::move(*made.value);
}

std::map<std::string,int> counts(const Cards& cards) {
    std::map<std::string,int> out;
    for (const auto& id : cards) ++out[id];
    return out;
}

bool reloads(const RetailCache& cache, const CampaignDefinition& story, const CampaignProgress& progress) {
    const auto bytes = serialize_campaign(progress);
    const auto copy = deserialize_campaign(cache, story, bytes);
    if (!copy) for (const auto& e : copy.errors) std::cerr << e.code << ": " << e.message << '\n';
    return copy && serialize_campaign(*copy.value)==bytes &&
        campaign_inventory(*copy.value)==campaign_inventory(progress);
}

bool attacks(const RetailFreeDuelSession& session) {
    const auto legal = retail_player_legal_actions(session);
    return std::any_of(legal.begin(),legal.end(),[](const auto& a) { return a.type==ActionType::Attack; });
}

const Action* summon(const std::vector<Action>& legal) {
    const auto found = std::find_if(legal.begin(),legal.end(),[](const auto& a) { return a.type==ActionType::Play; });
    return found==legal.end() ? nullptr : &*found;
}

// Nobody attacks on the first turn of a duel, against a person or the
// computer. Duels recorded before 0.12.57 allowed it and still do.
void openings(const RetailCache& cache) {
    const auto deck = cache.starter_deck(11)->cards;
    for (const bool people : {true,false}) {
        auto made = people ? create_versus_duel(cache,3,{deck,deck},{8000,8000}) :
            create_retail_free_duel_with_deck(cache,"retail:duelist:01",3,deck,"campaign:new-game-deck");
        CHECK(made);
        if (!made) return;
        auto duel = std::move(*made.value);
        CHECK(duel.replay.rules==kDuelRules);
        const auto legal = retail_player_legal_actions(duel);
        const auto* first = summon(legal);
        CHECK(first && apply_retail_player_action(cache,duel,*first).accepted);
        CHECK(!attacks(duel));
        Action attack{ActionType::Attack,0,0,-1,GuardianStar::None};
        CHECK(!apply_retail_player_action(cache,duel,attack).accepted);
        const auto bytes = serialize_retail_free_duel(duel);
        const auto again = deserialize_retail_free_duel(cache,bytes);
        CHECK(again && again.value->replay==duel.replay && !attacks(*again.value));
        Action end{ActionType::EndTurn,0,-1,-1,GuardianStar::None};
        CHECK(apply_retail_player_action(cache,duel,end).accepted);
        if (people) {
            const auto second = retail_player_legal_actions(duel);
            const auto* card = summon(second);
            CHECK(card && apply_retail_player_action(cache,duel,*card).accepted);
        }
        if (!duel.match->state().players[duel.match->state().active_player].field.empty()) CHECK(attacks(duel));
        else CHECK(!people);
    }
    MatchConfig older;
    older.ruleset_id = "retail:native-free-duel-rules";
    older.starting_decks = {deck,deck};
    older.rules = 0;
    auto match = create_match(cache.content(),older);
    CHECK(match);
    auto replay = begin_replay(cache.content(),*match.value);
    CHECK(!replay.rules);
    const auto legal = match.value->legal_actions(false);
    const auto* first = summon(legal);
    CHECK(first);
    for (const auto& action : {*first,Action{ActionType::Attack,0,0,-1,GuardianStar::None}}) {
        CHECK(match.value->apply_action(action).accepted);
        replay.actions.push_back(action);
        replay.checkpoints.push_back({static_cast<std::uint32_t>(replay.actions.size()),match.value->state_hash()});
    }
    const auto wire = deserialize_replay(serialize_replay(replay));
    CHECK(wire && *wire.value==replay && verify_replay(cache.content(),*wire.value).valid);
    // The marker cannot be added to a duel that broke the rule.
    replay.rules = 1;
    CHECK(!verify_replay(cache.content(),replay).valid);
}

// Recovery ends at the life points a player began with. Older duels went
// on to 9999.
void recoveries(const RetailCache& cache) {
    const Cards burn(40,"retail:0347"), heal(40,"retail:0342");
    for (const unsigned rules : {kDuelRules,0U}) {
        for (const int start : {8000,3000}) {
            MatchConfig config;
            config.ruleset_id = "retail:native-free-duel-rules";
            config.starting_decks = {burn,heal};
            config.life_points = {8000,start};
            config.rules = rules;
            auto made = create_match(cache.content(),config);
            CHECK(made);
            if (!made) return;
            auto& match = *made.value;
            const auto cast = [&](std::uint8_t who) {
                return match.apply_action({ActionType::Cast,who,0,-1}).accepted &&
                    match.apply_action({ActionType::EndTurn,who}).accepted;
            };
            CHECK(cast(0) && match.state().players[1].life_points==start-1000);
            CHECK(cast(1) && match.state().players[1].life_points==(rules ? start : std::min(9999,start+4000)));
            CHECK(match.state().players[0].life_points==8000);
        }
    }
}

// The light of card 350 turns the monsters of both players face up, the
// swords of 348 only those of the other one.
void lights(const RetailCache& cache) {
    for (const char* spell : {"retail:0350","retail:0348"}) {
        for (const unsigned rules : {kDuelRules,0U}) {
            Cards deck;
            for (int i=0; i<20; ++i) { deck.push_back("retail:0024"); deck.push_back(spell); }
            MatchConfig config;
            config.ruleset_id = "retail:native-free-duel-rules";
            config.starting_decks = {deck,deck};
            config.rules = rules;
            auto made = create_match(cache.content(),config);
            CHECK(made);
            if (!made) return;
            auto& match = *made.value;
            const auto use = [&](std::uint8_t who, const char* id, ActionType type) {
                const auto& hand = match.state().players[who].hand;
                const auto at = std::find(hand.begin(),hand.end(),id);
                return at!=hand.end() && match.apply_action({type,who,static_cast<int>(at-hand.begin()),-1,
                    GuardianStar::None,type==ActionType::Play}).accepted;
            };
            for (const std::uint8_t who : {0,1})
                CHECK(use(who,"retail:0024",ActionType::Play) && match.apply_action({ActionType::EndTurn,who}).accepted);
            CHECK(match.state().players[0].field[0].face_down && match.state().players[1].field[0].face_down);
            CHECK(use(0,spell,ActionType::Cast));
            CHECK(!match.state().players[1].field[0].face_down);
            CHECK(match.state().players[0].field[0].face_down==(!rules || std::string_view(spell)=="retail:0348"));
        }
    }
}

// Duplicates of a trap: a real one answers from the first space, a fake or a
// reversing one from the last. A fake trap also ends the attack.
void traps(const RetailCache& cache) {
    for (const unsigned rules : {kDuelRules,0U}) {
        for (const char* trap : {"retail:0686","retail:0688","retail:0690"}) {
            Cards mine, theirs;
            for (int i=0; i<20; ++i) {
                mine.push_back("retail:0024"); mine.push_back("retail:0341");
                theirs.push_back(trap); theirs.push_back(trap);
            }
            MatchConfig config;
            config.ruleset_id = "retail:native-free-duel-rules";
            config.starting_decks = {mine,theirs};
            config.rules = rules;
            auto made = create_match(cache.content(),config);
            CHECK(made);
            if (!made) return;
            auto& match = *made.value;
            const auto use = [&](const char* id, ActionType type, int target) {
                const auto& player = match.state().players[match.state().active_player];
                const auto at = std::find(player.hand.begin(),player.hand.end(),id);
                return at!=player.hand.end() && match.apply_action({type,match.state().active_player,
                    static_cast<int>(at-player.hand.begin()),target}).accepted;
            };
            const auto pass = [&] { return match.apply_action({ActionType::EndTurn,match.state().active_player}).accepted; };
            CHECK(use("retail:0024",ActionType::Play,-1) && pass());
            CHECK(use(trap,ActionType::SetMagic,1) && pass() && pass());
            CHECK(use(trap,ActionType::SetMagic,3) && pass());
            const auto& row = match.state().players[1].back_row;
            CHECK(!row[1].empty() && !row[3].empty());
            const bool reverse = std::string_view(trap)=="retail:0688";
            CHECK(reverse ? use("retail:0341",ActionType::Cast,-1) : match.apply_action({ActionType::Attack,0,0,-1}).accepted);
            const bool last = rules && std::string_view(trap)!="retail:0686";
            CHECK(row[1].empty()!=last && row[3].empty()==last);
            CHECK(match.state().players[0].field.empty()==(std::string_view(trap)=="retail:0686"));
            CHECK(match.state().players[0].life_points==(reverse ? 6000 : 8000));
            CHECK((match.state().players[1].life_points==8000)==(rules || std::string_view(trap)!="retail:0690"));
        }
    }
}

void trades(const RetailCache& cache) {
    const auto story = make_story_campaign(cache);
    auto one = save(cache, story, "ONE", 11);
    auto two = save(cache, story, "TWO", 12);
    const auto plain = serialize_campaign(one);
    CHECK(plain.find("received")==std::string::npos && plain.find("given")==std::string::npos);
    CHECK(campaign_inventory(one)==one.starting_deck);
    CHECK(duelist_code(one)!=duelist_code(two));
    auto copy = one;
    copy.revision += 40;
    copy.rewards.push_back("retail:0001");
    CHECK(duelist_code(copy)==duelist_code(one));

    // Everything a new player owns is in the deck.
    CHECK(!trade_campaign_cards(cache,one,two,{Cards{one.starting_deck[0]},Cards{}}));
    CHECK(!trade_campaign_cards(cache,one,two,{}));
    CHECK(!trade_campaign_cards(cache,one,copy,{Cards{},Cards{"retail:0001"}}));
    CHECK(serialize_campaign(one)==plain);

    one.rewards = {"retail:0001","retail:0002","retail:0002","retail:0301"};
    two.rewards = {"retail:0003","retail:0350"};
    const auto before = one.revision;
    CHECK(!trade_campaign_cards(cache,one,two,{Cards{"retail:0001","retail:0001"},Cards{}}));
    CHECK(!trade_campaign_cards(cache,one,two,{Cards{"retail:9999"},Cards{}}));
    CHECK(!trade_campaign_cards(cache,one,two,{Cards{"retail:0003"},Cards{}}));
    CHECK(one.revision==before && one.given.empty() && two.received.empty());

    // The deck keeps its own copy even when the chest has the same card.
    auto held = counts(campaign_inventory(one));
    auto other = counts(campaign_inventory(two));
    CHECK(trade_campaign_cards(cache,one,two,{Cards{"retail:0001","retail:0002"},Cards{"retail:0350"}}));
    auto now = counts(campaign_inventory(one));
    auto after = counts(campaign_inventory(two));
    CHECK(now["retail:0001"]==held["retail:0001"]-1 && now["retail:0002"]==held["retail:0002"]-1);
    CHECK(now["retail:0350"]==held["retail:0350"]+1 && after["retail:0350"]==other["retail:0350"]-1);
    CHECK(after["retail:0001"]==other["retail:0001"]+1 && after["retail:0002"]==other["retail:0002"]+1);
    CHECK(one.revision==before+1 && one.rewards.size()==4 && two.rewards.size()==2);
    CHECK(reloads(cache,story,one) && reloads(cache,story,two));

    // Trading back leaves no trace behind, however often it happens.
    CHECK(trade_campaign_cards(cache,one,two,{Cards{"retail:0350"},Cards{"retail:0001","retail:0002"}}));
    CHECK(one.given.empty() && one.received.empty() && two.given.empty() && two.received.empty());
    std::erase_if(held,[](const auto& entry) { return !entry.second; });
    std::erase_if(other,[](const auto& entry) { return !entry.second; });
    CHECK(counts(campaign_inventory(one))==held && counts(campaign_inventory(two))==other);

    // A received card can go into the deck and is then no longer tradable.
    CHECK(trade_campaign_cards(cache,one,two,{Cards{"retail:0301"},Cards{}}));
    auto deck = two.starting_deck;
    const auto swapped = deck[7];
    deck[7] = "retail:0301";
    CHECK(equip_campaign_deck(cache,two,deck));
    CHECK(!trade_campaign_cards(cache,one,two,{Cards{},Cards{"retail:0301"}}));
    CHECK(trade_campaign_cards(cache,one,two,{Cards{},Cards{swapped}}));
    CHECK(!equip_campaign_deck(cache,two,two.starting_deck));
    CHECK(reloads(cache,story,one) && reloads(cache,story,two));

    // Ten cards at a time. A full chest turns further copies away.
    two.rewards.insert(two.rewards.end(),250,"retail:0024");
    one.rewards.insert(one.rewards.end(),11,"retail:0024");
    CHECK(!trade_campaign_cards(cache,one,two,{Cards(11,"retail:0024"),Cards{}}));
    const auto owned = counts(campaign_inventory(two))["retail:0024"];
    const auto mine = counts(campaign_inventory(one))["retail:0024"];
    CHECK(trade_campaign_cards(cache,one,two,{Cards(10,"retail:0024"),Cards{}}));
    CHECK(counts(campaign_inventory(two))["retail:0024"]==owned);
    CHECK(counts(campaign_inventory(one))["retail:0024"]==mine-10);
    CHECK(reloads(cache,story,one));

    // Edited files must not create cards.
    auto cheat = one;
    cheat.given.assign(3,"retail:0350");
    CHECK(!deserialize_campaign(cache,story,serialize_campaign(cheat)));
    cheat = one;
    cheat.received.push_back("retail:0999");
    CHECK(!deserialize_campaign(cache,story,serialize_campaign(cheat)));
    cheat = save(cache,story,"ONE",11);
    cheat.given.push_back(cheat.starting_deck[3]);
    CHECK(!deserialize_campaign(cache,story,serialize_campaign(cheat)));
}

// Each number names one card of the deck list, wherever that card is.
bool numbered(const RetailFreeDuelSession& duel) {
    for (std::size_t side=0;side<2;++side) {
        const auto& player = duel.match->state().players[side];
        const auto& list = duel.replay.starting_decks[side];
        std::set<unsigned> seen;
        if (player.hand.size()!=player.hand_numbers.size()) return false;
        for (std::size_t i=0;i<player.hand.size();++i) {
            const auto n = player.hand_numbers[i];
            if (n<1 || n>40 || list[n-1]!=player.hand[i] || !seen.insert(n).second) return false;
        }
        for (const auto& unit : player.field) {
            if (unit.face_down && (!unit.number || list[unit.number-1]!=unit.card_id)) return false;
            if (unit.number && !seen.insert(unit.number).second) return false;
        }
        for (std::size_t i=0;i<5;++i) {
            if (player.back_row[i].empty()) continue;
            const auto n = player.back_numbers[i];
            if (n<1 || list[n-1]!=player.back_row[i] || !seen.insert(n).second) return false;
        }
    }
    return true;
}

// Side `strong` attacks, the other one only plays its cards.
int play(const RetailCache& cache, RetailFreeDuelSession& duel, unsigned strong, bool& fine) {
    for (int step=0; step<2000 && !duel.result; ++step) {
        const auto actor = duel.match->state().active_player;
        const auto legal = retail_player_legal_actions(duel);
        if (legal.empty()) { fine=false; break; }
        std::string pick = "end";
        for (const auto& action : legal) {
            fine = fine && action.actor==actor;
            if (action.type==ActionType::SetMagic && step%3==0) { pick=retail_action_id(action); break; }
            if (action.type==ActionType::Play) {
                pick = retail_action_id(action);
                if (step%2) pick = "set:"+pick.substr(5);
                break;
            }
            if (action.type==ActionType::Attack && actor==strong) { pick=retail_action_id(action); break; }
        }
        const auto parsed = parse_retail_action_id(duel,pick);
        if (!parsed) { fine=false; break; }
        auto wrong = *parsed.value;
        wrong.actor ^= 1;
        fine = fine && !apply_retail_player_action(cache,duel,wrong).accepted;
        const auto done = apply_retail_player_action(cache,duel,*parsed.value);
        fine = fine && done.accepted && done.opponent_actions.empty() && numbered(duel);
        if (step%7==0) {
            const auto copy = deserialize_retail_free_duel(cache,serialize_retail_free_duel(duel));
            fine = fine && copy && copy.value->match->state()==duel.match->state() && copy.value->metrics[1].turns==duel.metrics[1].turns;
        }
        if (!fine) { std::cerr << "stopped at step " << step << " " << pick << '\n'; break; }
    }
    return duel.result ? duel.result->winner : -1;
}

void duels(const RetailCache& cache) {
    const auto story = make_story_campaign(cache);
    const auto one = save(cache, story, "ONE", 11);
    const auto two = save(cache, story, "TWO", 12);
    const std::array<Cards,2> decks{one.starting_deck,two.starting_deck};
    CHECK(!create_versus_duel(cache,5,decks,{0,8000}));
    CHECK(!create_versus_duel(cache,5,decks,{8000,8001}));
    CHECK(!create_versus_duel(cache,5,{decks[0],Cards(39,decks[1][0])},{8000,8000}));
    std::set<int> winners;
    for (unsigned strong=0; strong<2; ++strong) for (std::uint32_t seed=1; seed<=6; ++seed) {
        auto made = create_versus_duel(cache,seed,decks,{strong ? 500 : 8000,strong ? 8000 : 1500});
        CHECK(made);
        if (!made) return;
        auto& duel = *made.value;
        CHECK(duel.match->state().active_player==0 && duel.match->state().terrain==0);
        CHECK(duel.match->state().players[0].life_points==(strong ? 500 : 8000));
        CHECK(numbered(duel) && duel.versus());
        bool fine = true;
        const int winner = play(cache,duel,strong,fine);
        CHECK(fine && winner>=0);
        winners.insert(winner);
        CHECK(duel.result && !duel.result->rank.empty() && duel.result->reward_card_id.empty());
        CHECK(verify_retail_free_duel_replay(cache,duel).valid);
        const auto bytes = serialize_retail_free_duel(duel);
        const auto copy = deserialize_retail_free_duel(cache,bytes);
        CHECK(copy && serialize_retail_free_duel(*copy.value)==bytes);
        // The computer must never be handed a two-player file, or the reverse.
        auto old = bytes;
        old.replace(old.find("DUEL 5"),6,"DUEL 4");
        CHECK(!deserialize_retail_free_duel(cache,old));
    }
    CHECK(winners==std::set<int>({0,1}));
    auto computer = create_retail_free_duel_with_deck(cache,"retail:duelist:01",9,decks[0]);
    CHECK(computer && !computer.value->versus() && computer.value->schema_version==4);
    if (computer) {
        auto bytes = serialize_retail_free_duel(*computer.value);
        CHECK(bytes.find("life_points")==std::string::npos);
        bytes.replace(bytes.find("DUEL 4"),6,"DUEL 5");
        CHECK(!deserialize_retail_free_duel(cache,bytes));
    }
}
} // namespace

int main(int argc, char** argv) {
    if (argc!=2) return 64;
    auto cache = load_retail_cache(argv[1]);
    if (!cache) {
        for (const auto& e : cache.errors) std::cerr << e.code << ": " << e.message << '\n';
        return 1;
    }
    openings(*cache.value);
    recoveries(*cache.value);
    lights(*cache.value);
    traps(*cache.value);
    trades(*cache.value);
    duels(*cache.value);
    if (!failures) std::cout << "TWO-SAVE MODES PASS\n";
    return failures ? 1 : 0;
}
