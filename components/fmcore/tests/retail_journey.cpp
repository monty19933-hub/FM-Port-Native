// Real retail inventory, no pack, synthetic state, loaner or autoplay_campaign.
// Drive the same player action, rematch, purchase and preparation APIs as the
// desktop bridge. The player policy is a test driver, not an opponent oracle.
#include "fmcore/fmcore.hpp"
#include "../src/digest.hpp"

#include <algorithm>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <sstream>
#include <stdexcept>

namespace {
using namespace fmcore;

#define CHECK(condition) do { if (!(condition)) throw std::runtime_error(#condition); } while (false)

struct Journey {
    const RetailCache& cache;
    const CampaignDefinition& story;
    CampaignProgress p;
    unsigned saves = 0, free_wins = 0, games = 0, retries = 0, edits = 0;

    std::string route{};
    bool recording = false;

    // Only record inputs and checksums. Replay has to earn every reward.
    void record(std::string_view kind, std::string_view value = {}) {
        if (!recording) return;
        route += std::to_string(p.revision)+" "+detail::sha256(serialize_campaign(p))+" ";
        route += kind;
        route += " ";
        route += value;
        route += "\n";
    }

    void restore() {
        const auto bytes = serialize_campaign(p);
        auto loaded = deserialize_campaign(cache,story,bytes);
        if (!loaded) throw std::runtime_error(loaded.errors.front().message);
        CHECK(serialize_campaign(*loaded.value)==bytes);
        p = std::move(*loaded.value);
        ++saves;
    }

    // Prefer Dragon/Thunder chains, their compatible equipment and Raigeki.
    // Preserve acquisition order for tied cards. Respect three copies.
    void rebuild() {
        auto inventory = p.starting_deck;
        inventory.insert(inventory.end(),p.purchases.begin(),p.purchases.end());
        inventory.insert(inventory.end(),p.rewards.begin(),p.rewards.end());
        auto score = [&](const std::string& id) {
            const auto& x = *cache.card(id);
            if (x.retail_id==332 || x.retail_id==337 || x.attack>=2600) return 11000;
            if (cache.content().compatible(id,"retail:0613")) return 9000;
            if (x.retail_type=="thunder" || x.retail_type=="dragon") return 4000+x.attack;
            return x.attack;
        };
        std::stable_sort(inventory.begin(),inventory.end(),[&](auto& a,auto& b){return score(a)>score(b);});
        std::vector<std::string> deck;
        std::map<std::string,int> copies;
        for (const auto& id : inventory) {
            if (++copies[id]<=3) deck.push_back(id);
            if (deck.size()==40) break;
        }
        CHECK(deck.size()==40);
        if (deck==p.equipped_deck) return;
        CHECK(equip_campaign_deck(cache,p,deck));
        if (recording) {
            std::string cards;
            for (const auto& id : deck) cards+=id+",";
            record("equip",cards);
        }
        ++edits;
        restore();
    }

    void train(std::string_view rival, unsigned count) {
        const auto node = p.current_node_id;
        const auto wins = p.completed_duels;
        for (unsigned n=1; n<=count; ++n) {
            CHECK(start_rematch(cache,story,p,rival));
            record("challenge",rival);
            ++games;
            for (int turn=0; !p.rematch->result; ++turn) {
                CHECK(turn<256);
                auto cmd = retail_action_id(choose_retail_deterministic_action(cache,*p.rematch,0));
                CHECK(play_rematch(cache,p,cmd).accepted);
                record("play",cmd);
                if (turn==0 && n==1) restore();
            }
            if (p.rematch->result->winner==0) ++free_wins;
            if (n==1) restore();
            CHECK(leave_rematch(p));
            record("leave");
            // Passwords come from the private import. Only purchase when
            // funds suffice, and at most once per password per profile.
            for (unsigned id : {122,45,191,200,211,537,298,296,610,463,461,10,31,332,334,308,315}) {
                const auto& card = cache.cards().at(id-1);
                CHECK(card.retail_id==id);
                if (std::find(p.purchases.begin(),p.purchases.end(),card.id)!=p.purchases.end()) continue;
                if (!p.flags.contains("star_chips") || p.flags.at("star_chips")<card.starchip_cost) continue;
                CHECK(exchange_password(cache,p,card.password));
                record("buy",card.password);
                restore();
                break;
            }
            if (n%10==0 || n==count) rebuild();
        }
        CHECK(p.current_node_id==node && p.completed_duels==wins && !p.rematch);
    }

    void choose(const std::string& action) {
        CHECK(action!="loaner");
        const auto choices = available_campaign_choices(cache,story,p);
        const auto found = std::find_if(choices.begin(),choices.end(),[&](const auto& item){
            return item.unlocked && (item.id==action || item.id=="node:native:story-v2:"+action);
        });
        if (found==choices.end()) throw std::runtime_error("missing choice: "+action);
        if (found->kind==CampaignNodeKind::Duel) {
            CHECK(prepare_campaign_duel(cache,story,p,found->id,p.equipped_deck.empty() ? p.starting_deck : p.equipped_deck));
        } else {
            CHECK(choose_campaign_choice(cache,story,p,found->id));
        }
        record("choose",found->id);
        CHECK(!p.flags.contains("loaner"));
        restore();
    }

