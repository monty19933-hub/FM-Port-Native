#include "fmcore/fmcore.hpp"
#include "../src/digest.hpp"
#include "../src/battle_rng.hpp"
#include <iostream>
#include <numeric>
#include <string_view>

#define REQUIRE(x) do { if (!(x)) { std::cerr << "failed at " << __LINE__ << ": " #x << '\n'; return 1; } } while (false)

int main(int argc, char** argv) {
    using namespace fmcore;
    REQUIRE(argc == 2);
    auto loaded = load_retail_cache(argv[1]);
    REQUIRE(loaded);
    const auto& cache = *loaded.value;
    {
        // 80 threshold-edge and 50 mixed synthetic counters replayed
        // immediately before the USA result routine. Hash score (LE32),
        // grade, TEC flag and payout from the reference output.
        const auto* grade=cache.grading();
        REQUIRE(grade);
        std::string bytes;
        const auto sample=[&](const std::array<int,10>& v) {
            DuelMetrics m{v[0],v[1],v[2],v[3],v[4],v[5],v[6],v[7],v[8],v[9]};
            const int value=grade->score(m,false);
            RetailFreeDuelResult result;
            result.winner=0;
            result.rank=grade->rank(value);
            for (int i=0;i<4;++i) bytes+=static_cast<char>(static_cast<unsigned>(value)>>(8*i));
            bytes+=static_cast<char>(result.star_chips()-1);
            bytes+=static_cast<char>(result.rank.ends_with("TEC"));
            bytes+=static_cast<char>(result.star_chips());
        };
        for (std::size_t i=0;i<10;++i) for (int k=0;k<4;++k) for (int d:{-1,0}) {
            std::array v{1,1,0,1,0,0,6,7800,0,0};
            v[i]=grade->rows[i][k].limit+d;
            sample(v);
        }
        for (int i=0;i<50;++i) {
            std::array<int,10> v{};
            for (int k=0;k<10;++k) v[k]=(i*13+(i*(k+1)/3)*5)%(grade->rows[k][3].limit+1);
            sample(v);
        }
        REQUIRE(detail::sha256(bytes)=="0ad14402a1422d075102fd25dda72f98c74fc7d6f6399a7ce4ddc0f00400277e");
        REQUIRE(grade->rank(grade->score({1,1,0,1,0,0,6,7800,0,0},true))=="D-POW");
        REQUIRE(grade->rank(0)=="S-TEC" && grade->rank(49)=="D-TEC" && grade->rank(50)=="D-POW");
        // USA one field before payout. Score 97,87,...,7 covers all
        // ten grades. Compare post-draw RNG (LE32) and card (LE16).
        REQUIRE(cache.opponents().size()==39);
        bytes.clear();
        RetailFreeDuelResult award;
        award.winner=0;
        for (unsigned grade_id=0;grade_id<10;++grade_id) {
            award.rank=grade->rank(97-static_cast<int>(grade_id)*10);
            for (unsigned id=1;id<=39;++id) {
                const auto& duelist=cache.opponents()[id-1];
                REQUIRE(duelist.retail_id==id);
                for (unsigned test=0;test<16;++test) {
                    PsxRng rng(test*134701U+id*5003U+grade_id);
                    const auto card=award.draw_prize(duelist.drop_pools,rng);
                    REQUIRE(card>=1 && card<=722 && rng.calls()==1);
                    for (int i=0;i<4;++i) bytes+=static_cast<char>(rng.state()>>(8*i));
                    bytes+=static_cast<char>(card);
                    bytes+=static_cast<char>(card>>8);
                }
            }
        }
        REQUIRE(detail::sha256(bytes)=="13545af9dfd2df7bf4c6bf4503f13faa0fbfa4b6716df84c96403b42ec8aefc9");
        PsxRng captured(0x94e8136aU);
        award.rank="S-POW";
        const auto& teana=cache.opponents()[1].drop_pools;
        REQUIRE(award.draw_prize(teana,captured)==393 && captured.state()==0x0ab6c05bU);
        award.winner=1;
        REQUIRE(!award.draw_prize(teana,captured) && captured.calls()==1);
        for (unsigned version : {1U,2U,3U,4U}) {
            auto session=create_retail_free_duel_with_deck(cache,"retail:duelist:01",1234,
                std::vector<std::string>(40,"retail:0001"));
            REQUIRE(session && session.value->schema_version==4);
            auto& s=*session.value;
            s.schema_version=version;
            for (int n=0;n<100 && !s.result;++n) {
                const auto action=choose_retail_deterministic_action(cache,s,0);
                REQUIRE(apply_retail_player_action(cache,s,action).accepted);
            }
            REQUIRE(s.result && s.result->winner==0 && s.result->star_chips()>0);
            auto wire=serialize_retail_free_duel(s);
            auto decoded=deserialize_retail_free_duel(cache,wire);
            REQUIRE(decoded && serialize_retail_free_duel(*decoded.value)==wire);
            REQUIRE(decoded.value->metrics[0].attack_wins==s.metrics[0].attack_wins);
            if (version>=3) {
                REQUIRE(decoded.value->duel_rng.state()==s.duel_rng.state());
                REQUIRE(decoded.value->duel_rng.calls()==s.duel_rng.calls());
            }
            wire[wire.find("DUEL ")+5]='5';
            REQUIRE(!deserialize_retail_free_duel(cache,wire));
        }
    }
    // Teana: 801a7e20 and 801a7f10. Use unique IDs 1..40 instead of
    // copying a save; compare each shuffled player's original slot+1.
    {
        std::vector<std::string> slots;
        for (int i=0;i<40;++i) slots.push_back(cache.cards()[i].id);
        const auto digest=[&](const auto& cards) {
            std::string bytes;
            for (const auto& id:cards) {
                const auto n=cache.card(id)->retail_id;
                bytes.push_back(static_cast<char>(n&255));
                bytes.push_back(static_cast<char>(n>>8));
            }
            return detail::sha256(bytes);
        };
        const auto session=create_retail_free_duel_with_deck(cache,"retail:duelist:02",0xf8a08c46U,slots);
        REQUIRE(session);
        const auto& match=*session.value->match;
        REQUIRE(match.config().opponent_rolls==1347);
        REQUIRE(match.state().rng_calls==1987 && match.state().rng_state==0x6745e39dU);
        REQUIRE(digest(match.state().players[0].deck)=="b2eb4f905b12e2afa06dbfbb742849202897bc4336a06b152edc876f477723f4");
        REQUIRE(digest(match.config().starting_decks[1])=="bb8513095ada4389bd41efdbf31aa1527ac7b2b1391ed60edff9ff51b940e67d");
        REQUIRE(digest(match.state().players[1].deck)=="8a284b5274eba578a88468eaf26a6ffd228aa659f9ed3f98d3f41c2a87d6362e");
        auto loaded=deserialize_retail_free_duel(cache,serialize_retail_free_duel(*session.value));
        REQUIRE(loaded && loaded.value->match->state()==match.state());
        auto replay=loaded.value->replay;
        ++replay.opponent_rolls;
        REQUIRE(!verify_replay(cache.content(),replay).valid);
        replay.opponent_rolls=kMaxOpponentRolls+1;
        REQUIRE(!deserialize_replay(serialize_replay(replay)));
    }
    // Card-view impact boundaries and variable flame schedules from
    // isolated USA traces. Initial state is immediately before the hit.
    {
        const auto check=[&](std::uint32_t seed, int damage, unsigned losses, bool direct,
                             std::uint64_t calls, std::uint32_t after, bool glow=false) {
            PsxRng rng(seed);
            const Action attack{ActionType::Attack,0,0,direct ? -1 : 0};
            std::vector<Event> events;
            if (damage) events.push_back({EventType::LifePointsChanged,
                static_cast<std::uint8_t>(damage<0 ? 0 : 1),0,{},-std::abs(damage),
                direct ? "direct_attack" : "battle_damage"});
            for (unsigned i=0;i<losses;++i)
                events.push_back({EventType::MonsterDestroyed,0,1,{},0,losses>1 ? "mutual_battle" : "battle"});
            if (glow) {
                events.push_back({EventType::AttackDeclared,0,1,{},0,"monster"});
                events.back().star=GuardianStar::Pluto;
            }
            detail::battle_rng(rng,attack,events);
            return rng.calls()==calls && rng.state()==after;
        };
        REQUIRE(check(1,200,1,false,2940,0x348c8105U));
        REQUIRE(check(2,200,1,false,2937,0x0cdbfa1bU));
        REQUIRE(check(256,200,1,false,2953,0x08a002f1U));
        REQUIRE(check(0x556074f4U,-100,1,false,7799,0x0a4a364fU));
        REQUIRE(check(0x556074f4U,999,1,false,2950,0x463f985eU));
        REQUIRE(check(0x556074f4U,1000,1,false,5189,0xfd5c4ed9U));
        REQUIRE(check(0x556074f4U,3000,0,true,4864,0x602b2df4U));
        REQUIRE(check(0x556074f4U,0,2,false,10303,0x244e6a87U));
        // The stronger guardian star glows first. States before it, and
        // when the blow begins, from four isolated fights.
        const auto glows=[](std::uint32_t seed, unsigned steps, std::uint64_t calls) {
            PsxRng rng(seed), same(seed);
            const auto fields=detail::star_rng(rng);
            for (std::uint64_t i=0;i<calls;++i) (void)same.rand15();
            return fields==steps && rng.calls()==calls && rng.state()==same.state();
        };
        REQUIRE(glows(0x8228a16cU,46,3234));
        REQUIRE(glows(0x3143d1faU,47,3308));
        // The whole fight: 1800 damage, a guard broken, 3050 damage.
        REQUIRE(check(0x8228a16cU,1800,1,false,8414,0x09200f5eU,true));
        REQUIRE(check(0x8228a16cU,0,1,false,8375,0x0ca53067U,true));
        REQUIRE(check(0x3143d1faU,3050,1,false,8486,0x31a79a14U,true));
        PsxRng award(0xfd5c4ed9U);
        for (unsigned j=0;j<14;++j) (void)award.rand15();
        REQUIRE(award.state()==0xc288f413U);
        RetailFreeDuelResult result;
        result.winner=0;
        result.rank="S-POW";
        REQUIRE(result.draw_prize(cache.opponents()[1].drop_pools,award)==24);
        REQUIRE(award.state()==0x285fe650U);
    }
    // Two consecutive USA Teana turns. Arrange just the player's first
    // three hand slots, leaving the opponent's deal completely seed-driven.
    {
        constexpr std::uint32_t seed=0xf8a08c46U;
        std::vector<std::string> deck(40,"retail:0475");
        std::vector<int> order(40);
        std::iota(order.begin(),order.end(),0);
        PsxRng(seed).shuffle_fm_40(order);
        deck[order[2]]="retail:0558";
        auto game=create_retail_free_duel_with_deck(cache,"retail:duelist:02",seed,deck);
        REQUIRE(game);
        auto& s=*game.value;
        const auto play=apply_retail_player_action(cache,s,{ActionType::Play,0,0});
        REQUIRE(play.accepted && play.state_hash==s.match->state_hash());
        REQUIRE(s.duel_rng.state()==0x6745e39dU);
        auto step=apply_retail_player_action(cache,s,{ActionType::EndTurn,0});
        REQUIRE(step.accepted && s.match->state().players[0].life_points==7800);
        REQUIRE(s.duel_rng.state()==0x556074f4U && s.duel_rng.calls()==1987+2943);
        auto reloaded=deserialize_retail_free_duel(cache,serialize_retail_free_duel(s));
        REQUIRE(reloaded && reloaded.value->duel_rng.state()==s.duel_rng.state());
        for (auto* game2:{&s,&*reloaded.value}) {
            REQUIRE(game2->match->state().players[0].hand[1]=="retail:0558");
            REQUIRE(apply_retail_player_action(cache,*game2,{ActionType::Play,0,1,-1,GuardianStar::Moon,true}).accepted);
            auto turn=apply_retail_player_action(cache,*game2,{ActionType::EndTurn,0});
            REQUIRE(turn.accepted && game2->match->state().players[0].life_points==7700);
            REQUIRE(game2->duel_rng.state()==0x0368dc6aU && game2->duel_rng.calls()==1987+2943+2954);
        }
        REQUIRE(serialize_retail_free_duel(s)==serialize_retail_free_duel(*reloaded.value));
    }
    // Before and after the original New Game producer at 8016a930.
    // The second input includes a rejected fourth copy, still advancing RNG.
    for (const auto seed:{0x638a095fU,116U}) {
        const auto starter=cache.starter_deck(seed);
        REQUIRE(starter && starter->cards.size()==40);
        REQUIRE(starter->calls==(seed==116 ? 13727U : 14034U));
        REQUIRE(starter->final_state==(seed==116 ? 0x4a9f50a7U : 0xde6bcc25U));
        std::string bytes;
        for (const auto& id:starter->cards) {
            REQUIRE(cache.content().playable(id));
            const auto n=cache.card(id)->retail_id;
            bytes.push_back(static_cast<char>(n&255));
            bytes.push_back(static_cast<char>(n>>8));
        }
        REQUIRE(detail::sha256(bytes)==(seed==116 ?
            "c1f251737bc74f62ff168ad95f5fc4eaf015bb9b516098ca269a20e7b37a9f98" :
            "bea914b1eb72123a38c3cec5b1090362d6bacb7318629941dbd5fb6b9a03c1b0"));
        const auto profile=create_campaign(cache,make_story_campaign(cache),"TEST",seed);
        REQUIRE(profile && profile.value->starting_deck==starter->cards);
    }
    {
        MatchConfig config;
        config.ruleset_id="retail:native-free-duel-rules";
        config.terrain=5;
        config.starting_decks[0].assign(40,"retail:0001");
        config.starting_decks[1].assign(40,"retail:0009");
        std::vector<int> order;
        for (int i=0;i<40;++i) order.push_back(i);
        PsxRng(config.seed).shuffle_fm_40(order);
        unsigned slot=0;
        for (int card:{332,1,315,1,337,336,347,342,330})
            config.starting_decks[0][order[slot++]]="retail:"+std::to_string(10000+card).substr(1);
        auto created=create_match(cache.content(),config);
        REQUIRE(created);
        auto& match=*created.value;
        auto log=begin_replay(cache.content(),match);
        const auto play=[&](Action a){return apply_and_record(match,a,log).accepted;};
        const auto advance=[&](){return play({ActionType::EndTurn,0}) && play({ActionType::EndTurn,1});};
        const auto& us=match.state().players[0];
        const auto& them=match.state().players[1];
        REQUIRE(!play({ActionType::Cast,0,2,0}));
        REQUIRE(!play({ActionType::Activate,0,0,-1}));
        REQUIRE(play({ActionType::SetMagic,0,0,4}));
        REQUIRE(us.back_row[4]=="retail:0332" && !play({ActionType::Play,0,0}));
        REQUIRE(advance() && play({ActionType::Play,0,0}));
        REQUIRE(match.battle_content().card("retail:0040")->attack==0);
        REQUIRE(play({ActionType::Activate,0,4,-1}) && us.back_row[4].empty());
        REQUIRE(match.state().terrain==3 && match.battle_content().card("retail:0040")->attack==200);
        REQUIRE(advance() && play({ActionType::Cast,0,0,0}));
        REQUIRE(us.field[0].equipment==500 && match.battle_content().card("retail:0001")->attack==3500);
        REQUIRE(play({ActionType::Attack,0,0,-1}) && them.life_points==4000);
        REQUIRE(advance() && play({ActionType::Play,0,0}) && us.field[1].equipment==0);
        REQUIRE(play({ActionType::EndTurn,0}) && play({ActionType::Play,1,0}) && play({ActionType::EndTurn,1}));
        REQUIRE(play({ActionType::Cast,0,0,-1}) && them.field.empty() && us.field.size()==2);
        REQUIRE(advance() && play({ActionType::SetMagic,0,0,2}));
        REQUIRE(advance() && play({ActionType::Cast,0,0,-1}) && them.life_points==3000);
        REQUIRE(advance() && play({ActionType::Cast,0,0,-1}) && us.life_points==8000);
        REQUIRE(advance() && play({ActionType::Cast,0,0,-1}) && match.state().terrain==1);
        REQUIRE(match.battle_content().card("retail:0001")->attack==3000);
        REQUIRE(play({ActionType::Activate,0,2,-1}) && us.field.empty() && us.back_row[2].empty());
        const auto decoded=deserialize_replay(serialize_replay(log));
        REQUIRE(decoded && verify_replay(cache.content(),*decoded.value).final_state==match.state());
    }
    // F8 0D: six distinct starting terrains. These do not change the
    // atlas definitions or leak into old sessions or neutral Free Duels.
    {
        constexpr int fields[]{0,0,0,0,0,0,0,0,6,0,0,0,0,0,0,0,0,0,0,0,0,
                               5,5,1,1,3,3,2,2,4,4,0,0,6,6,6,0,0,0,0};
        for (int id=1;id<=39;++id) {
            auto opponent="retail:duelist:"+std::to_string(id+100).substr(1);
            REQUIRE(cache.campaign_terrain(opponent)==fields[id]);
        }
        const std::vector<std::string> dragons(40,"retail:0001");
        auto mountain=create_retail_free_duel_with_deck(cache,"retail:duelist:25",1234,dragons);
        REQUIRE(mountain && mountain.value->match->config().terrain==3);
        auto loaded_duel=deserialize_retail_free_duel(cache,serialize_retail_free_duel(*mountain.value));
        REQUIRE(loaded_duel && loaded_duel.value->match->state_hash()==mountain.value->match->state_hash());
        auto plain=create_retail_free_duel(cache,"retail:duelist:25",1234);
        REQUIRE(plain && plain.value->match->config().terrain==0);
        MatchConfig config;
        config.ruleset_id="retail:native-free-duel-rules";
        config.starting_decks[0]=dragons;
        config.starting_decks[1]=dragons;
        auto neutral=create_match(cache.content(),config);
        REQUIRE(neutral);
        for (unsigned terrain=1;terrain<=6;++terrain) {
            config.terrain=terrain;
            auto created=create_match(cache.content(),config);
            REQUIRE(created);
            auto& match=*created.value;
            const auto& cards=match.battle_content();
            REQUIRE(match.state_hash()!=neutral.value->state_hash());
            REQUIRE(cards.card("retail:0001")->attack==(terrain==3?3500:3000));
            REQUIRE(cards.card("retail:0001")->defense==(terrain==3?3000:2500));
            REQUIRE(cards.card("retail:0008")->attack==(terrain==1?1300:800));
            REQUIRE(cards.card("retail:0060")->attack==(terrain==5?2100:1600));
            REQUIRE(cards.card("retail:0124")->attack==(terrain==5?1200:1700));
            REQUIRE(cards.card("retail:0040")->attack==(terrain==5?0:200));
            REQUIRE(cards.card("retail:0090")->defense==(terrain==6?1500:2000));
            REQUIRE(cards.card("retail:0002")->defense==(terrain==6?2500:2000));
            auto replay=begin_replay(cache.content(),match);
            REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},replay).accepted);
            REQUIRE(apply_and_record(match,match.legal_actions().front(),replay).accepted);
            REQUIRE(apply_and_record(match,{ActionType::Attack,1,0,-1},replay).accepted);
            REQUIRE(match.state().players[0].life_points==(terrain==3?4500:5000));
            auto decoded=deserialize_replay(serialize_replay(replay));
            REQUIRE(decoded && verify_replay(cache.content(),*decoded.value).final_state==match.state());
            decoded.value->terrain=0;
            REQUIRE(!verify_replay(cache.content(),*decoded.value).valid);
        }
        config.terrain=7;
        REQUIRE(!create_match(cache.content(),config));
        REQUIRE(cache.content().card("retail:0001")->attack==3000);
    }
    // Marked slots in a controlled opening hand: miss, fusion, miss.
    {
        MatchConfig config;
        config.ruleset_id = "retail:native-free-duel-rules";
        std::vector<std::string> indices;
        for (int i=0;i<40;++i) indices.push_back(std::to_string(i));
        PsxRng(config.seed).shuffle_fm_40(indices);
        for (auto& deck : config.starting_decks) deck.assign(40,"retail:0009");
        const std::vector<std::string> hand{"retail:0475","retail:0002","retail:0558","retail:0161","retail:0174"};
        for (std::size_t i=0;i<hand.size();++i) config.starting_decks[0][std::stoul(indices[i])] = hand[i];
        RetailFreeDuelSession session;
        session.match = create_match(cache.content(),config).value;
        REQUIRE(session.match);
        auto& match = *session.match;
        REQUIRE(match.state().players[0].hand==hand);
        REQUIRE(match.chain_result(13) && match.chain_result(13)->id==hand[2]);
        REQUIRE(match.chain_result(31) && match.chain_result(31)->id==hand[0]);
        REQUIRE(match.chain_result(134) && match.chain_result(134)->id=="retail:0456");
        REQUIRE(match.chain_result(1345) && match.chain_result(1345)->id==hand[4]);
        REQUIRE(match.chain_result(13452));
        auto replay = begin_replay(cache.content(),match);
        const auto before = match.state_hash();
        for (const int order : {0,1,11,1230,1431,15432*10,12346,-123}) {
            REQUIRE(!match.apply_action({ActionType::Chain,0,order}).accepted);
        }
        REQUIRE(!parse_retail_action_id(session,"chain:1345:moon"));
        REQUIRE(!parse_retail_action_id(session,"chain:01345:saturn"));
        REQUIRE(before==match.state_hash());
        const auto chain = parse_retail_action_id(session,"chain:1345:saturn");
        REQUIRE(chain && apply_and_record(match,*chain.value,replay).accepted);
        const auto& player = match.state().players[0];
        REQUIRE(player.hand.size()==1 && player.hand.front()==hand[1]);
        REQUIRE(player.field.size()==1 && player.field.front().card_id==hand[4]);
        REQUIRE(!player.field.front().face_down && player.field.front().guardian==GuardianStar::Saturn);
        REQUIRE(!match.apply_action(*chain.value).accepted);
        auto wire = deserialize_replay(serialize_replay(replay));
        REQUIRE(wire && verify_replay(cache.content(),*wire.value).final_state==match.state());
    }
    // With five occupied zones a marked hand is legal only on a
    // material. Check the terminal slot and all five consumed positions.
    {
        MatchConfig config;
        config.ruleset_id="retail:native-free-duel-rules";
        for (auto& deck : config.starting_decks) deck.assign(40,"retail:0009");
        RetailFreeDuelSession session;
        session.match=create_match(cache.content(),config).value;
        REQUIRE(session.match);
        auto& match=*session.match;
        auto replay=begin_replay(cache.content(),match);
        for (int j=0;j<5;++j) {
            REQUIRE(apply_and_record(match,match.legal_actions().front(),replay).accepted);
            REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},replay).accepted);
            REQUIRE(apply_and_record(match,{ActionType::EndTurn,1},replay).accepted);
        }
        REQUIRE(!match.chain_result(12));
        REQUIRE(!parse_retail_action_id(session,"field:5:1:moon"));
        REQUIRE(!parse_retail_action_id(session,"field:4:11:moon"));
        REQUIRE(!parse_retail_action_id(session,"field:-1:12:moon"));
        const auto act=parse_retail_action_id(session,"field:4:52134:moon");
        REQUIRE(act);
        const auto step=apply_and_record(match,*act.value,replay);
        REQUIRE(step.accepted && step.events.front().detail=="field_chain" && step.events.front().value==4);
        REQUIRE(match.state().players[0].hand.empty() && match.state().players[0].field.size()==5);
        REQUIRE(verify_replay(cache.content(),replay).final_state==match.state());
    }
    // CPU decisions measured with fixed hands in a private USA capture.
    // Negative numbers mean defend; positive numbers mean attack.
    REQUIRE(cache.strategy());
    {
        // One row per spell, rival and setup. Compare both the source
        // and the destination (rituals self-target) with the USA script.
        const auto& data=cache.content();
        const auto* ai=cache.strategy();
        const auto id=[](unsigned n){return "retail:"+std::to_string(10000+n).substr(1);};
        std::string bytes;
        for (unsigned spell=1;spell<=722;++spell) {
            const auto item=id(spell);
            const auto* recipe=data.ritual_recipe(item);
            if (!recipe && !data.equipment(item)) continue;
            std::vector<std::string> pool;
            if (!recipe) {
                for (unsigned i=1;i<=722;++i)
                    if (data.compatible(item,id(i))) pool.push_back(id(i));
                REQUIRE(!pool.empty());
            }
            for (unsigned cpu=1;cpu<=39;++cpu) for (unsigned mode=0;mode<3;++mode) {
                MatchState s;
                s.active_player=1;
                auto& us=s.players[1];
                us.life_points=s.players[0].life_points=8000;
                s.players[0].field.push_back({id(1)});
                s.players[0].back_row[0]=id(686);
                const unsigned t=spell+cpu, slot=t%5;
                for (unsigned j=0;j<5;++j) {
                    us.field.push_back({id(1+(37*t+19*j)%290)});
                    us.back_row[j]=id(j%2 ? 337 : 686);
                }
                us.back_row[slot]=item;
                if (recipe) {
                    for (unsigned j=0;j<3;++j)
                        if (mode!=1 || j!=t%3) us.field[(j+2*t)%5].card_id=(*recipe)[j];
                } else if (mode!=1) us.field[(3*t)%5].card_id=pool[t%pool.size()];
                if (mode==2) us.back_row[(slot+2)%5]=id(recipe ? 670 : 657);
                PsxRng rng(0x36bbe20aU);
                const auto a=ai->choose_magic(ai->profiles[cpu-1],cache,data,s,rng);
                bytes+=static_cast<char>(a ? a->source_index+6 : 0);
                bytes+=static_cast<char>(!a ? 0 : a->target_index<0 ? a->source_index+6 : a->target_index+1);
                if (a && recipe) {
                    const auto* result=data.ritual_result(us.back_row.at(a->source_index),us);
                    REQUIRE(result && result->guardian_primary==a->guardian);
                }
            }
        }
        REQUIRE(bytes.size()==6786*2);
        REQUIRE(detail::sha256(bytes)=="2403dd813383dec206926ec9493ded1e275a77100d61057e605d651f3b552155");
    }
    // SLUS field dispatch: 7 terrains x 7 set spells x 39 CPU profiles.
    // Match the original activation slot (6) or no activation (0).
    {
        std::string bytes;
        unsigned changed=0;
        const auto id=[](unsigned n){return "retail:"+std::to_string(10000+n).substr(1);};
        for (unsigned terrain=0;terrain<=6;++terrain) {
            MatchConfig config;
            config.ruleset_id="retail:native-free-duel-rules";
            config.terrain=terrain;
            for (auto& deck:config.starting_decks) deck.assign(40,id(1));
            auto match=create_match(cache.content(),config);
            REQUIRE(match);
            const auto& data=match.value->battle_content();
            for (unsigned spell:{348U,349U,669U,661U,320U,337U,336U}) {
                for (unsigned cpu=1;cpu<=39;++cpu) {
                    MatchState state;
                    state.terrain=terrain;
                    state.players[0].life_points=1000;
                    state.players[1].life_points=8000;
                    state.players[1].back_row[0]=id(spell);
                    state.players[1].field.push_back({id(1+(cpu*23)%290)});
                    state.players[0].field.push_back({id(1+(cpu*19)%290)});
                    const auto* ai=cache.strategy();
                    PsxRng rng(0x3117f40aU+cpu*1103515245U);
                    auto legacy=rng;
                    const auto& profile=ai->profiles[cpu-1];
                    const auto decision=ai->choose_magic(profile,cache,data,state,rng);
                    const auto old=ai->choose_magic(profile,cache,data,state,legacy,false);
                    changed+=decision!=old;
                    bytes+=static_cast<char>(decision ? decision->source_index+6 : 0);
                }
            }
        }
        REQUIRE(changed==75);
        REQUIRE(detail::sha256(bytes)=="d3c96569cfd782002c5e43b2bd53f0b313c2292c634e1d33a732368749f96ef8");
    }
    // First back-row activation slot (6..10), or zero for no activation.
    // Each corpus was captured independently with the USA field script;
    // neither our generated board set nor this test includes game assets.
    for (unsigned seed:{314U,324U,325U,316U}) {
        constexpr unsigned spells[]={672,343,344,345,346,347,338,339,340,341,342,350,348,320,
            329,653,656,660,662,663,664,349,669,661,337,330,331,332,333,334,335,336};
        constexpr unsigned focus[]={320,348,350,349,337,336,661,332,334,335};
        const unsigned count=seed==314 ? 1560 : seed==324 ? 1872 : seed==325 ? 1170 : 195;
        std::string bytes;
        for (unsigned group=0;group<(seed==316 ? 10U : 1U);++group) {
            std::uint32_t x=seed;
            const auto draw=[&](unsigned m) {
                x=x*1664525U+1013904223U;
                return (x>>12)%m;
            };
            const auto id=[](unsigned n){return "retail:"+std::to_string(10000+n).substr(1);};
            for (unsigned i=0;i<count;++i) {
                MatchState state;
                for (unsigned side:{1U,0U}) {
                    const auto n=draw(6);
                    for (unsigned j=0;j<n;++j) {
                        const auto* info=cache.card(id(1+draw(290)));
                        REQUIRE(info);
                        const auto flags=draw(4);
                        const int bonus=500*(static_cast<int>(draw(5))-2);
                        state.players[side].field.push_back({info->id,info->guardian_primary,
                            false,bool(flags&2),bool(flags&1),bonus});
                    }
                }
                auto& row=state.players[1].back_row;
                const auto n=1+draw(5);
                for (unsigned j=0;j<n;++j) row[j]=id(spells[draw(std::size(spells))]);
                const auto traps=draw(3);
                for (unsigned j=0;j<traps;++j) state.players[0].back_row[j]=id(686);
                if (seed==325 || seed==316) row={id(seed==325 ? 320 : focus[group])};
                for (unsigned side:{0U,1U}) state.players[side].life_points=100+100*static_cast<int>(draw(80));
                PsxRng rng(0x3117f40aU+i*1103515245U);
                const auto* ai=cache.strategy();
                const auto magic=ai->choose_magic(ai->profiles[i%39],cache,cache.content(),state,rng);
                bytes+=static_cast<char>(magic ? magic->source_index+6 : 0);
            }
        }
        const auto expected=seed==314 ? "ede2315f8dd041932dc6e88fc944c812c6ff8f1bc9c535f26e5b53fa06ac06d1" :
            seed==324 ? "00f168c6b8c7fec0645f5293ec08834df797b6997dbbb711c94bfb877d155280" :
            seed==325 ? "b8dd794189bbeff760c51f4a2b6b04d62e387033ddffb7f903ff5bb8300d8241" :
                        "57f42a1e3d712fa242062e6eead609d50b47332d229972b9659470d04b21a1d7";
        if (detail::sha256(bytes)!=expected) std::cerr<<"Magic corpus "<<seed<<" mismatch\n";
        REQUIRE(detail::sha256(bytes)==expected);
    }
    {
        // 3,600 field dispatches with Teana and 144 setups x 39 rivals.
        // Rebuild the boards without shipping a snapshot. Compare source,
        // target, stance and the exact post-decision RNG, not a win count.
        std::uint32_t x=13;
        const auto draw=[&](unsigned m) {
            x=x*1664525U+1013904223U;
            return (x>>12)%m;
        };
        std::string teana,roster,one,low,cutoffs;
        const auto sample=[&](const MatchState& state, unsigned cpu,unsigned index,std::string& bytes) {
            PsxRng rng(0x266c541dU+index*1103515245U);
            const auto* ai=cache.strategy();
            const auto choice=ai->choose_field(ai->profiles[cpu-1],cache,cache.content(),state,rng);
            bytes+=static_cast<char>(choice.source+1);
            bytes+=static_cast<char>(!choice.strike ? 0 : choice.target<0 ? 58 : choice.target+56);
            bytes+=static_cast<char>(choice.defend);
            for (int i=0;i<4;++i) bytes+=static_cast<char>(rng.state()>>(8*i));
        };
        for (unsigned index=0; index<3600; ++index) {
            MatchState state;
            for (unsigned side=0; side<2; ++side) {
                const unsigned count=draw(5+side)+1-side;
                for (unsigned j=0; j<count; ++j) {
                    const auto* card=cache.card("retail:"+std::to_string(10001+draw(290)).substr(1));
                    REQUIRE(card);
                    const unsigned flags=draw(4);
                    const bool spent=side==0 && draw(9)==1;
                    state.players[1-side].field.push_back({card->id,card->guardian_primary,
                        spent,bool(flags&2),bool(flags&1)});
                }
            }
            state.players[0].life_points=7800;
            sample(state,2,index,teana);
            if (index<144) {
                for (unsigned cpu=1;cpu<=39;++cpu) {
                    state.players[0].life_points=7800;
                    sample(state,cpu,index,roster);
                    state.players[0].life_points=1;
                    sample(state,cpu,index,one);
                    state.players[0].life_points=101;
                    sample(state,cpu,index,low);
                }
            }
        }
        // Change the strongest or weakest working slot without
        // changing the printed values used in the final comparison.
        for (int life : {1,2199,2200,2201,2499,2500,2501,2700,2701,7800}) {
            for (int test=0;test<5;++test) {
                MatchState state;
                state.players[0].life_points=life;
                for (int id : {1,3,9,2}) {
                    const auto* card=cache.card("retail:"+std::to_string(10000+id).substr(1));
                    REQUIRE(card);
                    state.players[id==1 || id==3].field.push_back({card->id,card->guardian_primary});
                }
                if (test==1) state.players[1].field[0].equipment=-2000;
                if (test==2) state.players[0].field[0].equipment=500;
                if (test==3) state.players[1].field[1].equipment=2000;
                if (test==4) state.players[0].field[1].equipment=-500;
                for (unsigned cpu : {2U,8U,39U}) sample(state,cpu,0,cutoffs);
            }
        }
        REQUIRE(detail::sha256(cutoffs)=="9fee6f1b343bea9f906702b7d3bb635123db484d2e0ca519fa72877a458161be");
        REQUIRE(detail::sha256(one)=="7380b2792158d42f56a03817083ebbc69874c46fde746c5a40f0b8a97d1e09f5");
        REQUIRE(detail::sha256(low)=="7edb61e567cedf4c357b55531d1670fa5016086d3ee9bd06333f553433029d89");
        REQUIRE(detail::sha256(teana)=="524ac31d9ed74311a9e7c3045716e5c177a52ada9ce8ee15e6654f0afcc77290");
        REQUIRE(detail::sha256(roster)=="adaf6dff09542eb6f8e00091c84fd7f01d96ae843cebcc7f17e5ef4626a3e23f");
    }
    for (int observed : {-2,34,42,-83,-88,89,-121,-156,-170,-255,273,-274,-277,-369,-416,-449,161,8,9,558,-475,
                         7,6,-58,3,4,5,10,11,12,13,14,15,29,50,-101,103,107,108,130,135,145,-154,
                         -157,159,-172,-176,185,187,191,203,208,-210,211,212,-214,221,227,231,-242,254,262,264,273,296,381,-417}) {
        const auto number = std::to_string(10000+std::abs(observed)).substr(1);
        MatchConfig config;
        config.ruleset_id="retail:native-free-duel-rules";
        config.starting_decks[0].assign(40,"retail:0475");
        config.starting_decks[1].assign(40,"retail:"+number);
        RetailFreeDuelSession session;
        session.opponent_id="retail:duelist:02";
        session.match = create_match(cache.content(),config).value;
        REQUIRE(session.match);
        auto& match=*session.match;
        REQUIRE(match.apply_action(match.legal_actions().front()).accepted);
        REQUIRE(match.apply_action({ActionType::EndTurn,0}).accepted);
        const auto summon=choose_retail_deterministic_action(cache,session,1);
        REQUIRE(summon.type==ActionType::Play && summon.face_down);
        REQUIRE(match.apply_action(summon).accepted);
        const auto act=choose_retail_deterministic_action(cache,session,1);
        if ((act.type==ActionType::Attack)!=(observed>0)) std::cerr << "CPU position #" << number << '\n';
        REQUIRE(act.type==(observed>0 ? ActionType::Attack : ActionType::ChangePosition));
    }
    // Compare the complete decision and swap, including the rival's
    // hand selectors. Starting seeds address the measured RNG after both
    // 320-draw shuffles. Empty, exposed and hidden opposing rows.
    {
        std::string observed;
        const auto put=[&](unsigned n) {
            observed+=static_cast<char>(n&255);
            observed+=static_cast<char>(n>>8);
        };
        const std::vector<std::vector<unsigned>> hands{
            {337,337,337,337,337,1},{337,337,337,337,337,686},
            {475,475,475,475,475,1},{3,4},{475,475,475,475,475,3,4},
            {337,475,686},{337,1,686},{475,475,475,475,475,686},{337,686,475,475,475,1}};
        for (auto seed:{0xf3c22d74U,0x9497d942U,0x251b8U})
            for (unsigned side:{0U,1U,2U}) for (const auto& hand:hands) {
                MatchConfig config;
                config.ruleset_id="retail:native-free-duel-rules";
                // Built by hand with twenty cards per deck. The computer casts these
                // answers only with 32 cards or fewer left to draw, and here it
                // would have 35: see retail_special for the count.
                config.rules=1;
                config.seed=seed;
                for (auto& deck:config.starting_decks) deck.assign(40,"retail:0475");
                std::vector<unsigned> order(40);
                for (unsigned i=0;i<40;++i) order[i]=i;
                auto first=order;
                PsxRng rng(seed);
                rng.shuffle_fm_40(first);
                rng.shuffle_fm_40(order);
                for (unsigned i=0;i<hand.size();++i)
                    config.starting_decks[1][order[i]]=cache.cards().at(hand[i]-1).id;
                auto opening=create_match(cache.content(),config);
                REQUIRE(opening);
                auto& m=*opening.value;
                auto log=begin_replay(cache.content(),m);
                if (side) REQUIRE(apply_and_record(m,{ActionType::Play,0,0,-1,GuardianStar::None,side==2},log).accepted);
                REQUIRE(apply_and_record(m,{ActionType::EndTurn,0},log).accepted);
                for (unsigned cpu=1;cpu<=39;++cpu) {
                    RetailFreeDuelSession session;
                    session.match=m;
                    session.opponent_id=cache.opponents()[cpu-1].id;
                    const auto move=choose_retail_deterministic_action(cache,session,1);
                    auto replay=log;
                    const auto step=apply_and_record(*session.match,move,replay);
                    REQUIRE(step.accepted && !step.events.empty());
                    const auto& player=session.match->state().players[1];
                    const bool cast=move.type==ActionType::Cast || move.type==ActionType::StockCast;
                    const bool pair=move.type==ActionType::Chain || move.type==ActionType::StockChain;
                    put(cast ? 0 : player.field.empty() ? 6 : 1);
                    put(!cast);
                    int selectors=pair ? step.events.front().value :
                        move.type==ActionType::StockSet || move.type==ActionType::StockMagic ||
                        move.type==ActionType::StockCast ? 1 : move.source_index+1;
                    put(10+(pair ? selectors/10 : selectors));
                    put(pair ? 10+selectors%10 : 0);
                    for (int j=0;j<3;++j) put(0);
                    for (unsigned j=0;j<20;++j) put(cache.card(player.deck[j])->retail_id);
                    if (pair || cast || move.type==ActionType::StockMagic) {
                        const auto decoded=deserialize_replay(serialize_replay(replay));
                        REQUIRE(decoded && verify_replay(cache.content(),*decoded.value).final_state==session.match->state());
                    }
                }
            }
        REQUIRE(observed.size()==3159*54);
        REQUIRE(detail::sha256(observed)=="19a357bd1543c46e1ce61deb2e1da4ab8fcdeb2338b9b767e92e50ac1182354b");
    }
    // Second CPU turn. Check the full defensive instruction, including
    // which stock card was swapped with the first card in the hand.
    {
        std::string observed;
        const auto put=[&](unsigned n) {
            observed+=static_cast<char>(n&255);
            observed+=static_cast<char>(n>>8);
        };
        const std::vector<std::array<int,3>> threats{
            {1,0,329},{3,0,329},{2,0,329},{7,0,329},{10,0,329},{9,0,656},
            {12,0,653},{30,0,656},{124,0,660},{49,0,662},{454,0,663},{60,0,664},
            {-1,0,329},{2,701,329},{701,1,653},{-1,701,329},{1,-701,329},{1,701,329}};
        int casts=0,sets=0,swaps=0;
        for (const auto& [a,b,spell]:threats) {
            const std::vector<std::vector<int>> hands{
                {spell,349},{337,661},{661,669},{337,41},{337,2},{348,686,685},
                {348,690},{336,475},{475,475,475,475,475,spell,337},{475,475,475,475,475,337,1}};
            for (const auto& hand:hands) {
                MatchConfig config;
                config.ruleset_id="retail:native-free-duel-rules";
                config.rules=1; // Built by hand, like the table above.
                config.seed=3690889832U; // After shuffles and turn offset: state 1.
                const auto id=[&](int n){return cache.cards().at(static_cast<unsigned>((n<0 ? -n : n)-1)).id;};
                for (auto& deck:config.starting_decks) deck.assign(40,id(475));
                std::vector<unsigned> order(40);
                for (unsigned i=0;i<40;++i) order[i]=i;
                auto first=order;
                PsxRng rng(config.seed);
                rng.shuffle_fm_40(first);
                rng.shuffle_fm_40(order);
                config.starting_decks[0][first[0]]=id(a);
                if (b) config.starting_decks[0][first[1]]=id(b);
                config.starting_decks[1][order[0]]=id(9);
                for (unsigned i=0;i<hand.size();++i) config.starting_decks[1][order[i+1]]=id(hand[i]);
                auto opened=create_match(cache.content(),config);
                REQUIRE(opened);
                auto& m=*opened.value;
                auto log=begin_replay(cache.content(),m);
                REQUIRE(apply_and_record(m,{ActionType::Play,0,0,-1,GuardianStar::None,a<0},log).accepted);
                REQUIRE(apply_and_record(m,{ActionType::EndTurn,0},log).accepted);
                REQUIRE(apply_and_record(m,{ActionType::Play,1,0},log).accepted);
                REQUIRE(apply_and_record(m,{ActionType::EndTurn,1},log).accepted);
                if (b) REQUIRE(apply_and_record(m,{ActionType::Play,0,0,-1,GuardianStar::None,b<0},log).accepted);
                REQUIRE(apply_and_record(m,{ActionType::EndTurn,0},log).accepted);
                for (const auto& cpu:cache.opponents()) {
                    RetailFreeDuelSession session;
                    session.match=m;
                    session.opponent_id=cpu.id;
                    const auto move=choose_retail_deterministic_action(cache,session,1);
                    auto replay=log;
                    REQUIRE(apply_and_record(*session.match,move,replay).accepted);
                    const auto& player=session.match->state().players[1];
                    const bool cast=move.type==ActionType::Cast || move.type==ActionType::StockCast;
                    const bool set=move.type==ActionType::SetMagic || move.type==ActionType::StockMagic;
                    const bool fusion=move.type==ActionType::FieldChain;
                    const bool swap=player.deck!=m.state().players[1].deck;
                    casts+=cast;
                    sets+=set;
                    swaps+=swap;
                    REQUIRE(cast || set || fusion || move.type==ActionType::Play || move.type==ActionType::StockChain);
                    REQUIRE(player.hand.size()==4);
                    put(cast ? 0 : set ? 6 : fusion ? 1 : 2);
                    put(!cast && !fusion);
                    // A FieldChain selector starts at 1; hand indices start at 0.
                    const int index=swap ? 0 : move.source_index-(fusion ? 1 : 0);
                    REQUIRE(index>=0 && index<5);
                    put(11U+static_cast<unsigned>(index));
                    for (int j=0;j<4;++j) put(0);
                    for (unsigned j=1;j<=20;++j) put(cache.card(player.deck[j])->retail_id);
                    if (swap && cpu.retail_id==8) {
                        const auto wire=deserialize_replay(serialize_replay(replay));
                        REQUIRE(wire && verify_replay(cache.content(),*wire.value).final_state==session.match->state());
                    }
                }
            }
        }
        REQUIRE(casts==3450 && sets==1426 && swaps==1169);
        REQUIRE(detail::sha256(observed)=="cb09b1735a195607f9a6b1810118ab97fb1669c64070ba2b48c0c8aced717bd8");
    }
    // WA 24c / 10e0 with both rows occupied. Each side has two
    // (monster, equip) pairs. Negative = hidden, zero = no card.
    // Make each modifier with a legal hand chain before querying the AI.
    {
        const std::vector<std::array<int,8>> boards{
            {3,657,12,0,9,0,0,0},
            {12,0,3,657,9,0,0,0},
            {3,668,12,0,9,0,0,0},
            {3,668,26,0,9,0,0,0},
            {26,0,3,668,9,0,0,0},
            {3,657,-12,0,9,0,0,0},
            {-12,0,3,657,9,0,0,0},
            {-2,0,9,657,9,0,0,0},
            {9,657,-2,0,7,0,0,0},
            {3,668,0,0,7,0,0,0},
            {7,657,0,0,12,0,0,0},
            {7,0,0,0,9,657,7,0},
            {7,0,0,0,7,0,9,657},
            {7,0,0,0,9,657,10,0},
            {7,0,0,0,10,0,9,657},
            {12,0,0,0,7,657,2,0},
            {12,0,0,0,2,0,7,657},
            {10,668,0,0,9,657,2,0},
            {10,668,0,0,2,0,9,657},
            {7,657,12,0,3,657,12,0}};
        const std::vector<std::vector<int>> hands{
            {337,475},{337,7},{337,10},{337,26},{337,12},{661,337},{348,685},{348,690},{336,475},{475,475,475,475,475,337,7}};
        std::string observed;
        const auto put=[&](unsigned n) {
            observed+=static_cast<char>(n&255);
            observed+=static_cast<char>(n>>8);
        };
        for (const auto& board:boards) for (const auto& hand:hands) {
            MatchConfig config;
            config.ruleset_id="retail:native-free-duel-rules";
            config.rules=1; // Built by hand, like the tables above.
            config.seed=1455329675U; // Third opponent turn, decision RNG = 1.
            const auto id=[&](int n){return cache.cards().at(static_cast<unsigned>((n<0 ? -n : n)-1)).id;};
            unsigned offset[2]{};
            PsxRng rng(config.seed);
            for (unsigned side=0;side<2;++side) {
                auto& deck=config.starting_decks[side];
                deck.assign(40,id(475));
                std::vector<unsigned> order(40);
                for (unsigned i=0;i<40;++i) order[i]=i;
                rng.shuffle_fm_40(order);
                for (unsigned i=0;i<4;++i)
                    if (const int n=board[side*4+i]) deck[order[offset[side]++]]=id(n);
                if (side) for (unsigned i=0;i<hand.size();++i) deck[order[i+offset[side]]]=id(hand[i]);
            }
            auto opened=create_match(cache.content(),config);
            REQUIRE(opened);
            auto& m=*opened.value;
            auto log=begin_replay(cache.content(),m);
            for (unsigned turn=0;turn<5;++turn) {
                const auto side=static_cast<std::uint8_t>(turn%2);
                const unsigned i=4*side+2*(turn/2);
                if (turn<4 && board[i]) {
                    const int equip=board[i+1];
                    const auto play=equip ? Action{ActionType::Chain,side,12} :
                        Action{ActionType::Play,side,0,-1,GuardianStar::None,board[i]<0};
                    REQUIRE(apply_and_record(m,play,log).accepted);
                    const auto& slot=m.state().players[side].field.back();
                    REQUIRE(slot.card_id==id(board[i]) && slot.equipment==(equip==657 ? 1000 : equip ? 500 : 0));
                }
                REQUIRE(apply_and_record(m,{ActionType::EndTurn,side},log).accepted);
            }
            REQUIRE(m.state().players[1].draw_index==offset[1]+5);
            for (const auto& cpu:cache.opponents()) {
                RetailFreeDuelSession session;
                session.match=m;
                session.opponent_id=cpu.id;
                const auto move=choose_retail_deterministic_action(cache,session,1);
                auto replay=log;
                REQUIRE(apply_and_record(*session.match,move,replay).accepted);
                const auto& player=session.match->state().players[1];
                const bool cast=move.type==ActionType::Cast || move.type==ActionType::StockCast;
                const bool set=move.type==ActionType::SetMagic || move.type==ActionType::StockMagic;
                const bool fusion=move.type==ActionType::FieldChain || (move.type==ActionType::StockChain && move.target_index>=0);
                const bool swap=player.deck!=m.state().players[1].deck;
                REQUIRE(cast || set || fusion || move.type==ActionType::Play || move.type==ActionType::StockChain);
                REQUIRE(player.hand.size()==4);
                const int dest=fusion ? move.target_index+1 : static_cast<int>(m.state().players[1].field.size())+1;
                put(cast ? 0U : set ? 6U : static_cast<unsigned>(dest));
                put(!cast && !fusion);
                if (fusion) {
                    const auto wire=deserialize_replay(serialize_replay(replay));
                    REQUIRE(wire && verify_replay(cache.content(),*wire.value).final_state==session.match->state());
                }
                const int index=swap ? 0 : move.source_index-(fusion ? 1 : 0);
                REQUIRE(index>=0 && index<5);
                put(11U+static_cast<unsigned>(index));
                for (int j=0;j<4;++j) put(0);
                for (unsigned j=offset[1];j<offset[1]+20;++j) put(cache.card(player.deck[j])->retail_id);
            }
        }
        REQUIRE(observed.size()==7800*54);
        REQUIRE(detail::sha256(observed)=="e6c89637614f2450983cc01ad1c61ece7602ce319c5efc334af169af09452d41");
    }
    // Opening window measured by moving #001 behind a hand of #475s
    // one position at a time. The deck prefix stays in shuffled order.
    constexpr int windows[]{5,5,5,5,5,5,10,20,8,8,10,12,12,14,16,16,16,12,10,10,
                            14,16,14,16,14,16,14,16,14,16,16,18,20,20,20,20,20,20,15};
    for (int cpu=1; cpu<=39; ++cpu) {
        const auto window = windows[cpu-1];
        REQUIRE(cache.strategy()->profiles[cpu-1].opening_window==window);
        for (int pos=5;pos<=20;++pos) {
            MatchConfig config;
            config.ruleset_id="retail:native-free-duel-rules";
            for (auto& deck : config.starting_decks) deck.assign(40,"retail:0475");
            std::vector<int> order;
            for (int i=0;i<40;++i) order.push_back(i);
            auto first=order;
            PsxRng rng(config.seed);
            rng.shuffle_fm_40(first);
            rng.shuffle_fm_40(order);
            config.starting_decks[1][order[pos]]="retail:0001";
            RetailFreeDuelSession session;
            session.opponent_id="retail:duelist:"+std::to_string(cpu+100).substr(1);
            session.match=create_match(cache.content(),config).value;
            auto& match=*session.match;
            auto log=begin_replay(cache.content(),match);
            REQUIRE(!match.apply_action({ActionType::StockSet,0,5}).accepted);
            REQUIRE(apply_and_record(match,{ActionType::Play,0,0},log).accepted);
            REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},log).accepted);
            const auto move=choose_retail_deterministic_action(cache,session,1);
            const bool exchange = pos<window;
            REQUIRE(move.type==(exchange ? ActionType::StockSet : ActionType::Play));
            REQUIRE(move.source_index==(exchange ? pos : 0));
            const auto before=match.state_hash();
            for (int n : {-1,0,4,20,40}) REQUIRE(!match.apply_action({ActionType::StockSet,1,n}).accepted);
            REQUIRE(match.state_hash()==before);
            REQUIRE(apply_and_record(match,move,log).accepted);
            const auto& player=match.state().players[1];
            REQUIRE(player.hand.size()==4 && player.draw_index==5 && player.field[0].face_down);
            REQUIRE(player.field[0].card_id==(exchange ? "retail:0001" : "retail:0475"));
            REQUIRE(player.deck[0]==player.field[0].card_id);
            REQUIRE(player.deck[pos]==(exchange ? "retail:0475" : "retail:0001"));
            REQUIRE(!match.apply_action(move).accepted);
            const auto replay=deserialize_replay(serialize_replay(log));
            REQUIRE(replay && verify_replay(cache.content(),*replay.value).final_state==match.state());
        }
    }
    // Cross-check varied hand orders and ATK/DEF ties. Reference digest
    // from 30 x 39 private snapshots: u16 selected ID, u16 first deck
    // entry after exchange (little endian). No extracted tables in test.
    {
        std::vector<std::string> pool;
        for (const auto& card : cache.cards()) {
            if (card.retail_id<625 && card.attack>=200 && card.defense>=100) pool.push_back(card.id);
        }
        REQUIRE(pool.size()==568);
        std::uint32_t sequence=716739;
        std::string observed;
        int exchanges=0;
        const auto append = [&](unsigned id) {
            observed.push_back(static_cast<char>(id&255));
            observed.push_back(static_cast<char>(id>>8));
        };
        for (int run=0;run<30;++run) {
            MatchConfig config;
            config.ruleset_id="retail:native-free-duel-rules";
            for (auto& deck : config.starting_decks) deck.assign(40,"retail:0475");
            std::vector<int> order;
            for (int i=0;i<40;++i) order.push_back(i);
            auto first=order;
            PsxRng rng(config.seed);
            rng.shuffle_fm_40(first);
            rng.shuffle_fm_40(order);
            for (int i=0;i<20;++i) {
                sequence=sequence*1103515245U+12345U;
                config.starting_decks[1][order[i]]=pool[(sequence>>16)%pool.size()];
            }
            auto before=create_match(cache.content(),config);
            // USA opening captures: a face-up #475 in the opposing row.
            REQUIRE(before && before.value->apply_action({ActionType::Play,0,0}).accepted);
            REQUIRE(before.value->apply_action({ActionType::EndTurn,0}).accepted);
            for (int cpu=1; cpu<=39; ++cpu) {
                RetailFreeDuelSession session;
                session.opponent_id="retail:duelist:"+std::to_string(cpu+100).substr(1);
                session.match=before.value;
                auto move=choose_retail_deterministic_action(cache,session,1);
                if (move.type==ActionType::StockSet) ++exchanges;
                REQUIRE(session.match->apply_action(move).accepted);
                const auto& player=session.match->state().players[1];
                REQUIRE(player.field.size()==1);
                append(cache.card(player.field[0].card_id)->retail_id);
                append(cache.card(player.deck[0])->retail_id);
            }
        }
        REQUIRE(exchanges==446);
        REQUIRE(detail::sha256(observed)=="e190d37d10e3eb4b4a3e8f9b2c8a11ce49cb3c0b679ae799c2b25d3233b5371d");
    }
    // Second turn: 30 arrangements x 39 profiles. The original has
    // #009 on its field, facing a hidden defending #558. Serialize the
    // changed window (five hand sources and 15 undealt cards) as LE16.
    {
        std::vector<std::string> pool;
        for (const auto& card : cache.cards())
            if (card.retail_id<625 && card.attack>=200 && card.defense>=100) pool.push_back(card.id);
        std::uint32_t sequence=716739;
        std::string observed;
        int exchanges=0;
        for (int run=0;run<30;++run) {
            MatchConfig config;
            config.ruleset_id="retail:native-free-duel-rules";
            config.seed=413208903U;
            config.starting_decks[0].assign(40,"retail:0558");
            auto& deck=config.starting_decks[1];
            deck.assign(40,"retail:0475");
            std::vector<int> order;
            for (int i=0;i<40;++i) order.push_back(i);
            auto first=order;
            PsxRng rng(config.seed);
            rng.shuffle_fm_40(first);
            rng.shuffle_fm_40(order);
            deck[order[0]]="retail:0009";
            for (int i=1;i<=20;++i) {
                sequence=sequence*1103515245U+12345U;
                deck[order[i]]=pool[(sequence>>16)%pool.size()];
            }
            auto before=create_match(cache.content(),config);
            REQUIRE(before);
            auto& match=*before.value;
            auto log=begin_replay(cache.content(),match);
            REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},log).accepted);
            REQUIRE(apply_and_record(match,match.legal_actions().front(),log).accepted);
            REQUIRE(apply_and_record(match,{ActionType::EndTurn,1},log).accepted);
            auto set=match.legal_actions().front();
            set.face_down=true;
            REQUIRE(apply_and_record(match,set,log).accepted);
            REQUIRE(apply_and_record(match,{ActionType::ChangePosition,0,0},log).accepted);
            REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},log).accepted);
            const auto hash=match.state_hash();
            for (int bad : {-1,0,1,5,21,32,198,2147483647}) {
                REQUIRE(!match.apply_action({ActionType::StockChain,1,bad,-1,GuardianStar::Sun}).accepted);
                REQUIRE(match.state_hash()==hash);
            }
            for (int cpu=1;cpu<=39;++cpu) {
                RetailFreeDuelSession session;
                session.opponent_id="retail:duelist:"+std::to_string(cpu+100).substr(1);
                session.match=before.value;
                const auto move=choose_retail_deterministic_action(cache,session,1);
                auto replay=log;
                REQUIRE(apply_and_record(*session.match,move,replay).accepted);
                const auto& player=session.match->state().players[1];
                REQUIRE(player.draw_index==6);
                if (move.type==ActionType::StockChain) {
                    ++exchanges;
                    const auto wire=deserialize_replay(serialize_replay(replay));
                    REQUIRE(wire && verify_replay(cache.content(),*wire.value).final_state==session.match->state());
                }
                for (int i=1;i<=20;++i) {
                    const auto id=cache.card(player.deck[i])->retail_id;
                    observed.push_back(static_cast<char>(id&255));
                    observed.push_back(static_cast<char>(id>>8));
                }
            }
        }
        REQUIRE(exchanges==599);
        REQUIRE(detail::sha256(observed)=="aeeee4fbb72d5a6b329a3e514596cf1ba92b1597d493cd8f72936175e0000c7c");
    }
    // Full row: one weak slot among four #001s. Compare the original
    // destination, set flag, five material selectors and 20-card window
    // (LE16) before presentation begins. Forced deals, no retail assets.
    {
        std::string observed;
        const auto put=[&](unsigned n) {
            observed.push_back(static_cast<char>(n&255));
            observed.push_back(static_cast<char>(n>>8));
        };
        int exchanges=0;
        for (int weak=0;weak<5;++weak) for (const auto* id : {"retail:0001","retail:0475","retail:0009","retail:0161"}) {
            const bool fusion=std::string_view(id)=="retail:0161";
            for (int pos : {0,4,5,10,14,19}) {
                if (fusion && pos!=0) continue;
                MatchConfig config;
                config.ruleset_id="retail:native-free-duel-rules";
                config.starting_decks[0].assign(40,"retail:0558");
                if (pos==4) config.rules=2; // Older duels keep the card face down.
                auto& deck=config.starting_decks[1];
                deck.assign(40,fusion ? id : "retail:0475");
                std::vector<int> order;
                for (int i=0;i<40;++i) order.push_back(i);
                auto first=order;
                PsxRng rng(config.seed);
                rng.shuffle_fm_40(first);
                rng.shuffle_fm_40(order);
                for (int i=0;i<5;++i) deck[order[i]]=i==weak ? "retail:0009" : "retail:0001";
                deck[order[5+pos]]=id;
                auto before=create_match(cache.content(),config);
                REQUIRE(before);
                auto& match=*before.value;
                auto log=begin_replay(cache.content(),match);
                for (int i=0;i<5;++i) {
                    REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},log).accepted);
                    REQUIRE(!match.apply_action({ActionType::CpuReplace,1,1,0,GuardianStar::Sun}).accepted);
                    REQUIRE(apply_and_record(match,match.legal_actions().front(),log).accepted);
                    REQUIRE(apply_and_record(match,{ActionType::EndTurn,1},log).accepted);
                }
                auto set=match.legal_actions().front();
                set.face_down=true;
                REQUIRE(apply_and_record(match,set,log).accepted);
                REQUIRE(apply_and_record(match,{ActionType::ChangePosition,0,0},log).accepted);
                REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},log).accepted);
                const auto hash=match.state_hash();
                for (int bad : {-1,0,21,33}) {
                    REQUIRE(!match.apply_action({ActionType::CpuReplace,1,bad,weak,GuardianStar::Sun}).accepted);
                    REQUIRE(match.state_hash()==hash);
                }
                for (int cpu=1;cpu<=(fusion?1:39);++cpu) {
                    RetailFreeDuelSession s;
                    s.opponent_id="retail:duelist:"+std::to_string(cpu+100).substr(1);
                    s.match=match;
                    auto replay=log;
                    const auto move=choose_retail_deterministic_action(cache,s,1);
                    REQUIRE(move.type==ActionType::CpuReplace && move.target_index==weak);
                    auto result=apply_and_record(*s.match,move,replay);
                    REQUIRE(result.accepted && result.events.front().fusions==int(fusion));
                    const auto& ai=s.match->state().players[1];
                    REQUIRE(ai.hand.size()==4 && ai.draw_index==10 && ai.field.size()==5);
                    REQUIRE(result.events.front().set_replacement!=fusion);
                    REQUIRE(ai.field[weak].face_down==(!fusion && config.rules<3));
                    if (fusion) REQUIRE(ai.field[weak].card_id=="retail:0030");
                    if (cpu==1 || cpu==38) {
                        auto decoded=deserialize_replay(serialize_replay(replay));
                        REQUIRE(decoded && verify_replay(cache.content(),*decoded.value).final_state==s.match->state());
                    }
                    if (fusion) continue;
                    if (move.source_index>5) ++exchanges;
                    put(move.target_index+1);
                    put(result.events.front().set_replacement);
                    put(move.source_index>5 ? 11 : 10+move.source_index);
                    for (int i=0;i<4;++i) put(0);
                    for (int i=5;i<25;++i) put(cache.card(ai.deck[i])->retail_id);
                }
            }
        }
        REQUIRE(exchanges==850);
        REQUIRE(detail::sha256(observed)=="de3809ccf2bd1f60ce04a40107f0e16aadddd5d0ede0eb0ffb5f579c6420952a");
    }
    // Five controlled decisions with no space to place a hand fusion.
    // The same deal spoils four plans and completes the fifth.
    {
        MatchConfig config;
        config.ruleset_id="retail:native-free-duel-rules";
        config.seed=1;
        config.starting_decks[0].assign(40,"retail:0558");
        auto& deck=config.starting_decks[1];
        deck.assign(40,"retail:0475");
        std::vector<int> order;
        for (int k=0;k<40;++k) order.push_back(k);
        auto first=order;
        PsxRng rng(config.seed);
        rng.shuffle_fm_40(first);
        rng.shuffle_fm_40(order);
        const int cards[]={511,547,564,488,365,221,621,224,482,596,92,574,29,165,31,395,155,272,378,73,355,205,459,420,571};
        for (int k=0;k<25;++k) deck[order[k]]="retail:"+std::to_string(10000+cards[k]).substr(1);
        auto before=create_match(cache.content(),config);
        REQUIRE(before);
        auto& match=*before.value;
        auto log=begin_replay(cache.content(),match);
        for (int k=0;k<5;++k) {
            REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},log).accepted);
            REQUIRE(apply_and_record(match,match.legal_actions().front(),log).accepted);
            REQUIRE(apply_and_record(match,{ActionType::EndTurn,1},log).accepted);
        }
        auto set=match.legal_actions().front();
        set.face_down=true;
        REQUIRE(apply_and_record(match,set,log).accepted);
        REQUIRE(apply_and_record(match,{ActionType::ChangePosition,0,0},log).accepted);
        REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},log).accepted);
        for (int cpu : {16,22,28,31,34}) {
            RetailFreeDuelSession s;
            s.opponent_id="retail:duelist:"+std::to_string(cpu);
            s.match=match;
            auto replay=log;
            auto move=choose_retail_deterministic_action(cache,s,1);
            const bool spoiled=cpu!=34;
            REQUIRE(move.type==ActionType::CpuReplaceChain && move.target_index==1);
            REQUIRE(move.source_index==(spoiled ? (10*32+16)*32+13 : 15*32+18));
            for (int bad : {-1,0,1,32,33,53,1024}) {
                auto invalid=move;
                invalid.source_index=bad;
                REQUIRE(!s.match->apply_action(invalid).accepted);
                REQUIRE(match.state_hash()==s.match->state_hash());
            }
            const auto result=apply_and_record(*s.match,move,replay);
            REQUIRE(result.accepted && result.events.front().fusions==(spoiled ? 1 : 2));
            REQUIRE(result.events.front().set_replacement==spoiled);
            const auto& ai=s.match->state().players[1];
            REQUIRE(ai.field.size()==5 && !ai.field[1].face_down);
            REQUIRE(ai.field[1].card_id==(spoiled ? "retail:0272" : "retail:0613"));
            REQUIRE(ai.hand.size()==(spoiled ? 2 : 3) && ai.draw_index==10);
            auto expected=match.state().players[1].deck;
            std::swap(expected[5],expected[spoiled ? 14 : 19]);
            std::swap(expected[6],expected[spoiled ? 20 : 22]);
            if (spoiled) std::swap(expected[7],expected[17]);
            REQUIRE(ai.deck==expected);
            const auto decoded=deserialize_replay(serialize_replay(replay));
            REQUIRE(decoded && verify_replay(cache.content(),*decoded.value).final_state==s.match->state());
        }
    }
    // Independent reference sweep, random full fields and stock windows.
    // Digest covers the destination, hand-plan flag, five post-exchange
    // selectors (11..15) and twenty deck IDs per case, little endian u16.
    {
        PsxRng deals(137);
        std::vector<std::string> pool;
        for (const auto& card:cache.cards()) if (card.level) pool.push_back(card.id);
        REQUIRE(pool.size()==621);
        std::string observed;
        const auto put=[&](unsigned v) {
            observed.push_back(static_cast<char>(v&255));
            observed.push_back(static_cast<char>(v>>8));
        };
        int exchanges=0,forced=0;
        for (int deal=0;deal<60;++deal) {
            MatchConfig config;
            config.ruleset_id="retail:native-free-duel-rules";
            config.seed=1; // Turn 12, roll 28, first branch in every profile.
            config.starting_decks[0].assign(40,"retail:0558");
            auto& deck=config.starting_decks[1];
            deck.assign(40,"retail:0475");
            std::vector<int> order;
            for (int k=0;k<40;++k) order.push_back(k);
            auto first=order;
            PsxRng rng(config.seed);
            rng.shuffle_fm_40(first);
            rng.shuffle_fm_40(order);
            for (int k=0;k<25;++k) deck[order[k]]=pool[deals.rand15()%pool.size()];
            auto before=create_match(cache.content(),config);
            REQUIRE(before);
            auto& match=*before.value;
            for (int k=0;k<5;++k) {
                REQUIRE(match.apply_action({ActionType::EndTurn,0}).accepted);
                REQUIRE(match.apply_action(match.legal_actions().front()).accepted);
                REQUIRE(match.apply_action({ActionType::EndTurn,1}).accepted);
            }
            auto set=match.legal_actions().front();
            set.face_down=true;
            REQUIRE(match.apply_action(set).accepted);
            REQUIRE(match.apply_action({ActionType::ChangePosition,0,0}).accepted);
            REQUIRE(match.apply_action({ActionType::EndTurn,0}).accepted);
            for (const auto& opponent:cache.opponents()) {
                RetailFreeDuelSession session;
                session.match=match;
                session.opponent_id=opponent.id;
                const auto move=choose_retail_deterministic_action(cache,session,1);
                REQUIRE(move.target_index>=0 && move.target_index<5);
                put(move.target_index+1);
                put(move.type==ActionType::CpuReplace || move.type==ActionType::CpuReplaceChain);
                if (move.type==ActionType::CpuReplaceChain) ++forced;
                const int base=move.type==ActionType::FieldChain ? 10 : 32;
                std::array<int,5> slots{};
                int used=0,n=0;
                for (int code=move.source_index;code>0;code/=base) {
                    const int pos=code%base;
                    REQUIRE(n<5 && pos>=1 && pos<=20);
                    slots[n++]=pos;
                    if (pos<=5) used|=1<<pos;
                }
                for (int k=n-1;k>=0;--k) {
                    int pos=slots[k];
                    if (pos>5) {
                        pos=1;
                        while (used&(1<<pos)) ++pos;
                        REQUIRE(pos<=5);
                        used|=1<<pos;
                    }
                    put(10+pos);
                }
                for (int k=n;k<5;++k) put(0);
                REQUIRE(session.match->apply_action(move).accepted);
                const auto& ai=session.match->state().players[1];
                if (ai.deck!=match.state().players[1].deck) ++exchanges;
                REQUIRE(ai.hand.size()==static_cast<std::size_t>(5-n));
                for (int k=5;k<25;++k) put(cache.card(ai.deck[k])->retail_id);
            }
        }
        REQUIRE(forced==70 && exchanges==1371);
        REQUIRE(detail::sha256(observed)=="9a4201333fd55b1192520416026178c1da0a0760e17c784751bb9f3d6059e33e");
    }
    // Second hand, roll 36. Control the top of the undealt deck as
    // well: some CPU profiles can exchange cards with the stock.
    for (int cpu=1;cpu<=39;++cpu) {
        MatchConfig config;
        config.ruleset_id="retail:native-free-duel-rules";
        config.seed=413208903U;
        std::vector<int> order;
        for (int i=0;i<40;++i) order.push_back(i);
        auto first=order;
        PsxRng rng(config.seed);
        rng.shuffle_fm_40(first);
        rng.shuffle_fm_40(order);
        config.starting_decks[0].assign(40,"retail:0558");
        config.starting_decks[1].assign(40,"retail:0475");
        const std::vector<std::string> start{"retail:0009","retail:0558","retail:0161","retail:0174","retail:0009"};
        for (std::size_t j=0;j<start.size();++j) config.starting_decks[1][order[j]]=start[j];
        RetailFreeDuelSession session;
        session.opponent_id="retail:duelist:"+std::to_string(cpu+100).substr(1);
        session.match=create_match(cache.content(),config).value;
        REQUIRE(session.match);
        auto& match=*session.match;
        auto replay=begin_replay(cache.content(),match);
        REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},replay).accepted);
        REQUIRE(apply_and_record(match,match.legal_actions().front(),replay).accepted);
        REQUIRE(apply_and_record(match,{ActionType::EndTurn,1},replay).accepted);
        auto set=match.legal_actions().front();
        set.face_down=true;
        REQUIRE(apply_and_record(match,set,replay).accepted);
        REQUIRE(apply_and_record(match,{ActionType::ChangePosition,0,0},replay).accepted);
        REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},replay).accepted);
        const auto act=choose_retail_deterministic_action(cache,session,1);
        int expected = 32;
        for (int id : {4,11,13,14,15,23,24,26,27,33,36,37}) if (cpu==id) expected=1;
        if (cpu==1 || cpu==18) expected=3;
        if (act.source_index!=expected) std::cerr << "CPU " << cpu << ": " << retail_action_id(act) << '\n';
        REQUIRE(act.source_index==expected && act.type==(expected==1 ? ActionType::Play : ActionType::FieldChain));
        REQUIRE(apply_and_record(match,act,replay).accepted);
        REQUIRE(match.state().players[1].field.size()==(expected==1 ? 2 : 1));
        auto wire=deserialize_replay(serialize_replay(replay));
        REQUIRE(wire && verify_replay(cache.content(),*wire.value).final_state==match.state());
    }
    // Teana's first summon against a visible Sinister Serpent. Isolate
    // selection from shuffle by using two cards in a balanced deck.
    for (const auto* id : {"retail:0002","retail:0161","retail:0008"}) {
        MatchConfig config;
        config.ruleset_id = "retail:native-free-duel-rules";
        config.starting_decks[0].assign(40,"retail:0475");
        config.starting_decks[1].assign(40,id);
        if (std::string_view(id)!="retail:0008") {
            for (int i=0;i<40;i+=2) config.starting_decks[1][i]="retail:0174";
        }
        RetailFreeDuelSession session;
        session.opponent_id = "retail:duelist:02";
        session.match = create_match(cache.content(),config).value;
        REQUIRE(session.match);
        auto& match = *session.match;
        REQUIRE(match.apply_action(match.legal_actions().front()).accepted);
        REQUIRE(match.apply_action({ActionType::EndTurn,0}).accepted);
        const auto play = choose_retail_deterministic_action(cache,session,1);
        REQUIRE(play.type==ActionType::Play && play.face_down);
        REQUIRE(match.apply_action(play).accepted);
        REQUIRE(match.state().players[1].field.front().card_id==id);
        const auto next = choose_retail_deterministic_action(cache,session,1);
        REQUIRE(next.type==(std::string_view(id)=="retail:0002" ? ActionType::ChangePosition : ActionType::Attack));
    }
    // All three outcomes against a set, defending Pot the Trick (400 DEF).
    for (const auto* id : {"retail:0475","retail:0558","retail:0009"}) {
        MatchConfig config;
        config.ruleset_id = "retail:native-free-duel-rules";
        config.starting_decks[0].assign(40,"retail:0558");
        config.starting_decks[1].assign(40,id);
        RetailFreeDuelSession session;
        session.match = create_match(cache.content(),config).value;
        REQUIRE(session.match);
        auto& match = *session.match;
        auto replay = begin_replay(cache.content(),match);
        auto play = match.legal_actions().front();
        play.face_down = true;
        REQUIRE(apply_and_record(match,play,replay).accepted);
        const auto rotate = parse_retail_action_id(session,"position:0");
        REQUIRE(rotate && !parse_retail_action_id(session,"position:1"));
        const auto before = match.state_hash();
        REQUIRE(apply_and_record(match,*rotate.value,replay).accepted);
        REQUIRE(match.state_hash()!=before);
        REQUIRE(match.state().players[0].field[0].face_down && match.state().players[0].field[0].defending);
        REQUIRE(!match.apply_action({ActionType::Attack,0,0,-1}).accepted);
        REQUIRE(apply_and_record(match,{ActionType::EndTurn,0},replay).accepted);
        REQUIRE(apply_and_record(match,match.legal_actions().front(),replay).accepted);
        REQUIRE(apply_and_record(match,{ActionType::Attack,1,0,0},replay).accepted);
        const auto& players = match.state().players;
        REQUIRE(players[0].life_points==8000 && players[1].field.size()==1);
        REQUIRE(players[1].life_points==(std::string_view(id)=="retail:0475" ? 7900 : 8000));
        REQUIRE(players[0].field.empty()==(std::string_view(id)=="retail:0009"));
        REQUIRE(players[0].field.empty() || !players[0].field[0].face_down);
        REQUIRE(!match.apply_action({ActionType::ChangePosition,1,0}).accepted);
        const auto wire = deserialize_replay(serialize_replay(replay));
        REQUIRE(wire && verify_replay(cache.content(),*wire.value).final_state==match.state());
    }
    // Isolate the observed attack/pass decision from deck generation.
    for (const auto hidden : {false,true}) {
        for (const auto* id : {"retail:0174","retail:0475","retail:0009"}) {
            MatchConfig config;
            config.ruleset_id = "retail:native-free-duel-rules";
            config.starting_decks[0].assign(40,id);
            config.starting_decks[1].assign(40,"retail:0009");
            RetailFreeDuelSession session;
            session.match = create_match(cache.content(),config).value;
            REQUIRE(session.match);
            auto& match = *session.match;
            auto log = begin_replay(cache.content(),match);
            auto play = match.legal_actions().front();
            play.face_down = hidden;
            REQUIRE(parse_retail_action_id(session,retail_action_id(play)).value==play);
            REQUIRE(apply_and_record(match,play,log).accepted);
            REQUIRE(match.state().players[0].field.front().face_down==hidden);
            auto wire = deserialize_replay(serialize_replay(log));
            REQUIRE(wire && verify_replay(cache.content(),*wire.value).final_state==match.state());
            REQUIRE(match.apply_action({ActionType::EndTurn,0}).accepted);
            const auto set_card = choose_retail_deterministic_action(cache,session,1);
            REQUIRE(set_card.type==ActionType::Play && set_card.face_down);
            REQUIRE(match.apply_action(set_card).accepted);
            REQUIRE(match.state().players[1].field.front().face_down);
            auto choice = choose_retail_deterministic_action(cache,session,1);
            const bool attack = hidden || std::string_view(id)=="retail:0475";
            REQUIRE(choice.type==(attack ? ActionType::Attack : ActionType::EndTurn));
            REQUIRE(match.apply_action(choice).accepted);
            if (!match.state().players[1].field.empty())
                REQUIRE(match.state().players[1].field.front().face_down==!attack);
            if (hidden && std::string_view(id)=="retail:0174") {
                REQUIRE(!match.state().players[0].field.front().face_down);
                REQUIRE(match.state().players[1].life_points==7600);
            }
        }
    }
    const auto route = make_story_campaign(cache);
    auto initial = create_campaign(cache,route,"TEST",424242);
    REQUIRE(initial);
    auto& p = *initial.value;
    {
        auto wallet=p;
        wallet.flags["star_chips"]=18;
        wallet.rewards.assign(4,"retail:0001");
        const auto before=serialize_campaign(wallet);
        for (auto bad:{"00000000","3227449","3227449x","89631139"}) {
            REQUIRE(!exchange_password(cache,wallet,bad));
            REQUIRE(serialize_campaign(wallet)==before);
        }
        REQUIRE(exchange_password(cache,wallet,"32274490"));
        REQUIRE(wallet.flags.at("star_chips")==8 && wallet.purchases.size()==1 && wallet.purchases[0]=="retail:0024");
        REQUIRE(wallet.revision==p.revision+1 && wallet.rewards.size()==4);
        auto decoded=deserialize_campaign(cache,route,serialize_campaign(wallet));
        REQUIRE(decoded && decoded.value->purchases==wallet.purchases);
        auto deck=wallet.starting_deck;
        deck[0]=wallet.purchases.front();
        REQUIRE(equip_campaign_deck(cache,wallet,deck));
        REQUIRE(deserialize_campaign(cache,route,serialize_campaign(wallet)));
        auto bad=wallet;
        bad.flags["star_chips"]=18;
        REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(bad)));
        wallet.rewards.assign(6,"retail:0001");
        wallet.flags["star_chips"]=20;
        REQUIRE(!exchange_password(cache,wallet,"32274490"));
        REQUIRE(exchange_password(cache,wallet,"08131171"));
        REQUIRE(wallet.flags.at("star_chips")==10 && wallet.purchases.back()=="retail:0475");
        wallet.purchases[0]=wallet.purchases.back();
        REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(wallet)));
    }
    {
        auto slot=p;
        REQUIRE(!start_rematch(cache,route,slot,"retail:duelist:01"));
        REQUIRE(start_rematch(cache,route,slot,"retail:duelist:39"));
        REQUIRE(slot.rematch->replay.starting_decks[0]==slot.rematch->replay.starting_decks[1]);
        REQUIRE(deserialize_campaign(cache,route,serialize_campaign(slot)));
        REQUIRE(!start_rematch(cache,route,slot,"retail:duelist:39"));
        REQUIRE(!equip_campaign_deck(cache,slot,slot.starting_deck));
        slot=p;
        slot.starting_deck.assign(40,"retail:0001");
        slot.completed_node_ids.push_back("native:story-v2:duel0");
        slot.completed_duels=1;
        REQUIRE(start_rematch(cache,route,slot,"retail:duelist:01"));
        REQUIRE(!play_rematch(cache,slot,"bad").accepted);
        for (int n=0;n<100 && !slot.rematch->result;++n) {
            auto action=choose_retail_deterministic_action(cache,*slot.rematch,0);
            REQUIRE(play_rematch(cache,slot,retail_action_id(action)).accepted);
            auto readback=deserialize_campaign(cache,route,serialize_campaign(slot));
            REQUIRE(readback);
            slot=std::move(*readback.value);
        }
        REQUIRE(slot.rematch->result && slot.rematch->result->winner==0);
        REQUIRE(slot.rewards.size()==1 && slot.flags.at("star_chips")==slot.rematch->result->star_chips());
        REQUIRE(slot.completed_duels==1 && slot.current_node_id==p.current_node_id);
        REQUIRE(slot.flags.at("free_win:retail:duelist:01")==1);
        REQUIRE(!play_rematch(cache,slot,"end").accepted && slot.rewards.size()==1);
        slot.rematch.reset();
        REQUIRE(deserialize_campaign(cache,route,serialize_campaign(slot)));
        slot.flags["free_win:retail:duelist:01"]=1000;
        REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(slot)));
    }
    auto valley = p;
    valley.current_node_id = "native:story-v2:refuge";
    REQUIRE(choose_campaign_choice(cache,route,valley,"node:native:story-v2:temples"));
    auto decline = valley;
    REQUIRE(choose_campaign_choice(cache,route,decline,"leave"));
    REQUIRE(available_campaign_choices(cache,route,decline).size()==8);
    REQUIRE(choose_campaign_choice(cache,route,decline,"visit-valley"));
    REQUIRE(decline.flags.at("valley")==1);
    for (const auto* id : {"give-map","drawing","map","drawing","map","return","leave"}) {
        auto bytes = serialize_campaign(valley);
        REQUIRE(!choose_campaign_choice(cache,route,valley,"node:native:story-v2:match21"));
        REQUIRE(bytes==serialize_campaign(valley));
        auto restored = deserialize_campaign(cache,route,bytes);
        REQUIRE(restored);
        valley = std::move(*restored.value);
        REQUIRE(choose_campaign_choice(cache,route,valley,id));
    }
    REQUIRE(!valley.flags.contains("valley") && available_campaign_choices(cache,route,valley).size()==8);
    valley.flags["valley"] = 8;
    REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(valley)));
    p.current_node_id = "native:story-v2:temples";
    REQUIRE(!available_campaign_choices(cache,route,p).at(5).unlocked);
    REQUIRE(!choose_campaign_choice(cache,route,p,"node:native:story-v2:labyrinth"));
    auto invalid = p;
    invalid.flags["world_cursor"] = 9;
    REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(invalid)));
    invalid = p;
    invalid.flags["rescued"] = 1;
    REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(invalid)));
    const auto win = [&](CampaignProgress& journey) {
        for (int step=0; step<800 && journey.phase!=CampaignPhase::Reward; ++step) {
            if (journey.phase == CampaignPhase::Failed && !choose_campaign_choice(cache,route,journey,"loaner")) return false;
            if (journey.phase!=CampaignPhase::Duel || !journey.active_duel) return false;
            const auto move = choose_retail_deterministic_action(cache,*journey.active_duel,0);
            if (!apply_campaign_action(cache,route,journey,retail_action_id(move)).accepted) return false;
        }
        return journey.phase==CampaignPhase::Reward;
    };
    const auto step = [&](CampaignProgress& journey, std::string_view id) {
        auto restored = deserialize_campaign(cache,route,serialize_campaign(journey));
        if (!restored || !choose_campaign_choice(cache,route,*restored.value,id)) return false;
        journey = std::move(*restored.value);
        return true;
    };
    // No opening wins required for the festival. Restore every choice from
    // disk-format bytes, including the intermediate Simon and Jono prompts.
    auto night = *create_campaign(cache,route,"TEST",424242).value;
    for (auto id : {"simon","escape","city","palace"}) REQUIRE(step(night,"node:native:story-v2:"+std::string(id)));
    REQUIRE(step(night,"curfew"));
    auto early = night;
    REQUIRE(step(early,"obey"));
    REQUIRE(early.current_node_id=="native:story-v2:chamber");
    REQUIRE(step(night,"disobey"));
    REQUIRE(step(night,"node:native:story-v2:shrine"));
    REQUIRE(step(night,"node:native:story-v2:city"));
    REQUIRE(!night.flags.contains("council_seen"));
    auto bad_council = night;
    bad_council.flags["council_seen"]=1;
    REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(bad_council)));
    for (const bool revisit : {false,true}) {
        auto direct=night;
        REQUIRE(step(direct,"node:native:story-v2:teana"));
        if (revisit) {
            for (const auto* scene : {"goodbye","v1","v2","v3","return"})
                REQUIRE(step(direct,"node:native:story-v2:"+std::string(scene)));
        }
        auto choices=available_campaign_choices(cache,route,direct);
        REQUIRE(choices.size()==3 && choices.back().id=="node:native:story-v2:festival");
        REQUIRE(!step(direct,"node:native:story-v2:city"));
        REQUIRE(step(direct,choices.back().id));
        REQUIRE(direct.completed_duels==0 && direct.current_node_id=="native:story-v2:festival");
        REQUIRE(step(direct,revisit ? "festival-pass" : "festival-duel"));
        REQUIRE(direct.flags.at("city_cursor")==2);
        REQUIRE(step(direct,"node:native:story-v2:teana"));
        choices=available_campaign_choices(cache,route,direct);
        REQUIRE(choices.size()==2 && choices.front().id=="jono-duel");
    }
    for (auto id : {"teana","goodbye","v1","festival"}) REQUIRE(step(night,"node:native:story-v2:"+std::string(id)));
    REQUIRE(!step(night,"node:native:story-v2:match3"));
    auto duel_path = night;
    REQUIRE(step(duel_path,"festival-duel"));
    REQUIRE(duel_path.flags.at("city_cursor")==2);
    REQUIRE(step(duel_path,"node:native:story-v2:shrine"));
    REQUIRE(!duel_path.flags.contains("council_seen"));
    REQUIRE(step(duel_path,"node:native:story-v2:city"));
    REQUIRE(duel_path.flags.at("council_seen")==1 && duel_path.flags.at("city_cursor")==4);
    REQUIRE(step(duel_path,"node:native:story-v2:shrine"));
    REQUIRE(duel_path.flags.at("council_seen")==1);
    bad_council = duel_path;
    bad_council.flags["council_seen"]=2;
    REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(bad_council)));
    REQUIRE(step(duel_path,"node:native:story-v2:city"));
    REQUIRE(step(duel_path,"node:native:story-v2:teana"));
    REQUIRE(step(duel_path,"jono-duel"));
    REQUIRE(duel_path.current_node_id=="native:story-v2:match3");
    REQUIRE(step(night,"festival-pass"));
    REQUIRE(night.flags.at("city_cursor")==2);
    REQUIRE(step(night,"node:native:story-v2:teana"));
    REQUIRE(!step(night,"node:native:story-v2:ready1"));
    REQUIRE(step(night,"jono-pass"));
    REQUIRE(night.current_node_id=="native:story-v2:match7");
    REQUIRE(win(night));
    REQUIRE(step(night,"seto-win"));
    REQUIRE(night.completed_duels==1);
    auto bad_evening = night;
    bad_evening.flags["quick_game"] = 1;
    REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(bad_evening)));
    auto revisit = night;
    REQUIRE(step(revisit,"finish-games"));
    REQUIRE(step(revisit,"node:native:story-v2:teana"));
    REQUIRE(!revisit.flags.contains("late_jono"));
    REQUIRE(step(revisit,"next-friend"));
    REQUIRE(revisit.flags.at("late_home")==1);
    REQUIRE(step(revisit,"leave-teana"));
    REQUIRE(!revisit.flags.contains("late_home"));
    REQUIRE(step(night,"play-again"));
    auto social_exit = night;
    REQUIRE(step(social_exit,"next-friend"));
    REQUIRE(!social_exit.flags.contains("late_home"));
    REQUIRE(step(social_exit,"leave-teana"));
    REQUIRE(step(night,"rematch-jono"));
    REQUIRE(win(night));
    REQUIRE(step(night,"jono-win"));
    REQUIRE(step(night,"next-friend"));
    REQUIRE(!night.flags.contains("late_home"));
    REQUIRE(step(night,"next-villager"));
    REQUIRE(step(night,"node:native:story-v2:ready2"));
    REQUIRE(step(night,"node:native:story-v2:duel2"));
    REQUIRE(win(night));
    REQUIRE(step(night,"node:native:story-v2:won2"));
    REQUIRE(step(night,"node:native:story-v2:v2"));
    auto evening_round = night;
    REQUIRE(step(evening_round,"node:native:story-v2:ready3"));
    REQUIRE(step(evening_round,"node:native:story-v2:duel3"));
    REQUIRE(win(evening_round));
    REQUIRE(step(evening_round,"node:native:story-v2:won3"));
    REQUIRE(step(evening_round,"finish-games"));
    REQUIRE(step(evening_round,"node:native:story-v2:teana"));
    REQUIRE(step(evening_round,"next-friend"));
    REQUIRE(step(evening_round,"next-villager"));
    REQUIRE(step(evening_round,"node:native:story-v2:v2"));
    REQUIRE(!step(evening_round,"node:native:story-v2:v3"));
    REQUIRE(step(evening_round,"cycle-jono"));
    REQUIRE(step(evening_round,"finish-games"));
    REQUIRE(step(night,"node:native:story-v2:v3"));
    REQUIRE(!step(night,"node:native:story-v2:return"));
    REQUIRE(step(night,"cycle-jono"));
    REQUIRE(night.flags.at("late_jono")==1);
    bad_evening = night;
    bad_evening.flags["late_home"] = 1;
    REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(bad_evening)));
    REQUIRE(step(night,"next-friend"));
    REQUIRE(!night.flags.contains("late_jono") && night.flags.at("late_home")==1);
    REQUIRE(step(night,"next-villager"));
    REQUIRE(!step(night,"node:native:story-v2:ready2"));
    REQUIRE(step(night,"node:native:story-v2:city"));
    REQUIRE(step(night,"node:native:story-v2:palace"));
    REQUIRE(step(night,"bedtime"));
    REQUIRE(night.current_node_id=="native:story-v2:chamber");
    // Restore before every action. The palace, Old Duel Ground, shrines
    // and King's Valley can be visited in different orders.
    auto egypt = *create_campaign(cache,route,"TEST",424242).value;
    egypt.current_node_id = "native:story-v2:ruins";
    REQUIRE(step(egypt,"world-map"));
    REQUIRE(egypt.flags.at("world_cursor")==3 && !campaign_shrines_open(egypt));
    REQUIRE(!step(egypt,"shop-guest1") && !step(egypt,"guest-return"));
    auto unexpected_guest = egypt;
    unexpected_guest.flags["arrival"] = 6;
    REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(unexpected_guest)));
    auto social = egypt;
    REQUIRE(step(social,"meet-shopkeeper"));
    REQUIRE(social.flags.at("shop_met")==1 && social.flags.at("arrival")==4);
    REQUIRE(!step(social,"meet-shopkeeper"));
    auto missing_owner=social;
    missing_owner.flags.erase("shop_met");
    REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(missing_owner)));
    REQUIRE(step(social,"visit-refuge"));
    for (int i=0;i<4;++i) {
        REQUIRE(campaign_conversation(social)==i+1);
        REQUIRE(step(social,"friend-duel") && win(social));
        REQUIRE(step(social,"friend-win"));
        REQUIRE(campaign_conversation(social)==26+i);
        REQUIRE(step(social,"friend-next"));
    }
    REQUIRE(!step(social,"friend-duel"));
    REQUIRE(step(social,"friend-next") && campaign_conversation(social)==1);
    REQUIRE(step(social,"friend-next") && step(social,"friend-next"));
    REQUIRE(campaign_conversation(social)==13 && step(social,"friend-exit"));
    REQUIRE(social.current_node_id=="native:story-v2:temples");
    REQUIRE(!social.flags.contains("late_v1") && !social.flags.contains("company"));
    REQUIRE(!step(social,"meet-shopkeeper"));
    REQUIRE(step(social,"old-ground") && social.flags.at("arrival")==3);
    auto explore = egypt;
    REQUIRE(!campaign_shrines_open(explore));
    REQUIRE(!step(explore,"node:native:story-v2:match21"));
    for (int i=0;i<5;++i) REQUIRE(!available_campaign_choices(cache,route,explore)[i].unlocked);
    REQUIRE(step(egypt,"old-ground"));
    REQUIRE(egypt.flags.at("arrival")==3);
    for (int i=0;i<2;++i) {
        auto introduction=egypt;
        REQUIRE(step(introduction,i ? "node:native:story-v2:match20" : "node:native:story-v2:match19"));
        REQUIRE(win(introduction) && step(introduction,"friend-win"));
        REQUIRE(campaign_conversation(introduction)==26+i);
        REQUIRE(step(introduction,"friend-next") && campaign_conversation(introduction)==2+i);
        REQUIRE(step(introduction,"friend-exit") && introduction.flags.at("arrival")==5);
        REQUIRE(step(introduction,"visit-valley") && !introduction.flags.contains("arrival"));
    }
    REQUIRE(step(egypt,"node:native:story-v2:temples"));
    REQUIRE(egypt.flags.at("arrival")==5 && !step(egypt,"old-ground") && !step(egypt,"search-room"));
    auto owner = egypt;
    REQUIRE(step(owner,"meet-shopkeeper") && step(owner,"visit-refuge") && step(owner,"friend-exit"));
    REQUIRE(!step(owner,"old-ground") && !step(owner,"meet-shopkeeper"));
    for (bool guard_first : {false,true}) {
        auto path = egypt;
        if (guard_first) {
            REQUIRE(step(path,"palace-guard") && win(path) && step(path,"guard-win"));
            REQUIRE(!step(path,"search-room") && !step(path,"palace-guard"));
        }
        REQUIRE(step(path,"visit-valley"));
        REQUIRE(path.flags.at("valley")==8);
        REQUIRE(step(path,"parents"));
        REQUIRE(!step(path,"give-map"));
        if (guard_first) {
            REQUIRE(step(path,"leave") && step(path,"outside"));
            REQUIRE(!step(path,"search-room"));
            REQUIRE(step(path,"visit-valley") && path.flags.at("valley")==12);
        }
        REQUIRE(step(path,"ask-ruins") && step(path,"leave") && step(path,"outside"));
        if (!guard_first) {
            REQUIRE(!step(path,"search-room"));
            REQUIRE(step(path,"palace-guard") && win(path) && step(path,"guard-win"));
        }
        REQUIRE(step(path,"search-room") && !step(path,"search-room"));
        auto farewell=path;
        REQUIRE(step(farewell,"visit-valley") && step(farewell,"leave"));
        REQUIRE(farewell.flags.at("valley")==17 && !campaign_shrines_open(farewell));
        REQUIRE(!step(farewell,"give-map") && !step(farewell,"enter-ruins"));
        auto no_scroll=farewell;
        no_scroll.flags.erase("papyrus");
        REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(no_scroll)));
        for (int scene : {15,16,18,19,20}) {
            auto unopened=farewell;
            unopened.flags["valley"]=scene;
            REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(unopened)));
        }
        REQUIRE(step(farewell,"outside") && farewell.flags.at("world_cursor")==5);
        REQUIRE(!campaign_shrines_open(farewell) && step(farewell,"visit-valley"));
        REQUIRE(farewell.flags.at("valley")==1 && step(farewell,"give-map"));
        REQUIRE(campaign_shrines_open(farewell));
        auto mixed=path;
        REQUIRE(step(mixed,"visit-valley") && step(mixed,"give-map"));
        auto drawing_first=mixed;
        REQUIRE(step(drawing_first,"drawing") && drawing_first.flags.at("valley")==4);
        REQUIRE(step(drawing_first,"drawing") && drawing_first.flags.at("valley")==21);
        REQUIRE(!step(drawing_first,"return") && step(drawing_first,"map"));
        REQUIRE(step(drawing_first,"drawing") && drawing_first.flags.at("valley")==6);
        REQUIRE(step(mixed,"map") && step(mixed,"drawing") && mixed.flags.at("valley")==22);
        auto missing_flag=mixed;
        missing_flag.flags.erase("drawing");
        REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(missing_flag)));
        REQUIRE(step(mixed,"drawing") && mixed.flags.at("valley")==6);
        REQUIRE(step(mixed,"return") && step(mixed,"leave") && !mixed.flags.contains("drawing"));
        auto broken = path;
        broken.flags.erase("clue");
        REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(broken)));
        for (auto id : {"visit-valley","leave","outside","visit-valley","give-map","drawing","map","return",
                        "leave","visit-valley","leave","outside","visit-valley","enter-ruins",
                        "map","drawing","return","outside"}) REQUIRE(step(path,id));
        REQUIRE(path.flags.at("world_cursor")==5 && path.flags.at("opened")==1);
        REQUIRE(campaign_shrines_open(path));
        auto first_shrine = path;
        REQUIRE(step(first_shrine,"node:native:story-v2:match21"));
        // A prior build offered the ring before the papyrus. A save made
        // during that duel must reload without trapping the player.
        auto old_slot = first_shrine;
        old_slot.flags.erase("opened");
        const auto restored_old = deserialize_campaign(cache,route,serialize_campaign(old_slot));
        REQUIRE(restored_old && campaign_shrines_open(*restored_old.value));
        REQUIRE(!path.flags.contains("valley") && !path.flags.contains("arrival"));
    }
    auto cleared = p;
    for (int mage=22; mage<=30; mage+=2) {
        const auto guardian = "native:story-v2:match"+std::to_string(mage-1);
        REQUIRE(step(cleared,"node:"+guardian));
        REQUIRE(win(cleared));
        auto retreat = cleared;
        REQUIRE(step(retreat,"retreat"));
        REQUIRE(step(retreat,"node:"+guardian));
        REQUIRE(retreat.phase==CampaignPhase::Duel);
        REQUIRE(step(cleared,"node:native:story-v2:match"+std::to_string(mage)));
        REQUIRE(win(cleared));
        REQUIRE(step(cleared,"node:native:story-v2:temples"));
        constexpr int stops[] = {4,7,2,6,1};
        REQUIRE(cleared.flags.at("world_cursor")==stops[(mage-22)/2]);
        const auto before = serialize_campaign(cleared);
        REQUIRE(choose_campaign_choice(cache,route,cleared,"node:"+guardian));
        REQUIRE(serialize_campaign(cleared)==before);
        REQUIRE(!available_campaign_choices(cache,route,cleared).at(5).unlocked);
        auto visit = cleared;
        REQUIRE(step(visit,"visit-refuge"));
        const bool abducted = mage>=24;
        REQUIRE((available_campaign_choices(cache,route,visit).front().id=="rescue")==abducted);
        if (mage==24) {
            REQUIRE(step(visit,"rescue"));
            REQUIRE(win(visit));
            for (const auto* id : {"right","right","left","right","node:native:story-v2:match32"}) REQUIRE(step(visit,id));
            REQUIRE(win(visit));
            REQUIRE(!step(visit,"node:native:story-v2:match33"));
            auto modern = visit;
            modern.completed_node_ids.push_back("native:story-v2:ruins");
            modern.flags["egypt"] = 1;
            REQUIRE(step(modern,"return-with-teana"));
            REQUIRE(modern.current_node_id=="native:story-v2:temples");
            REQUIRE(modern.flags.at("world_cursor")==0 && modern.flags.at("arrival")==5);
            REQUIRE(!modern.flags.contains("rescue") && modern.flags.contains("rescued"));
            REQUIRE(step(modern,"visit-refuge") && campaign_conversation(modern)==11);
            REQUIRE(step(modern,"friend-exit") && modern.flags.at("arrival")==5);
            // Slots from before exploration was available retain their exit.
            REQUIRE(step(visit,"return-with-teana"));
            REQUIRE(!visit.flags.contains("rescue") && visit.flags.contains("rescued"));
            REQUIRE(step(visit,"node:native:story-v2:temples"));
            REQUIRE(!step(visit,"node:native:story-v2:labyrinth"));
            for (int remaining=26;remaining<=30;remaining+=2) {
                REQUIRE(step(visit,"node:native:story-v2:match"+std::to_string(remaining-1)) && win(visit));
                REQUIRE(step(visit,"node:native:story-v2:match"+std::to_string(remaining)) && win(visit));
                REQUIRE(step(visit,"node:native:story-v2:temples"));
            }
            REQUIRE(step(visit,"node:native:story-v2:labyrinth"));
            REQUIRE(!step(visit,"ignore"));
            REQUIRE(step(visit,"leave-passage"));
            REQUIRE(visit.flags.at("world_cursor")==8 && visit.flags.contains("rescued"));
            REQUIRE(step(visit,"node:native:story-v2:labyrinth"));
            REQUIRE(step(visit,"passage"));
            REQUIRE(autoplay_campaign(cache,route,visit));
            REQUIRE(visit.phase==CampaignPhase::Complete && visit.completed_duels==18);
            REQUIRE(deserialize_campaign(cache,route,serialize_campaign(visit)));
        }
    }
    REQUIRE(!step(cleared,"node:native:story-v2:labyrinth"));
    REQUIRE(step(cleared,"visit-refuge"));
    REQUIRE(step(cleared,"rescue") && !cleared.flags.contains("rescue"));
    REQUIRE(win(cleared));
    for (const auto* id : {"right","right","left","right","ignore","ignore","ahead"}) REQUIRE(step(cleared,id));
    REQUIRE(!cleared.flags.contains("offer"));
    REQUIRE(cleared.current_node_id=="native:story-v2:match33");
    REQUIRE(autoplay_campaign(cache,route,cleared));
    REQUIRE(cleared.phase==CampaignPhase::Complete && cleared.completed_duels==17);
    p.current_node_id = "native:story-v2:labyrinth";
    REQUIRE(choose_campaign_choice(cache,route,p,"node:native:story-v2:match31"));
    for (int attempt=0; attempt<100 && p.phase!=CampaignPhase::Reward; ++attempt) {
        if (p.phase==CampaignPhase::Failed) REQUIRE(choose_campaign_choice(cache,route,p,"loaner"));
        REQUIRE(p.active_duel);
        auto& duel = *p.active_duel;
        const auto move = choose_retail_deterministic_action(cache,duel,0);
        REQUIRE(apply_campaign_action(cache,route,p,retail_action_id(move)).accepted);
    }
    REQUIRE(p.phase==CampaignPhase::Reward);
    const auto rewards = p.rewards;
    REQUIRE(p.flags.at("junction")==-1 && p.flags.at("maze_wins")==1);
    auto repeated=p;
    for (int n=2;n<=6;++n) {
        REQUIRE(step(repeated,"left"));
        REQUIRE(repeated.phase==CampaignPhase::Duel);
        REQUIRE(win(repeated));
        REQUIRE(repeated.flags.at("maze_wins")==std::min(n,5));
        REQUIRE(repeated.flags.at("junction")==-1);
        REQUIRE(deserialize_campaign(cache,route,serialize_campaign(repeated)));
    }
    repeated.flags["maze_wins"]=6;
    REQUIRE(!deserialize_campaign(cache,route,serialize_campaign(repeated)));
    for (const std::string_view good : {"right","right","left","right"}) {
        const auto checkpoint = serialize_campaign(p);
        REQUIRE(!choose_campaign_choice(cache,route,p,"node:native:story-v2:match32"));
        REQUIRE(serialize_campaign(p)==checkpoint);
        REQUIRE(choose_campaign_choice(cache,route,p,good=="right"?"left":"right"));
        REQUIRE(p.phase==CampaignPhase::Duel && p.active_duel && p.flags.at("junction")==0);
        REQUIRE(deserialize_campaign(cache,route,serialize_campaign(p)));
        auto restored = deserialize_campaign(cache,route,checkpoint);
        REQUIRE(restored);
        p = std::move(*restored.value);
        REQUIRE(choose_campaign_choice(cache,route,p,good));
        REQUIRE(p.rewards==rewards);
    }
    REQUIRE(choose_campaign_choice(cache,route,p,"node:native:story-v2:match32"));
    REQUIRE(!p.flags.contains("junction") && !p.flags.contains("maze_wins"));
    std::cout << "FM_CORRIDOR_OK\n";
}
