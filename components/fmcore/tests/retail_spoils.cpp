// Cards for a win: 1 to 15 from all three tables of a duelist, whatever the
// rank was. Duels without a drop count keep the original award.
#include "fmcore/fmcore.hpp"

#include <algorithm>
#include <cmath>
#include <iostream>
#include <map>
#include <set>

namespace {
using namespace fmcore;
using Cards = std::vector<std::string>;
int failures = 0;
#define CHECK(condition) do { if (!(condition)) { ++failures; \
    std::cerr << "line " << __LINE__ << ": " << #condition << '\n'; } } while (false)

CampaignProgress start(const RetailCache& cache, const CampaignDefinition& story, unsigned drops) {
    CampaignCreateOptions options;
    options.profile_name = "PLAYER";
    options.seed = 424242;
    options.drops = drops;
    auto made = create_campaign(cache,story,std::move(options));
    if (!made) {
        for (const auto& e : made.errors) std::cerr << e.code << ": " << e.message << '\n';
        std::exit(1);
    }
    return std::move(*made.value);
}

RetailFreeDuelSession duel(const RetailCache& cache, unsigned drops, std::uint32_t seed = 1234) {
    auto made = create_retail_free_duel_with_deck(cache,"retail:duelist:01",seed,Cards(40,"retail:0001"));
    if (!made) std::exit(1);
    made.value->drops = drops;
    if (!autoplay_retail_free_duel(cache,*made.value,4096)) std::exit(1);
    return std::move(*made.value);
}

std::string changed(std::string text, std::string_view from, std::string_view to) {
    const auto at = text.find(from);
    CHECK(at!=std::string::npos);
    if (at!=std::string::npos) text.replace(at,from.size(),to);
    return text;
}

// Each card appears as often as the average of the three tables says.
void odds(const RetailCache& cache) {
    constexpr int draws = 60000;
    for (const auto& duelist : cache.opponents()) {
        const auto& p = duelist.drop_pools;
        PsxRng rng(duelist.retail_id*7919U);
        std::vector<int> seen(p.sa_pow.size());
        for (int i=0;i<draws;++i) {
            const auto card = RetailFreeDuelResult::draw_spoil(p,rng);
            CHECK(card>=1 && card<=seen.size());
            if (card>=1 && card<=seen.size()) ++seen[card-1];
        }
        CHECK(rng.calls()==2U*draws);
        for (std::size_t i=0;i<seen.size();++i) {
            const double chance = (p.sa_pow[i]+p.bcd_pow[i]+p.sa_tec[i])/6144.0;
            const double expected = chance*draws;
            CHECK(chance>0 || seen[i]==0);
            CHECK(std::abs(seen[i]-expected)<=6*std::sqrt(expected)+2);
        }
    }
}

void duels(const RetailCache& cache) {
    const auto& p = cache.opponent("retail:duelist:01")->drop_pools;
    const auto original = duel(cache,0);
    CHECK(original.result->winner==0 && original.result->spoils.empty());
    CHECK(original.result->prizes()==Cards{original.result->reward_card_id});
    CHECK(serialize_retail_free_duel(original).find("drops")==std::string::npos);
    Cards most;
    for (unsigned n=1;n<=kMaximumDrops;++n) {
        const auto played = duel(cache,n);
        const auto& r = *played.result;
        CHECK(r.winner==0 && r.spoils.size()==n && r.prizes()==r.spoils);
        CHECK(r.reward_card_id==r.spoils[0] && r.reward_name==cache.card(r.spoils[0])->name);
        // The drop count changes nothing else about the duel.
        CHECK(played.match->state_hash()==original.match->state_hash());
        CHECK(r.rank==original.result->rank && r.star_chips()==original.result->star_chips());
        for (const auto& id : r.spoils) {
            const auto i = cache.card(id)->retail_id-1;
            CHECK(p.sa_pow[i]+p.bcd_pow[i]+p.sa_tec[i]>0);
        }
        // Asking for more cards never changes the ones before them.
        CHECK(std::equal(most.begin(),most.end(),r.spoils.begin()));
        most = r.spoils;
        const auto bytes = serialize_retail_free_duel(played);
        const auto again = deserialize_retail_free_duel(cache,bytes);
        CHECK(again && *again.value->result==r && again.value->drops==n);
        CHECK(again && serialize_retail_free_duel(*again.value)==bytes);
        CHECK(again && again.value->duel_rng.calls()==played.duel_rng.calls());
        const auto count = std::to_string(n);
        CHECK(!deserialize_retail_free_duel(cache,changed(bytes,"drops "+count+" ","drops 16 ")));
        CHECK(!deserialize_retail_free_duel(cache,changed(bytes,"drops "+count+" ","drops 0 ")));
    }
    // Neither the cards nor their number can be edited afterwards.
    const auto bytes = serialize_retail_free_duel(duel(cache,3));
    CHECK(!deserialize_retail_free_duel(cache,changed(bytes,"drops 3 3","drops 4 3")));
    CHECK(!deserialize_retail_free_duel(cache,changed(bytes,"drops 3 3","drops 3 2")));
    auto swapped = duel(cache,3);
    swapped.result->spoils[1] = swapped.result->spoils[1]=="retail:0001" ? "retail:0002" : "retail:0001";
    CHECK(!deserialize_retail_free_duel(cache,serialize_retail_free_duel(swapped)));
    const auto line = bytes.find("drops ");
    auto cut = bytes;
    cut.erase(line,cut.find('\n',line)+1-line);
    CHECK(!deserialize_retail_free_duel(cache,cut));
}

bool reloads(const RetailCache& cache, const CampaignDefinition& story, const CampaignProgress& p) {
    const auto bytes = serialize_campaign(p);
    const auto copy = deserialize_campaign(cache,story,bytes);
    if (!copy) for (const auto& e : copy.errors) std::cerr << e.code << ": " << e.message << '\n';
    // The list of cards belongs to the duel and is not kept after it.
    return copy && serialize_campaign(*copy.value)==bytes &&
        (!p.active_duel || copy.value->last_duel_result==p.last_duel_result);
}

// Free Duel against an opponent who is open from the start.
void free_duel(const RetailCache& cache, const CampaignDefinition& story, unsigned drops) {
    auto p = start(cache,story,drops);
    std::size_t wins = 0;
    for (int game=0;game<40 && wins<2;++game) {
        CHECK(start_rematch(cache,story,p,"retail:duelist:39"));
        CHECK(p.rematch->drops==drops);
        CHECK(reloads(cache,story,p));
        for (int i=0;i<256 && !p.rematch->result;++i)
            CHECK(play_rematch(cache,p,retail_action_id(choose_retail_deterministic_action(cache,*p.rematch,0))).accepted);
        const auto& r = *p.rematch->result;
        if (r.winner==0) {
            ++wins;
            const auto won = r.prizes();
            CHECK(won.size()==std::max(1U,drops));
            CHECK(std::equal(won.rbegin(),won.rend(),p.rewards.rbegin()));
        } else {
            CHECK(r.prizes().empty());
        }
        CHECK(p.rewards.size()==wins*std::max(1U,drops));
        CHECK(reloads(cache,story,p));
        CHECK(leave_rematch(p));
    }
    CHECK(wins==2);
    CHECK(campaign_inventory(p).size()==40+p.rewards.size());
}

void saves(const RetailCache& cache, const CampaignDefinition& story) {
    CampaignCreateOptions many;
    many.profile_name = "PLAYER";
    many.drops = 16;
    CHECK(!create_campaign(cache,story,many));
    for (const unsigned drops : {0U,1U,5U,15U}) {
        auto p = start(cache,story,drops);
        CHECK(campaign_drops(p)==drops && reloads(cache,story,p));
        free_duel(cache,story,drops);
        // The story awards the same number.
        CHECK(autoplay_campaign(cache,story,p));
        CHECK(p.phase==CampaignPhase::Complete);
        CHECK(p.completed_duels && p.rewards.size()%std::max(1U,drops)==0);
        CHECK(p.rewards.size()>=p.completed_duels*std::max(1U,drops));
        CHECK(reloads(cache,story,p));
    }
    // An older save goes on with one card, but a duel that was already
    // running ends under the rule it began with.
    auto old = start(cache,story,0);
    CHECK(start_rematch(cache,story,old,"retail:duelist:39"));
    adopt_campaign_drops(old);
    CHECK(campaign_drops(old)==1 && old.rematch->drops==0 && reloads(cache,story,old));
    CHECK(leave_rematch(old));
    CHECK(start_rematch(cache,story,old,"retail:duelist:39"));
    CHECK(old.rematch->drops==1 && reloads(cache,story,old));
    auto five = start(cache,story,5);
    adopt_campaign_drops(five);
    CHECK(campaign_drops(five)==5);
    CHECK(start_rematch(cache,story,five,"retail:duelist:39"));
    five.rematch->drops = 6;
    CHECK(!deserialize_campaign(cache,story,serialize_campaign(five)));
    five.rematch.reset();
    for (const int value : {0,-1,16}) {
        five.flags["drops"] = value;
        CHECK(!deserialize_campaign(cache,story,serialize_campaign(five)));
    }
}
} // namespace

int main(int argc, char** argv) {
    if (argc!=2) return 1;
    const auto loaded = load_retail_cache(argv[1]);
    if (!loaded) return 1;
    const auto& cache = *loaded.value;
    odds(cache);
    duels(cache);
    saves(cache,make_story_campaign(cache));
    if (failures) return 1;
    std::cout << "FM_SPOILS_CORE_OK\n";
}
