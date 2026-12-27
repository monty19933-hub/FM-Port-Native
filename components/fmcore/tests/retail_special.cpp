#include "fmcore/fmcore.hpp"
#include "../src/digest.hpp"
#include <algorithm>
#include <fstream>
#include <iostream>
#include <numeric>

using namespace fmcore;
#define CHECK(x) do { if (!(x)) { std::cerr << "Card test at " << __LINE__ << ": " #x << '\n'; return 1; } } while(false)
int main(int argc,char** argv) {
    CHECK(argc==2);
    auto loaded=load_retail_cache(argv[1]);
    CHECK(loaded);
    const auto& cache=*loaded.value;
    const auto& content=cache.content();
    const auto id=[&](unsigned n){ return cache.cards().at(n-1).id; };
    std::uint32_t seed=1;
    const auto deal=[&](std::vector<unsigned> player,std::vector<unsigned> opponent=std::vector<unsigned>{},unsigned rules=1,unsigned rest=558) {
        MatchConfig c;
        c.rules=rules;
        c.seed=seed;
        c.ruleset_id="retail:native-free-duel-rules";
        PsxRng rng(c.seed);
        for (unsigned p=0;p<2;++p) {
            auto& deck=c.starting_decks[p];
            deck.assign(40,id(p ? rest : 558));
            std::vector<unsigned> order(40);
            std::iota(order.begin(),order.end(),0);
            rng.shuffle_fm_40(order);
            const auto& cards=p ? opponent : player;
            for (unsigned i=0;i<cards.size();++i) deck[order[i]]=id(cards[i]);
        }
        return create_match(content,c).value.value();
    };
    for (const auto& card:cache.cards()) CHECK(content.playable(card.id));
    // With no monster in range, direct responses bypass the back row.
    // The Crush Card threshold instead checks slot zero in the empty row.
    for (unsigned spell:{329U,337U,348U,349U,661U,669U}) {
        RetailFreeDuelSession game;
        game.opponent_id="retail:duelist:02";
        game.match=deal({1},{spell,spell,spell,spell,spell});
        game.replay=begin_replay(content,*game.match);
        CHECK(apply_retail_player_action(cache,game,{ActionType::Play,0,0}).accepted);
        const auto turn=apply_retail_player_action(cache,game,{ActionType::EndTurn,0});
        CHECK(turn.accepted && turn.opponent_actions.size()==(spell==661 ? 3 : 2));
        CHECK(turn.opponent_actions[0].type==(spell==661 ? ActionType::SetMagic : ActionType::Cast));
        if (spell==661) CHECK(turn.opponent_actions[1].type==ActionType::Activate);
        CHECK(turn.opponent_actions.back().type==ActionType::EndTurn);
        const auto& p=game.match->state().players[0];
        if (spell==348) CHECK(p.attack_lock==3);
        if (spell==349 || spell==669) {
            CHECK(p.field.size()==1 && p.field.front().equipment==(spell==349 ? -500 : -1000));
        }
        if (spell==329 || spell==337 || spell==661) CHECK(p.field.empty());
        CHECK(verify_replay(content,game.replay).final_state==game.match->state());
    }
    // Measured in the original: with 33 cards left to draw Raigeki is set
    // behind the monsters, with 32 it is cast from the hand.
    {
        RetailFreeDuelSession game;
        game.opponent_id="retail:duelist:05";
        game.match=deal({},{337,337,337,337,337},2,337);
        game.replay=begin_replay(content,*game.match);
        for (int left=35;left>=31;--left) {
            CHECK(apply_retail_player_action(cache,game,{ActionType::Play,0,0}).accepted);
            const auto turn=apply_retail_player_action(cache,game,{ActionType::EndTurn,0});
            CHECK(turn.accepted && turn.opponent_actions[0].type==(left>32 ? ActionType::SetMagic : ActionType::Cast));
            CHECK(turn.opponent_looks.size()==turn.opponent_actions.size());
        }
        CHECK(verify_replay(content,game.replay).final_state==game.match->state());
    }
    // The computer's other cards from its hand. Every case was played in the
    // original: a blow that ends the duel, a mage's own terrain, the feather
    // duster, and a terrain for the strongest monster it has on the table.
    const auto answers=[&](unsigned duelist,std::vector<unsigned> cards,int life,unsigned back,unsigned rules=2,
                           unsigned monster=0) -> unsigned {
        RetailFreeDuelSession game;
        game.opponent_id="retail:duelist:"+std::string(duelist<10 ? "0" : "")+std::to_string(duelist);
        std::vector<unsigned> mine{back ? back : 40U};
        if (monster) mine.push_back(56);
        auto config=deal(mine,cards,rules,29).config();
        config.life_points={life,8000};
        game.match=create_match(content,config).value.value();
        auto& m=*game.match;
        const Action opening{back ? ActionType::SetMagic : ActionType::Play,0,0,back ? 0 : -1};
        CHECK(m.apply_action(opening).accepted);
        CHECK(m.apply_action({ActionType::EndTurn,0}).accepted);
        if (monster) {
            const auto& hand=m.state().players[1].hand;
            const auto at=std::find(hand.begin(),hand.end(),id(monster))-hand.begin();
            CHECK(m.apply_action({ActionType::Play,1,static_cast<int>(at)}).accepted);
            CHECK(m.apply_action({ActionType::EndTurn,1}).accepted);
            CHECK(m.apply_action({ActionType::EndTurn,0}).accepted);
        }
        const auto move=choose_retail_deterministic_action(cache,game,1);
        return move.type==ActionType::Cast ? static_cast<unsigned>(
            cache.card(m.state().players[1].hand[static_cast<unsigned>(move.source_index)])->retail_id) : 0U;
    };
    CHECK(answers(5,{29,345,40,56,105},200,0)==345);
    CHECK(answers(5,{29,345,40,56,105},250,0)==0);
    CHECK(answers(5,{29,345,40,56,105},150,682)==0);
    CHECK(answers(5,{29,345,40,56,105},150,0,1)==0);
    CHECK(answers(21,{29,334,40,56,105},8000,0)==334);
    // The other cards wait for a roll or for the plan the computer picks.
    const auto times=[&](unsigned wanted,unsigned duelist,const std::vector<unsigned>& cards,unsigned back,unsigned rules,unsigned monster) {
        int count=0;
        for (seed=1;seed<=20;++seed) count+=answers(duelist,cards,8000,back,rules,monster)==wanted;
        seed=1;
        return count;
    };
    CHECK(times(672,35,{29,672,40,56,105},682,2,0)>0);
    CHECK(times(672,35,{29,672,40,56,105},0,2,0)==0);
    CHECK(times(672,35,{29,672,40,56,105},682,1,0)==0);
    CHECK(times(334,5,{518,334,291,56,105},0,2,518)>0);
    CHECK(times(334,5,{291,334,518,56,105},0,2,291)==0);
    CHECK(times(332,5,{7,332,291,56,105},0,2,7)>0);
    CHECK(times(332,5,{460,332,518,56,105},0,2,460)==0);
    CHECK(times(334,5,{518,334,291,56,105},0,1,518)==0);
    // Both spell directions and both replay generations. The pre-fix
    // engine used a capitalized tag absent from the imported retail cards.
    for (const auto& [spell,target]:std::map<unsigned,unsigned>{
            {329,1},{653,12},{656,9},{660,124},{662,49},{663,28},{664,60}}) {
        CHECK(content.targeted_by(spell,id(target)));
        CHECK(!content.targeted_by(spell,id(2)));
        for (bool fixed:{false,true}) {
            auto config=deal({target,spell},{spell,target}).config();
            config.typed_removal=fixed;
            auto match=create_match(content,config).value.value();
            auto log=begin_replay(content,match);
            const auto play=[&](Action a){return apply_and_record(match,a,log).accepted;};
            CHECK(play({ActionType::Play,0,0}) && play({ActionType::EndTurn,0}));
            CHECK(play({ActionType::SetMagic,1,0,0}) && play({ActionType::Activate,1,0,-1}));
            CHECK(match.state().players[0].field.empty()==fixed);
            CHECK(play({ActionType::EndTurn,1}) && play({ActionType::EndTurn,0}));
            CHECK(play({ActionType::Play,1,0}) && play({ActionType::EndTurn,1}));
            CHECK(play({ActionType::Cast,0,0,-1}));
            CHECK(match.state().players[1].field.empty()==fixed);
            auto wire=deserialize_replay(serialize_replay(log));
            CHECK(wire && wire.value->typed_removal==fixed);
            CHECK(verify_replay(content,*wire.value).final_state==match.state());
            wire.value->typed_removal=!fixed;
            CHECK(!verify_replay(content,*wire.value).valid);
        }
    }
    // Controlled disc comparisons: the result retains only bonuses
    // acquired since its most recent successful recipe or replacement.
    struct Combination { std::vector<unsigned> hand; unsigned monster; int bonus; int reverse=0; };
    for (const Combination& c:std::vector<Combination>{
        {{1,315},1,500,-500}, {{315,1},1,500}, {{1,337},1,0}, {{337,1},1,0},
        {{4,315,6},31,0}, {{4,6,315},31,500}, {{315,315,1},1,500},
        {{1,657},1,1000}, {{1,315,337},1,500,-500}, {{1,315,2},2,0,-1000},
        {{315,301,1},1,0}, {{4,658},409,0}, {{391,658},392,0}, {{62,318},63,0},
        {{1,315,657},1,1500}, {{12,301,165},33,0}, {{337,1,315},1,500},
        {{1,315,1},1,0,-1000}, {{1,315,315,315},1,1500}, {{1,315,315,657,315},1,2500},
        {{1,689},1,0}, {{1,686},1,0}, {{337,315,1},1,500}, {{315,337,1},1,0},
        {{1,657,2},2,0,-2000}, {{1,315,2,657},2,1000,-2000}, {{4,315,6,315},31,500,-500}
    }) {
        int order=0;
        for (unsigned i=1;i<=c.hand.size();++i) order=order*10+static_cast<int>(i);
        auto m=deal(c.hand,{689});
        auto log=begin_replay(content,m);
        if (c.reverse) {
            CHECK(apply_and_record(m,{ActionType::EndTurn,0},log).accepted);
            CHECK(apply_and_record(m,{ActionType::SetMagic,1,0,0},log).accepted);
            CHECK(apply_and_record(m,{ActionType::EndTurn,1},log).accepted);
        }
        Match::ChainInfo info;
        const auto* preview=m.chain_result(order,-1,nullptr,&info);
        CHECK(preview && preview->id==id(c.monster) && info.equipment==c.bonus);
        CHECK(apply_and_record(m,{ActionType::Chain,0,order},log).accepted);
        const auto& us=m.state().players[0];
        CHECK(us.hand.size()==5-c.hand.size() && us.field.size()==1 && us.field[0].card_id==id(c.monster));
        CHECK(us.field[0].equipment==(c.reverse ? c.reverse : c.bonus));
        auto wire=deserialize_replay(serialize_replay(log));
        CHECK(wire && verify_replay(content,*wire.value).final_state==m.state());
    }
    struct Effect { std::vector<unsigned> hand; unsigned card; std::string detail; int lp=8000; int enemy=8000; };
    for (const Effect& c:std::vector<Effect>{
        {{339,339},340,"recover",8000}, {{346,346},347,"burn",8000,7000},
        {{310,657},330,"terrain"}, {{329,347},686,"discard_trap"},
        {{315,346},346,"burn",8000,7500}, {{346,315},315,"equip_miss"},
        {{345,345,346},347,"burn",8000,7000}, {{301,302},651,"equip_miss"},
        {{315,657},675,"ritual_miss"}, {{62,62},672,"spell"}
    }) {
        auto m=deal(c.hand);
        auto log=begin_replay(content,m);
        const auto hash=m.state_hash();
        const int order=c.hand.size()==3 ? 123 : 12;
        CHECK(!m.apply_action({ActionType::Chain,0,121}).accepted);
        CHECK(!m.apply_action({ActionType::Chain,0,order,-1,GuardianStar::Sun}).accepted);
        CHECK(!m.apply_action({ActionType::Chain,0,order,0}).accepted);
        CHECK(!m.apply_action({ActionType::FieldChain,0,order,-1}).accepted);
        CHECK(m.state_hash()==hash);
        const auto actions=m.legal_actions();
        CHECK(std::count(actions.begin(),actions.end(),Action{ActionType::Chain,0,order})==1);
        auto step=apply_and_record(m,{ActionType::Chain,0,order},log);
        CHECK(step.accepted && step.events.size()>=2 && step.events[0].detail=="chain_magic");
        if (step.events[1].card_id!=id(c.card) || step.events[1].detail!=c.detail)
            std::cerr<<"Expected "<<id(c.card)<<" "<<c.detail<<", got "<<step.events[1].card_id<<" "<<step.events[1].detail<<'\n';
        CHECK(step.events[1].card_id==id(c.card) && step.events[1].detail==c.detail);
        const auto& us=m.state().players[0];
        CHECK(us.field.empty() && m.state().played_this_turn && us.life_points==c.lp);
        CHECK(m.state().players[1].life_points==c.enemy && m.state().terrain==(c.card==330 ? 1U : 0U));
        CHECK(verify_replay(content,log).final_state==m.state());
    }
    {
        auto m=deal({1,1,1,315,657});
        auto log=begin_replay(content,m);
        const auto play=[&](Action a){return apply_and_record(m,a,log).accepted;};
        for (unsigned i=0;i<3;++i) {
            CHECK(play({ActionType::Play,0,0}));
            CHECK(play({ActionType::EndTurn,0}) && play({ActionType::EndTurn,1}));
        }
        const auto* ritual=m.ritual_result(id(675));
        CHECK(ritual && !m.ritual_result(id(675),nullptr,1));
        const Action cast{ActionType::Chain,0,12,-1,ritual->guardian_secondary};
        const auto actions=m.legal_actions();
        CHECK(std::count(actions.begin(),actions.end(),cast)==1 && play(cast));
        const auto& field=m.state().players[0].field;
        CHECK(field.size()==1 && field[0].card_id==ritual->id && field[0].guardian==cast.guardian);
        CHECK(verify_replay(content,log).final_state==m.state());
    }
    {
        auto m=deal({1,1,1,1,62,62,315});
        for (unsigned i=0;i<5;++i) {
            CHECK(m.apply_action({ActionType::Play,0,0}).accepted);
            CHECK(m.apply_action({ActionType::EndTurn,0}).accepted && m.apply_action({ActionType::EndTurn,1}).accepted);
        }
        CHECK(!m.chain_result(12));
        const auto step=m.apply_action({ActionType::FieldChain,0,1,4});
        CHECK(step.accepted && step.events.size()==3 && step.events[1].detail=="material");
        CHECK(m.state().players[0].field.size()==4 && step.events[2].detail=="spell");
    }
    // Equipment on a field monster changes neither its star nor its battle
    // position. A monster that takes its place starts afresh.
    for (const unsigned order:{1U,12U,3U}) {
        auto m=deal({35,657,657,35});
        auto log=begin_replay(content,m);
        const auto* magician=content.card(id(35));
        const auto star=magician->guardian_secondary, first=magician->guardian_primary;
        CHECK(star!=GuardianStar::None);
        CHECK(apply_and_record(m,{ActionType::Play,0,0,-1,star,true},log).accepted);
        CHECK(apply_and_record(m,{ActionType::ChangePosition,0,0},log).accepted);
        CHECK(apply_and_record(m,{ActionType::EndTurn,0},log).accepted && apply_and_record(m,{ActionType::EndTurn,1},log).accepted);
        const bool kept=order!=3;
        const Action same{ActionType::FieldChain,0,static_cast<std::int32_t>(order),0,star};
        auto other=same;
        other.guardian=first;
        const auto actions=m.legal_actions();
        CHECK(std::count(actions.begin(),actions.end(),same)==1);
        CHECK(std::count(actions.begin(),actions.end(),other)==(kept ? 0 : 1));
        if (kept) CHECK(!m.apply_action(other).accepted);
        CHECK(apply_and_record(m,same,log).accepted);
        const auto& unit=m.state().players[0].field[0];
        CHECK(unit.guardian==star && unit.defending==kept && !unit.face_down);
        CHECK(unit.equipment==(order==1 ? 1000 : order==12 ? 2000 : 0));
        const auto wire=deserialize_replay(serialize_replay(log));
        CHECK(wire && verify_replay(content,*wire.value).final_state==m.state());
        // A duel recorded under the old rules may still choose.
        log.rules=0;
        log.actions.back().guardian=first;
        log.actions.resize(4);
        log.checkpoints.resize(5);
        CHECK(verify_replay(content,log).valid);
    }
    // An equip card used from the back row is a combination with the monster.
    // Recorded outcomes: a card that does not fit is lost, the star is chosen
    // anew and everything else stays. Recipes work as they do in the hand.
    {
        struct Mount { unsigned monster,equip,made; const char* detail; bool star; int bonus; };
        for (const auto& c:std::vector<Mount>{{4,301,4,"equip_miss",true,0},{219,319,219,"equip",false,500},
                {219,657,219,"equip",false,1000},{62,318,63,"field_chain",true,0},{391,658,392,"field_chain",true,0},
                {88,316,0,"chain_magic",false,0}}) {
            auto m=deal({c.monster,c.equip});
            auto log=begin_replay(content,m);
            const auto play=[&](Action a){ return apply_and_record(m,a,log).accepted; };
            const auto old=content.card(id(c.monster))->guardian_secondary;
            CHECK(play({ActionType::Play,0,0,-1,old,true}) && play({ActionType::ChangePosition,0,0}));
            CHECK(play({ActionType::EndTurn,0}) && play({ActionType::EndTurn,1}) && play({ActionType::SetMagic,0,0,3}));
            std::vector<Action> uses;
            for (const auto& a:m.legal_actions()) if (a.type==ActionType::Activate) uses.push_back(a);
            CHECK(uses.size()==(c.star ? 2U : 1U));
            const auto* made=c.made ? content.card(id(c.made)) : nullptr;
            if (c.star) CHECK(uses[0].guardian==made->guardian_primary && uses[1].guardian==made->guardian_secondary);
            else CHECK(uses[0].guardian==GuardianStar::None);
            const auto use=uses.back();
            const auto turn=apply_and_record(m,use,log);
            const auto& us=m.state().players[0];
            CHECK(turn.accepted && turn.events.front().detail==c.detail && us.back_row[3].empty());
            if (!made) CHECK(us.field.empty() && turn.events.front().card_id==id(658));
            else {
                const auto& unit=us.field.at(0);
                CHECK(unit.card_id==made->id && !unit.face_down && unit.equipment==c.bonus);
                CHECK(unit.defending==(c.made==c.monster) && unit.guardian==(c.star ? use.guardian : old));
            }
            const auto wire=deserialize_replay(serialize_replay(log));
            CHECK(wire && verify_replay(content,*wire.value).final_state==m.state());
        }
        // One card that does not fit is enough, wherever it comes.
        for (const unsigned order:{1U,2U,12U,21U,13U}) {
            auto m=deal({219,657,301,319});
            const auto old=content.card(id(219))->guardian_secondary, first=content.card(id(219))->guardian_primary;
            CHECK(!content.compatible(id(301),id(219)) && content.compatible(id(319),id(219)));
            CHECK(m.apply_action({ActionType::Play,0,0,-1,old,true}).accepted && m.apply_action({ActionType::ChangePosition,0,0}).accepted);
            CHECK(m.apply_action({ActionType::EndTurn,0}).accepted && m.apply_action({ActionType::EndTurn,1}).accepted);
            const bool chosen=order!=1 && order!=13;
            const Action again{ActionType::FieldChain,0,static_cast<std::int32_t>(order),0,first};
            const auto actions=m.legal_actions();
            CHECK(std::count(actions.begin(),actions.end(),again)==(chosen ? 1 : 0));
            CHECK(m.apply_action(again).accepted==chosen);
            if (!chosen) continue;
            const auto& unit=m.state().players[0].field[0];
            CHECK(unit.guardian==first && unit.defending && unit.equipment==(order==2 ? 0 : 1000));
        }
    }
    // Branch 1042. Compare two whole stock windows including the
    // non-matching tail of opponent 15's sixteen-card search.
    {
        std::string bytes;
        const auto put=[&](int v) {
            bytes.push_back(static_cast<char>(v&255));
            bytes.push_back(static_cast<char>(v>>8));
        };
        for (unsigned item:{686,337}) for (int pos=0;pos<20;++pos) {
            std::vector<unsigned> deck(25,558);
            std::fill_n(deck.begin(),5,1);
            deck[5+pos]=item;
            auto start=deal({},deck);
            auto log=begin_replay(content,start);
            for (int i=0;i<5;++i) {
                CHECK(apply_and_record(start,{ActionType::EndTurn,0},log).accepted);
                CHECK(apply_and_record(start,{ActionType::Play,1,0},log).accepted);
                CHECK(apply_and_record(start,{ActionType::EndTurn,1},log).accepted);
            }
            CHECK(apply_and_record(start,{ActionType::Play,0,0,-1,GuardianStar::None,true},log).accepted);
            CHECK(apply_and_record(start,{ActionType::ChangePosition,0,0},log).accepted);
            CHECK(apply_and_record(start,{ActionType::EndTurn,0},log).accepted);
            for (int cpu:{15,37}) {
                RetailFreeDuelSession s;
                s.match=start;
                s.opponent_id=cache.opponents()[cpu-1].id;
                auto move=choose_retail_deterministic_action(cache,s,1);
                auto& m=*s.match;
                auto replay=log;
                CHECK(apply_and_record(m,move,replay).accepted);
                const auto& bot=m.state().players[1];
                put(move.target_index+(bot.back_row[0].empty()?1:6));
                put(1);
                put(11+(move.type==ActionType::SetMagic ? move.source_index : 0));
                for (int j=0;j<4;++j) put(0);
                for (int j=5;j<25;++j) put(cache.card(bot.deck[j])->retail_id);
                if (pos==15) {
                    CHECK(move.type==ActionType::StockMagic);
                    auto decoded=deserialize_replay(serialize_replay(replay));
                    CHECK(decoded && verify_replay(content,*decoded.value).final_state==m.state());
                }
            }
        }
        CHECK(detail::sha256(bytes)=="c31deddeecbba47e9b064948fc37c5746e4370b5a46fa88d31fbd5a2b7663c31");
    }
    {
        // Mixed all-special hands against a visible #475. The reference
        // selects a direct stock cast in 332 of these 780 positions.
        constexpr unsigned pool[]={329,349,669,661,337,348,336,686,685,684,683,682,681,690,
                                    689,688,687,675,315,321,343,340,672,350,320,653,664};
        std::uint32_t x=0x43156300U;
        std::string bytes;
        const auto put=[&](unsigned n) {
            bytes+=static_cast<char>(n&255);
            bytes+=static_cast<char>(n>>8);
        };
        int stock_casts=0;
        for (unsigned i=0;i<780;++i) {
            std::vector<unsigned> hand;
            for (int j=0;j<20;++j) {
                x=x*1103515245U+12345U;
                hand.push_back(pool[(x>>16)%std::size(pool)]);
            }
            RetailFreeDuelSession s;
            s.opponent_id=cache.opponents()[i%39].id;
            s.match=deal({475},hand);
            auto& m=*s.match;
            auto log=begin_replay(content,m);
            CHECK(apply_and_record(m,{ActionType::Play,0,0},log).accepted);
            CHECK(apply_and_record(m,{ActionType::EndTurn,0},log).accepted);
            const auto move=choose_retail_deterministic_action(cache,s,1);
            const bool stock=move.type==ActionType::StockCast || move.type==ActionType::StockMagic;
            const bool cast=move.type==ActionType::StockCast || move.type==ActionType::Cast;
            stock_casts+=move.type==ActionType::StockCast;
            CHECK(apply_and_record(m,move,log).accepted);
            put(cast ? 0 : 6);
            put(!cast);
            put(stock ? 11 : 11+move.source_index);
            for (int j=0;j<4;++j) put(0);
            for (int j=0;j<20;++j) put(cache.card(m.state().players[1].deck[j])->retail_id);
            if (stock) {
                auto replay=deserialize_replay(serialize_replay(log));
                CHECK(replay && verify_replay(content,*replay.value).final_state==m.state());
            }
        }
        CHECK(stock_casts==332);
        CHECK(detail::sha256(bytes)=="1de075f2bb585b5bf5509df1e5e40bf42f78d36332073a1a27ef68ad23c0adfc");
        auto m=deal({475},{337,337,337,337,337,315,686,675,1,337});
        CHECK(m.apply_action({ActionType::EndTurn,0}).accepted);
        const auto hash=m.state_hash();
        for (const auto n:{-1,0,4,5,6,7,8,20,40}) {
            CHECK(!m.apply_action({ActionType::StockCast,1,n}).accepted);
            CHECK(m.state_hash()==hash);
        }
        CHECK(!m.apply_action({ActionType::StockCast,1,9,0}).accepted);
        CHECK(m.state_hash()==hash);
    }
    // Read all 24 records from the user's copy, without publishing their data.
    std::ifstream file(std::string(argv[1])+"/files/DATA/WA_MRG.MRG",std::ios::binary);
    CHECK(file.seekg(0xb97800));
    for (unsigned i=0;i<24;++i) {
        unsigned r[5];
        for (auto& n:r) {
            const int lo=file.get(), hi=file.get();
            CHECK(lo>=0 && hi>=0);
            n=lo+256*hi;
        }
        auto m=deal({r[2],r[3],r[1],r[0]});
        auto log=begin_replay(content,m);
        auto play=[&](Action a){return apply_and_record(m,a,log).accepted;};
        for (unsigned j=0;j<3;++j) {
            CHECK(!m.ritual_result(id(r[0])));
            CHECK(play({ActionType::Play,0,0}));
            CHECK(play({ActionType::EndTurn,0}) && play({ActionType::EndTurn,1}));
        }
        const auto* monster=m.ritual_result(id(r[0]));
        CHECK(monster && monster->id==id(r[4]));
        const auto gs=monster->guardian_secondary;
        CHECK(gs!=GuardianStar::None);
        CHECK(play({ActionType::SetMagic,0,0,2}));
        CHECK(play({ActionType::Activate,0,2,-1,gs}));
        const auto& field=m.state().players[0].field;
        CHECK(field.size()==1 && field.front().card_id==monster->id && field.front().guardian==gs);
        CHECK(verify_replay(content,log).final_state==m.state());
    }
    {
        auto m=deal({1,1,675});
        for (int i=0;i<2;++i) {
            CHECK(m.apply_action({ActionType::Play,0,0}).accepted);
            CHECK(m.apply_action({ActionType::EndTurn,0}).accepted && m.apply_action({ActionType::EndTurn,1}).accepted);
        }
        CHECK(!m.ritual_result(id(675)));
        CHECK(m.apply_action({ActionType::Cast,0,0}).accepted);
        CHECK(m.state().players[0].field.size()==2);
    }
    // Exact boundary and a non-triggering hit on either side of each threshold.
    for (unsigned trap=681;trap<=686;++trap) {
        const unsigned limits[]{500,1000,1500,2000,3000,9999};
        for (const int delta:{0,1}) {
            const auto threshold=limits[trap-681]+delta;
            const auto found=std::find_if(cache.cards().begin(),cache.cards().end(),[&](const auto& c){
                return c.kind==CardKind::Monster && (delta ? c.attack>=threshold : c.attack==threshold);
            });
            if (trap<686) CHECK(found!=cache.cards().end());
            if (trap==686 && delta) continue;
            auto m=deal({trap},{trap==686 ? 380U : found->retail_id});
            auto log=begin_replay(content,m);
            auto play=[&](Action a){return apply_and_record(m,a,log).accepted;};
            CHECK(play({ActionType::SetMagic,0,0,4}) && play({ActionType::EndTurn,0}));
            CHECK(play({ActionType::Play,1,0}) && play({ActionType::Attack,1,0}));
            CHECK(m.state().players[1].field.empty()==!delta);
            CHECK(m.state().players[0].back_row[4].empty()==!delta);
            CHECK((m.state().players[0].life_points==8000)==!delta);
            CHECK(verify_replay(content,log).final_state==m.state());
        }
    }
    {
        auto m=deal({686,681});
        CHECK(m.apply_action({ActionType::SetMagic,0,0,0}).accepted);
        CHECK(m.apply_action({ActionType::EndTurn,0}).accepted && m.apply_action({ActionType::EndTurn,1}).accepted);
        CHECK(m.apply_action({ActionType::SetMagic,0,0,4}).accepted);
        CHECK(m.apply_action({ActionType::EndTurn,0}).accepted && m.apply_action({ActionType::Play,1,0}).accepted);
        CHECK(m.apply_action({ActionType::Attack,1,0}).accepted);
        CHECK(m.state().players[0].back_row[0]==id(686) && m.state().players[0].back_row[4].empty());
    }
    for (unsigned trap=687;trap<=690;++trap) {
        auto m=deal({trap},{1,trap==687 ? 347U : trap==688 ? 342U : 315U});
        auto log=begin_replay(content,m);
        auto play=[&](Action a){return apply_and_record(m,a,log).accepted;};
        CHECK(play({ActionType::SetMagic,0,0,1}) && play({ActionType::EndTurn,0}));
        CHECK(play({ActionType::Play,1,0}));
        if (trap==690) {
            CHECK(play({ActionType::Attack,1,0}));
            // The attack is spent on the fake trap; older duels go on (retail_versus).
            CHECK(m.state().players[0].life_points==8000 && m.state().players[1].field.front().has_attacked);
        } else {
            CHECK(play({ActionType::EndTurn,1}) && play({ActionType::EndTurn,0}));
            CHECK(play({ActionType::Cast,1,0,trap==689 ? 0 : -1}));
            CHECK(m.state().players[0].life_points==8000);
            CHECK(m.state().players[1].life_points==(trap==687 ? 7000 : trap==688 ? 3000 : 8000));
            if (trap==689) CHECK(m.state().players[1].field.front().equipment==-500);
        }
        CHECK(m.state().players[0].back_row[1].empty());
        CHECK(verify_replay(content,log).final_state==m.state());
    }
    {
        auto m=deal({348,349,669,661,329},{1,655});
        auto log=begin_replay(content,m);
        const auto& foe=m.state().players[1];
        auto play=[&](Action a){return apply_and_record(m,a,log).accepted;};
        auto pass=[&](){return play({ActionType::EndTurn,0}) && play({ActionType::EndTurn,1});};
        CHECK(play({ActionType::EndTurn,0}) && play({ActionType::Play,1,0,-1,GuardianStar::None,true}));
        CHECK(foe.field[0].face_down && play({ActionType::EndTurn,1}));
        for (int turns=3;turns>0;--turns) {
            CHECK(play({ActionType::Cast,0,0}));
            CHECK(!foe.field[0].face_down && foe.attack_lock==turns);
            CHECK(play({ActionType::EndTurn,0}));
            CHECK(!play({ActionType::Attack,1,0}));
            CHECK(play({ActionType::EndTurn,1}));
            auto replay=deserialize_replay(serialize_replay(log));
            CHECK(replay && verify_replay(content,*replay.value).final_state==m.state());
        }
        CHECK(foe.field[0].equipment==-1500);
        CHECK(play({ActionType::EndTurn,0}) && play({ActionType::Cast,1,0}));
        CHECK(!foe.field[0].equipment && play({ActionType::Attack,1,0}));
        CHECK(play({ActionType::EndTurn,1}) && play({ActionType::Cast,0,0}));
        CHECK(foe.field.empty() && pass());
    }
    std::cout<<"FM_SPECIAL_OK · 722 playable, 24 rituals, 10 traps, attack lock, replay\n";
}