    // Optional handoff to the native UI test. A fresh private directory
    // is required; the test never opens the user's application profile.
    void play(const std::filesystem::path& fixture) {
        std::string last_start;
        std::string last_actions;
        CHECK(p.starting_deck==cache.starter_deck(p.seed)->cards);
        CHECK(!leave_rematch(p));
        recording = !fixture.empty();
        record("start");
        std::istringstream path(
            "simon escape city teana ready1 duel1 won1 festival festival-duel teana jono-duel match7 "
            "seto-win finish-games palace bedtime invasion hall power servant guards seto refuse puzzle "
            "flight heishin face duel8 shatter sleep wake tournament round9 match9 round10 match10 round11 match11 "
            "round12 match12 round13 match13 round14 match14 round15 match15 round16 match16 round17 "
            "match17 ruins world-map palace-guard guard-win visit-valley ask-ruins leave outside search-room visit-valley "
            "give-map map return leave match21 match22 temples match23 match24 temples match25 match26 "
            "temples match27 match28 temples match29 match30 temples meet-shopkeeper visit-refuge rescue right right left "
            "right ahead match34 match35 match36 match37 match38 epilogue end");
        for (std::string action; path>>action;) {
            if (action=="match9") train("retail:duelist:03",30);
            if (action=="match10") train("retail:duelist:09",40);
            if (action=="visit-valley" && games==70) train("retail:duelist:18",100);
            choose(action);
            while (p.phase==CampaignPhase::Duel) {
                const bool last = !fixture.empty() && p.current_node_id=="native:story-v2:match38";
                if (last) {
                    last_start = serialize_campaign(p);
                    last_actions.clear();
                }
                CHECK(p.active_duel && p.active_duel->player_template_id=="campaign:new-game-deck");
                for (int i=0; p.phase==CampaignPhase::Duel; ++i) {
                    CHECK(i<256);
                    const auto cmd = retail_action_id(choose_retail_deterministic_action(cache,*p.active_duel,0));
                    CHECK(apply_campaign_action(cache,story,p,cmd).accepted);
                    record("play",cmd);
                    if (last) last_actions += cmd+"\n";
                    if (i==0 || p.phase!=CampaignPhase::Duel) restore();
                }
                if (action=="duel8") {
                    CHECK(p.phase==CampaignPhase::Failed);
                } else if (p.phase==CampaignPhase::Failed) {
                    // A guard against a loop, not a rule. Without a free hit on
                    // turn one this simple player loses far more often.
                    CHECK(++retries<2000);
                    choose("retry");
                }
            }
        }
        CHECK(p.phase==CampaignPhase::Complete && p.completed_duels==30);
        // The number of purchases depends on the cards this player was dealt.
        CHECK(p.current_node_id=="native:story-v2:end");
        CHECK(campaign_drops(p) ? p.purchases.size()>=10 : p.purchases.size()==15);
        CHECK(p.rewards.size()==p.completed_duels+free_wins && games==170);
        if (!fixture.empty()) {
            CHECK(!last_start.empty() && !last_actions.empty());
            CHECK(std::filesystem::create_directory(fixture));
            auto save = [&](const char* name, const std::string& bytes) {
                std::ofstream file(fixture/name,std::ios::binary);
                file.exceptions(std::ios::badbit|std::ios::failbit);
                file << bytes;
                file.close();
            };
            save("start.fmprofile",last_start);
            save("actions.txt",last_actions);
            save("route.txt",route);
            save("end.fmprofile",serialize_campaign(p));
        }
        std::cout<<"FM_JOURNEY_RETAIL_OK seed="<<p.seed<<" drops="<<campaign_drops(p)<<" revision="<<p.revision
                 <<" wins="<<p.completed_duels<<" retries="<<retries<<" rematches="<<free_wins<<"/"<<games
                 <<" purchases="<<p.purchases.size()<<" edits="<<edits<<" reloads="<<saves<<"\n";
    }
};
}

int main(int argc, char** argv) {
    if (argc!=2 && (argc!=4 || std::string_view(argv[2])!="--ending")) return 1;
    auto loaded = load_retail_cache(argv[1]);
    if (!loaded) return 1;
    const auto& cache = *loaded.value;
    const auto story = make_story_campaign(cache);
    // The game always starts with a number of cards for each win. The
    // original award (0) stays covered for saves and duels from before.
    for (const unsigned drops : {1U,0U}) for (const auto seed : {116U,424242U}) {
        CampaignCreateOptions options;
        options.profile_name = "PLAYER";
        options.seed = seed;
        options.drops = drops;
        auto created = create_campaign(cache,story,std::move(options));
        if (!created) return 1;
        Journey test{cache,story,std::move(*created.value)};
        try {
            test.play(argc==4 ? argv[3] : "");
            if (argc==4) return 0;
        } catch (const std::exception& e) {
            std::cerr<<seed<<" drops "<<drops<<" "<<test.p.current_node_id<<" revision "<<test.p.revision<<": "<<e.what()<<"\n";
            return 1;
        }
    }
}
