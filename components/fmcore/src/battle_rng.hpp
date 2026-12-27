#pragma once
#include "fmcore/fmcore.hpp"

#include <algorithm>
#include <array>
#include <cstdlib>

namespace fmcore::detail {

// 8014a06c: before the blow, 32 symbols of the stronger guardian star and 48
// sparks fly to the middle of its card. A spark takes two draws in every
// field for its picture, and how long it lives depends on where it starts.
inline unsigned star_rng(PsxRng& rng) {
    struct Mote { int x=0, y=0, dx=0, dy=0, light=1; bool full=false; };
    const auto delta=[&] {
        const int first=static_cast<int>(rng.rand15());
        return (first-static_cast<int>(rng.rand15()))%4096;
    };
    const auto scatter=[&](auto& motes) {
        for (auto& mote:motes) {
            mote.x=160*delta()/4096;
            mote.y=160*delta()/4096;
            mote.dx=-mote.x/16;
            mote.dy=-mote.y/16;
        }
    };
    std::array<Mote,32> symbols;
    std::array<Mote,48> sparks;
    scatter(symbols);
    scatter(sparks);
    for (unsigned i=0;i<16*3;++i) (void)delta();
    const auto fly=[](Mote& mote) {
        if (std::abs(mote.x)<=16 && std::abs(mote.y)<=16) return false;
        mote.x+=mote.dx;
        mote.y+=mote.dy;
        return true;
    };
    // Blue is the last channel to go out: red and green end at 176.
    const auto dim=[](int light) { return light>16 ? light-15 : 0; };
    const auto grow=[](int light, int step) { return light<256-step ? light+step : 255; };
    int glow=1;
    bool ends=false;
    unsigned steps=0;
    do {
        ++steps;
        for (std::size_t i=0;i<std::min<std::size_t>(symbols.size(),2*steps);++i) {
            auto& mote=symbols[i];
            if (!mote.light) continue;
            if (!fly(mote) && i+1==symbols.size()) ends=true;
            if (mote.full) mote.light=dim(mote.light);
            else mote.full=(mote.light=grow(mote.light,47))==255;
        }
        for (std::size_t i=0;i<std::min<std::size_t>(sparks.size(),3*steps);++i) {
            auto& mote=sparks[i];
            if (!mote.light) continue;
            (void)rng.rand15();
            (void)rng.rand15();
            mote.light=fly(mote) ? grow(mote.light,15) : dim(mote.light);
        }
        if (glow) glow=ends ? dim(glow) : grow(glow,15);
    } while (symbols.back().light || glow);
    return steps;
}

// SLUS_014.11, regular card view. Run the particle emitters' random
// decisions in field order even if the client skips the animation.
inline void battle_rng(PsxRng& rng, const Action& action, const std::vector<Event>& events, bool stars = true) {
    if (action.type!=ActionType::Attack) return;
    unsigned destroyed=0;
    int damage=0;
    bool returned=false;
    for (const auto& event:events) {
        if (event.type==EventType::MonsterDestroyed) {
            if (event.detail=="trap") return;
            ++destroyed;
        }
        if (event.type==EventType::LifePointsChanged) {
            damage=-event.value;
            returned=event.actor==action.actor;
        }
    }
    const auto advance=[&](unsigned count) {
        for (unsigned i=0;i<count;++i) (void)rng.rand15();
    };
    const auto impact=[&](bool rays, unsigned shake, bool burns) {
        // 32 or 64 sparks: two UV draws per spark per field. Initial
        // velocities take six draws each, then 64 triples of angles.
        advance((rays ? 768+128*32 : 576+64*32)+2*shake);
        if (!burns) return;
        // 8014ab14 sets up 5 emitters with 7 particles each; 8014b230
        // releases the next one on a zero roll, shrinking the modulus
        // after every miss. Interleaving matters for the following turn.
        advance(5*7*4);
        struct Emitter { unsigned remaining=7, window=4; };
        Emitter groups[5];
        for (unsigned pending=35;pending;) {
            for (auto& group:groups) {
                if (!group.remaining) continue;
                if (rng.rand15()%group.window==0) {
                    group.window=4;
                    --group.remaining;
                    --pending;
                } else --group.window;
            }
        }
    };
    if (stars && std::any_of(events.begin(),events.end(),
            [](const Event& event) { return event.star!=GuardianStar::None; })) (void)star_rng(rng);
    if (returned) impact(true,0,false);
    if (damage || action.target_index<0)
        impact(damage>=1000,destroyed ? 46 : 0,destroyed!=0);
    else if (!destroyed) impact(true,0,false);
    else for (unsigned i=0;i<destroyed;++i) impact(true,31,true);
}

} // namespace fmcore::detail
