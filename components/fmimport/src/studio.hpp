#pragma once

#include <algorithm>
#include <array>
#include <atomic>
#include <cmath>
#include <complex>
#include <cstdint>
#include <functional>
#include <map>
#include <numbers>
#include <string>
#include <thread>
#include <vector>

// The remastered soundtrack. The game's driver still decides every note, its
// length, its loudness and its pitch; music.cpp hands them over as it plays.
// Here the same recordings from the private import are played with better
// means than the console's chip had:
//  - what its 4-bit packing added is taken off again. How much that was is
//    known for every block, so nothing has to be guessed;
//  - the octaves above a recording's own rate are continued from its
//    harmonics, and it is read with a long filter instead of four points;
//  - loudness moves smoothly, long notes spread a little to both sides;
//  - a hall with the measured length and strength of the chip's echo;
//  - headroom: the original overdrives its output in most songs.
// Nothing in this file comes from the game.
namespace fmimport::studio {
constexpr double pi=std::numbers::pi;
constexpr int lead=96;      // silence before a recording, for the filters
constexpr double rate=44100;

inline double bessel(double x) {
    double sum=1, term=1;
    for (int i=1;i<40;++i) { term*=x*x/(4.0*i*i); sum+=term; }
    return sum;
}
inline double kaiser(double t, double beta) { return std::abs(t)>=1?0:bessel(beta*std::sqrt(1-t*t))/bessel(beta); }
inline double sinc(double x) { return std::abs(x)<1e-9?1:std::sin(pi*x)/(pi*x); }

// A symmetrical low-pass; the cutoff is in cycles per sample.
inline std::vector<float> lowpass(double cutoff, int half) {
    std::vector<float> h(2*half+1);
    double sum=0;
    for (int i=-half;i<=half;++i) sum+=h[i+half]=float(2*cutoff*sinc(2*cutoff*i)*kaiser(double(i)/(half+1),7));
    for (auto& x:h) x=float(x/sum);
    return h;
}
inline float dot(const float* a, const float* b, int n) {
    float s[8]{};
    int i=0;
    for (;i+8<=n;i+=8) for (int j=0;j<8;++j) s[j]+=a[i+j]*b[i+j];
    for (;i<n;++i) s[0]+=a[i]*b[i];
    return s[0]+s[1]+s[2]+s[3]+s[4]+s[5]+s[6]+s[7];
}
inline std::vector<float> filtered(const std::vector<float>& x, const std::vector<float>& h) {
    const int half=int(h.size()/2), n=int(x.size());
    std::vector<float> wide(n+2*half), y(n);
    std::copy(x.begin(),x.end(),wide.begin()+half);
    for (int i=0;i<n;++i) y[i]=dot(&wide[i],h.data(),int(h.size()));
    return y;
}
inline double energy(const std::vector<float>& x) {
    double sum=0;
    for (float v:x) sum+=double(v)*v;
    return sum;
}

inline void fft(std::array<std::complex<float>,256>& a, bool back) {
    for (unsigned i=1,j=0;i<256;++i) {
        unsigned bit=128;
        for (;j&bit;bit>>=1) j^=bit;
        j^=bit;
        if (i<j) std::swap(a[i],a[j]);
    }
    static const auto turn=[] {
        std::array<std::complex<float>,128> w;
        for (int i=0;i<128;++i) w[i]=std::polar(1.0f,float(-2*pi*i/256));
        return w;
    }();
    for (unsigned size=2;size<=256;size*=2)
        for (unsigned i=0;i<256;i+=size)
            for (unsigned j=0;j<size/2;++j) {
                const auto w=back?std::conj(turn[j*256/size]):turn[j*256/size];
                const auto u=a[i+j], v=a[i+j+size/2]*w;
                a[i+j]=u+v;
                a[i+j+size/2]=u-v;
            }
}

// Take the noise of the packing off: white, with a known strength for each
// sample. The frames advance by one block, so a loop stays a loop.
inline std::vector<float> cleaned(const std::vector<float>& x, const std::vector<float>& noise) {
    constexpr int size=224, hop=28;
    static const auto window=[] {
        std::array<float,size> w;
        for (int i=0;i<size;++i) w[i]=float(std::sin(pi*(i+0.5)/size));
        return w;
    }();
    std::vector<float> y(x.size());
    std::array<float,129> before{};
    for (int from=-size+hop;from<int(x.size());from+=hop) {
        std::array<std::complex<float>,256> a{};
        double floor=0;
        for (int i=std::max(0,-from);i<size && from+i<int(x.size());++i) {
            a[i]=x[from+i]*window[i];
            floor+=double(window[i])*window[i]*noise[from+i];
        }
        fft(a,false);
        for (int k=0;k<=128;++k) {
            const float over=std::norm(a[k])/float(floor+1e-3);
            const float kept=0.85f*before[k]+0.15f*std::max(over-1,0.0f);
            const float gain=std::max(kept/(1+kept),0.2f);
            before[k]=gain*gain*over;
            a[k]*=gain;
            if (k && k<128) a[256-k]=std::conj(a[k]);
        }
        fft(a,true);
        for (int i=std::max(0,-from);i<size && from+i<int(x.size());++i) y[from+i]+=a[i].real()*window[i]/(256*4);
    }
    return y;
}

// Twice the rate, with the new octave made from the harmonics of the top one.
// It falls off as the top one does from the octave below.
inline std::vector<float> widened(const std::vector<float>& x) {
    static const auto half=lowpass(0.25,48), below=lowpass(0.228,48), quarter=lowpass(0.125,48), eighth=lowpass(0.0625,64);
    std::vector<float> up(2*x.size());
    for (std::size_t i=0;i<x.size();++i) up[2*i]=2*x[i];
    up=filtered(up,half);
    auto low=filtered(up,quarter), lower=filtered(up,eighth);
    std::vector<float> top(up.size());
    for (std::size_t i=0;i<up.size();++i) { top[i]=up[i]-low[i]; low[i]-=lower[i]; }
    const double e=energy(top), under=energy(low);
    if (e<=0 || under<=0) return up;
    std::vector<float> size(up.size());
    for (std::size_t i=0;i<up.size();++i) size[i]=top[i]*top[i];
    static const auto calm=[] { std::vector<float> h(97); for (int i=0;i<97;++i) h[i]=float((1-std::cos(2*pi*(i+1)/98))/98); return h; }();
    size=filtered(size,calm);
    for (std::size_t i=0;i<up.size();++i) top[i]=top[i]*top[i]/std::sqrt(size[i]+0.01f);
    // A little sooner than the old end, where recordings already fade.
    low=filtered(top,below);
    for (std::size_t i=0;i<up.size();++i) top[i]-=low[i];
    const double made=energy(top);
    if (made<=0) return up;
    const float gain=float(std::sqrt(e*std::min(e/under,0.35)*0.6/made));
    for (std::size_t i=0;i<up.size();++i) up[i]+=gain*top[i];
    return up;
}

// One recording of the import at its own rate, twice and four times that.
struct Recording {
    std::array<std::vector<float>,3> data;
    std::int64_t end=0, turn=0; // where the loop closes and how long it is

    Recording(const std::string& bank, unsigned start) {
        constexpr int coeff[][2] = {{0,0},{60,0},{115,-52},{98,-55},{122,-60}};
        int older=0, last=0;
        std::vector<float> x(lead), noise(lead);
        const auto unpack=[&](unsigned block) {
            const auto at=[&](unsigned i) { return unsigned(static_cast<unsigned char>(bank.at(block+i))); };
            const int filter=std::min(at(0)>>4,4u), scale=int(at(0)&15);
            const float step=4096.0f/float(1<<scale);
            for (unsigned i=0;i<28;++i) {
                int raw=int(at(2+i/2)>>((i&1)*4)&15);
                if (raw>7) raw-=16;
                const int y=std::clamp((raw*4096>>scale)+(last*coeff[filter][0]>>6)+(older*coeff[filter][1]>>6),-32768,32767);
                older=last;
                last=y;
                x.push_back(float(y));
                noise.push_back(step*step/12);
            }
            return at(1);
        };
        unsigned block=start, repeat=start, flags=0;
        do {
            if (static_cast<unsigned char>(bank.at(block+1))&4) repeat=block;
            flags=unpack(block);
            block+=16;
        } while (!(flags&1));
        const std::size_t once=x.size();
        if (flags&2) {
            turn=std::int64_t(block-repeat)/16*28;
            // The second time round is the one that goes on. Enough turns for
            // every filter to settle before it and to run on after it.
            for (unsigned b=repeat;b<block;b+=16) unpack(b);
            const int more=2+int(1024/turn);
            for (int i=0;i<2*more;++i)
                for (std::int64_t j=0;j<turn;++j) {
                    x.push_back(x[once+j]);
                    noise.push_back(noise[once+j]);
                }
            end=std::int64_t(once)-lead+turn*(1+more);
        } else {
            end=std::int64_t(once)-lead;
            x.resize(once+lead);
            noise.resize(once+lead);
        }
        data[0]=cleaned(x,noise);
        data[1]=widened(data[0]);
        data[2]=widened(data[1]);
    }
};

// The long filter, for a range of cutoffs a semitone apart.
struct Reader {
    static constexpr int phases=256, zeros=10;
    struct Table { int taps; std::vector<float> weight; };
    std::array<Table,49> tables;
    Reader() {
        for (int k=0;k<int(tables.size());++k) {
            const double cutoff=std::exp2(-k/12.0);
            const int half=(int(std::ceil(zeros/cutoff))+3)/4*4;
            auto& t=tables[k];
            t.taps=2*half;
            t.weight.resize(std::size_t(t.taps)*(phases+1));
            for (int p=0;p<=phases;++p) {
                double sum=0;
                float* w=&t.weight[std::size_t(p)*t.taps];
                for (int i=0;i<t.taps;++i) {
                    const double d=i-half+1-double(p)/phases;
                    sum+=w[i]=float(cutoff*sinc(cutoff*d)*kaiser(d/half,8));
                }
                for (int i=0;i<t.taps;++i) w[i]=float(w[i]/sum);
            }
        }
    }
    const Table& at(double ratio) const {
        return tables[ratio<=1?0:std::min(int(std::ceil(12*std::log2(ratio)-1e-6)),48)];
    }
    static float read(const Table& t, const float* x, double at) {
        const auto whole=std::int64_t(at);
        const double part=(at-double(whole))*phases;
        const int p=int(part);
        const float f=float(part-p), *w=&t.weight[std::size_t(p)*t.taps], *from=x+whole-t.taps/2+1;
        return dot(from,w,t.taps)*(1-f)+dot(from,w+t.taps,t.taps)*f;
    }
};

struct Change { std::size_t at; unsigned step; float left, right; std::uint64_t phase=0; float from_left=0, from_right=0; };
struct Note {
    static constexpr int every=8, ramp=128;
    std::size_t from=0, length=0;
    const Recording* recording=nullptr;
    bool wet=false;
    std::vector<std::uint16_t> level;
    std::vector<Change> changes;

    static float eased(std::size_t frame, const Change& c, float a, float b) {
        const auto n=frame-c.at;
        return n>=ramp?b:a+(b-a)*float(n)/ramp;
    }
    void settle() {
        for (std::size_t i=0;i<changes.size();++i) {
            auto& c=changes[i];
            if (!i) { c.from_left=c.left; c.from_right=c.right; continue; }
            const auto& b=changes[i-1];
            c.phase=b.phase+(c.at-b.at)*b.step;
            c.from_left=eased(c.at,b,b.from_left,b.left);
            c.from_right=eased(c.at,b,b.from_right,b.right);
        }
    }
    // A note that another one cuts off gets a moment to leave.
    std::size_t until() const { return from+length+(level.empty() || !level.back()?0:ramp); }
};

struct Bus { std::vector<float> left, right, wet_left, wet_right, side; };

inline void play(const Note& note, const Reader& reader, Bus& bus, std::size_t begin, std::size_t end) {
    const auto first=std::max(begin,note.from), last=std::min(end,note.until());
    if (first>=last || note.changes.empty()) return;
    const auto& r=*note.recording;
    const unsigned start=note.changes[0].step;
    const int density=start>=4096?0:start>=2048?1:2, times=1<<density;
    const float* data=r.data[density].data();
    std::size_t c=0;
    while (c+1<note.changes.size() && note.changes[c+1].at<=first) ++c;
    const auto place=[&](double phase) {
        // The chip's four points are centred on the second.
        double at=phase/4096+1;
        if (at>=double(r.end)) {
            if (!r.turn) return -1.0;
            at-=double(r.turn)*std::floor((at-double(r.end))/double(r.turn)+1);
        }
        return (at+lead)*times;
    };
    // Six hundredths of a semitone up and down, on the sides only.
    constexpr double apart=0.0035;
    const Reader::Table* table=nullptr;
    unsigned step=0;
    for (auto frame=first;frame<last;++frame) {
        while (c+1<note.changes.size() && note.changes[c+1].at<=frame) ++c;
        const auto& now=note.changes[c];
        if (now.step!=step || !table) table=&reader.at((step=now.step)*times/4096.0);
        const std::size_t age=frame-note.from;
        float level;
        if (age<note.length) {
            const std::size_t i=age/Note::every;
            const float a=note.level[i], b=i+1<note.level.size()?note.level[i+1]:a;
            level=a+(b-a)*float(age%Note::every)/Note::every;
        } else level=note.level.back()*(1-float(age-note.length)/Note::ramp);
        if (level<=0) continue;
        level/=32768;
        const double phase=double(now.phase+(frame-now.at)*now.step), at=place(phase);
        if (at<0) break;
        const float x=Reader::read(*table,data,at)*level;
        const float l=x*Note::eased(frame,now,now.from_left,now.left), q=x*Note::eased(frame,now,now.from_right,now.right);
        const auto o=frame-begin;
        bus.left[o]+=l;
        bus.right[o]+=q;
        if (note.wet) { bus.wet_left[o]+=l; bus.wet_right[o]+=q; }
        if (r.turn && (frame&1)==0) {
            const float s=(Reader::read(*table,data,place(phase*(1+apart)))-Reader::read(*table,data,place(phase*(1-apart))))*level*
                (Note::eased(frame,now,now.from_left,now.left)+Note::eased(frame,now,now.from_right,now.right))/2;
            bus.side[o]+=s;
        }
    }
}

// Seconds to a thousandth at the bottom and at the top, loudness, and how
// much the two sides differ.
struct Shape { double low=1, high=0.5, strength=0, width=1; };

// How long and how strong an echo is, by its answer to a short burst.
inline Shape measured(const std::function<std::array<double,2>(double)>& echo) {
    constexpr int size=int(rate*4), block=441;
    std::vector<double> sums[2]{std::vector<double>(size/block+1),std::vector<double>(size/block+1)};
    unsigned seed=1;
    double given=0, total=0, dull[2]{}, middle=0, sides=0;
    for (int i=0;i<size;++i) {
        double x=0;
        if (i<128) { seed=seed*1103515245+12345; x=(seed>>16&1)?6000:-6000; }
        given+=2*x*x;
        const auto y=echo(x);
        middle+=(y[0]+y[1])*(y[0]+y[1]);
        sides+=(y[0]-y[1])*(y[0]-y[1]);
        for (int s=0;s<2;++s) {
            dull[s]+=0.25*(y[s]-dull[s]); // about 2 kHz
            total+=y[s]*y[s];
            sums[0][i/block]+=dull[s]*dull[s];
            sums[1][i/block]+=(y[s]-dull[s])*(y[s]-dull[s]);
        }
    }
    Shape shape;
    shape.strength=std::sqrt(total/given);
    shape.width=std::sqrt(sides/std::max(middle,1e-9));
    for (int band=0;band<2;++band) {
        auto& s=sums[band];
        for (std::size_t i=s.size()-1;i--;) s[i]+=s[i+1];
        const auto down=[&](double part) { std::size_t i=0; while (i+1<s.size() && s[i]>s[0]*part) ++i; return double(i); };
        const double time=(down(0.00316)-down(0.316))*block/rate*3; // from -5 to -25 dB
        (band?shape.high:shape.low)=std::clamp(time,0.2,6.0);
    }
    return shape;
}

struct Hall {
    static constexpr int count=16;
    static constexpr std::array<int,count> lengths{1129,1277,1409,1531,1669,1783,1901,2029,2153,2273,2389,2531,2657,2777,2903,3049};
    std::array<std::vector<float>,count> line;
    std::array<float,count> keep{}, damp{}, dull{};
    std::array<int,count> at{};
    std::array<std::vector<float>,8> spread;
    std::array<int,8> place{};
    std::array<std::vector<float>,2> early;
    int now=0;
    float gain=1, wide=1;

    void clear() {
        for (int i=0;i<count;++i) { line[i].assign(lengths[i],0); dull[i]=0; at[i]=0; }
        static constexpr int all[]={142,107,379,277,151,113,389,283};
        for (int i=0;i<8;++i) { spread[i].assign(all[i],0); place[i]=0; }
        for (auto& e:early) e.assign(4096,0);
        now=0;
    }
    void setup(const Shape& want) {
        Shape aim=want;
        gain=wide=1;
        // Set the length by its rule, then correct it by what comes out.
        for (int turn=0;turn<3;++turn) {
            for (int i=0;i<count;++i) {
                const double low=std::pow(10,-3*lengths[i]/(aim.low*rate)), high=std::pow(10,-3*lengths[i]/(std::min(aim.high,aim.low)*rate));
                // One pole that passes `low` at the bottom and `high` at the top.
                const double q=high/low;
                damp[i]=float((1-q)/(1+q));
                keep[i]=float(low);
            }
            clear();
            const auto is=measured([&](double x) { const auto y=run(float(x),float(x)); return std::array<double,2>{y[0],y[1]}; });
            gain*=float(want.strength/std::max(is.strength,1e-9));
            wide*=float(std::clamp(want.width,0.8,2.0)/is.width);
            aim.low=std::clamp(aim.low*want.low/is.low,0.1,8.0);
            aim.high=std::clamp(aim.high*want.high/is.high,0.1,8.0);
        }
        clear();
    }
    std::array<float,2> run(float left, float right) {
        std::array<float,2> in{left,right}, out{};
        for (int s=0;s<2;++s) {
            early[s][now&4095]=in[s];
            static constexpr int taps[2][5]={{383,691,1093,1511,2017},{431,757,1019,1597,1949}};
            static constexpr float parts[]={0.42f,-0.36f,0.30f,0.25f,-0.2f};
            for (int i=0;i<5;++i) out[s]+=0.5f*parts[i]*early[(s+i)&1][(now-taps[s][i])&4095];
            float x=early[s][(now-441)&4095];
            for (int i=4*s;i<4*s+4;++i) {
                float& cell=spread[i][place[i]];
                const float g=i%4<2?0.7f:0.6f, y=cell-g*x;
                cell=x+g*y;
                x=y;
                if (++place[i]==int(spread[i].size())) place[i]=0;
            }
            in[s]=x;
        }
        ++now;
        std::array<float,count> a;
        for (int i=0;i<count;++i) {
            const float x=line[i][at[i]];
            dull[i]=x*(1-damp[i])+dull[i]*damp[i];
            a[i]=dull[i]*keep[i];
            out[0]+=(i&2?-x:x)*(i&1?0.35f:0.1f);
            out[1]+=(i&4?-x:x)*(i&1?0.1f:0.35f);
        }
        for (int size=1;size<count;size*=2)
            for (int i=0;i<count;i+=2*size)
                for (int j=i;j<i+size;++j) { const float u=a[j], v=a[j+size]; a[j]=u+v; a[j+size]=u-v; }
        for (int i=0;i<count;++i) {
            line[i][at[i]]=a[i]*0.25f+in[i&1]*0.5f;
            if (++at[i]==lengths[i]) at[i]=0;
        }
        const float middle=(out[0]+out[1])*0.5f*gain, side=(out[0]-out[1])*0.5f*gain*wide;
        return {middle+side,middle-side};
    }
};

struct Biquad {
    double b0=1, b1=0, b2=0, a1=0, a2=0, x1=0, x2=0, y1=0, y2=0;
    double run(double x) {
        const double y=b0*x+b1*x1+b2*x2-a1*y1-a2*y2;
        x2=x1; x1=x; y2=y1; y1=y;
        return y;
    }
    static Biquad high(double hz, double q) {
        const double w=2*pi*hz/rate, a=std::sin(w)/(2*q), c=std::cos(w), n=1+a;
        return {(1+c)/2/n,-(1+c)/n,(1+c)/2/n,-2*c/n,(1-a)/n};
    }
    static Biquad low(double hz, double q) {
        const double w=2*pi*hz/rate, a=std::sin(w)/(2*q), c=std::cos(w), n=1+a;
        return {(1-c)/2/n,(1-c)/n,(1-c)/2/n,-2*c/n,(1-a)/n};
    }
    static Biquad shelf(double hz, double db, bool top) {
        const double g=std::pow(10,db/40), w=2*pi*hz/rate, c=top?-std::cos(w):std::cos(w), r=std::sqrt(g)*std::sin(w)*std::sqrt(2.0);
        const double n=(g+1)+(g-1)*c+r, s=top?-1:1;
        return {g*((g+1)-(g-1)*c+r)/n,s*2*g*((g-1)-(g+1)*c)/n,g*((g+1)-(g-1)*c-r)/n,-s*2*((g-1)+(g+1)*c)/n,((g+1)+(g-1)*c-r)/n};
    }
};

// Loudness as an ear takes it: less of the bottom, more of the presence.
struct Ear {
    std::array<Biquad,2> low{Biquad::high(60,0.7),Biquad::high(60,0.7)}, top{Biquad::shelf(1700,4,true),Biquad::shelf(1700,4,true)};
    double sum=0, middle=0, sides=0;
    double width() const { return middle>0?std::sqrt(sides/middle):0; }
    void hear(double l, double r) {
        const double a=top[0].run(low[0].run(l)), b=top[1].run(low[1].run(r));
        sum+=a*a+b*b;
        middle+=(a+b)*(a+b);
        sides+=(a-b)*(a-b);
    }
};

class Session {
    const std::string& bank;
    std::map<unsigned,Recording> recordings;
    std::vector<Note> notes;
    std::array<int,20> playing;
    std::vector<std::pair<std::size_t,double>> depths;
    Hall hall;
    bool room=false;

public:
    explicit Session(const std::string& bytes):bank(bytes) { playing.fill(-1); }

    void begin(unsigned voice, std::size_t frame, unsigned start, bool wet) {
        auto found=recordings.find(start);
        if (found==recordings.end()) found=recordings.emplace(std::piecewise_construct,std::forward_as_tuple(start),std::forward_as_tuple(bank,start)).first;
        Note note;
        note.from=frame;
        note.recording=&found->second;
        note.wet=wet;
        playing[voice]=int(notes.size());
        notes.push_back(std::move(note));
    }
    void follow(unsigned voice, std::size_t frame, int level, unsigned step, int left, int right) {
        auto& note=notes[std::size_t(playing[voice])];
        const float l=float(left)/32768, r=float(right)/32768;
        if (note.changes.empty() || note.changes.back().step!=step || note.changes.back().left!=l || note.changes.back().right!=r)
            note.changes.push_back({frame,step,l,r});
        if ((frame-note.from)%Note::every==0) note.level.push_back(std::uint16_t(level));
        note.length=frame-note.from+1;
    }
    void echo(const Shape& shape) { hall.setup(shape); room=true; }
    void depth(std::size_t frame, double part) { depths.push_back({frame,part}); }

    std::vector<std::int16_t> finish(const std::vector<std::int16_t>& original, std::size_t loop) {
        static const Reader reader;
        constexpr std::size_t chunk=22050;
        const std::size_t frames=original.size()/2, chunks=(frames+chunk-1)/chunk;
        for (auto& note:notes) note.settle();
        std::vector<std::vector<const Note*>> due(chunks);
        for (const auto& note:notes)
            for (std::size_t c=note.from/chunk;c<chunks && c*chunk<note.until();++c) due[c].push_back(&note);
        const std::size_t workers=std::clamp(std::thread::hardware_concurrency(),1u,8u);
        std::vector<Bus> buses(4*workers);
        std::vector<float> mix(2*frames);
        Ear before, after;
        std::array<Biquad,4> thin{Biquad::high(250,0.7),Biquad::high(250,0.7),Biquad::low(8500,0.54),Biquad::low(8500,1.3)};
        std::array<Biquad,2> warm{Biquad::shelf(110,1.5,false),Biquad::shelf(110,1.5,false)};
        double wet=0;
        std::size_t next=0;
        for (std::size_t from=0;from<chunks;from+=buses.size()) {
            const std::size_t some=std::min(buses.size(),chunks-from);
            std::atomic<std::size_t> todo{0};
            const auto work=[&] {
                for (std::size_t i;(i=todo++)<some;) {
                    auto& bus=buses[i];
                    for (auto* v:{&bus.left,&bus.right,&bus.wet_left,&bus.wet_right,&bus.side}) v->assign(chunk,0);
                    const std::size_t begin=(from+i)*chunk;
                    for (const auto* note:due[from+i]) play(*note,reader,bus,begin,std::min(begin+chunk,frames));
                }
            };
            std::vector<std::thread> threads;
            for (std::size_t i=1;i<std::min(workers,some);++i) threads.emplace_back(work);
            work();
            for (auto& t:threads) t.join();
            for (std::size_t i=0;i<some;++i) {
                const auto& bus=buses[i];
                const std::size_t begin=(from+i)*chunk;
                for (std::size_t j=0;j<chunk && begin+j<frames;++j) {
                    const std::size_t frame=begin+j;
                    while (next<depths.size() && depths[next].first<=frame) ++next;
                    if (next) wet+=(depths[next-1].second-wet)*0.002;
                    // Every other sample of the sides was left out.
                    double side=0.22*bus.side[j];
                    for (auto& t:thin) side=t.run(side);
                    double l=bus.left[j]+side, r=bus.right[j]-side;
                    if (room) {
                        const auto e=hall.run(bus.wet_left[j],bus.wet_right[j]);
                        l+=e[0]*wet;
                        r+=e[1]*wet;
                    }
                    l=warm[0].run(l);
                    r=warm[1].run(r);
                    mix[2*frame]=float(l);
                    mix[2*frame+1]=float(r);
                    after.hear(l,r);
                    before.hear(original[2*frame],original[2*frame+1]);
                }
            }
        }
        // A hall answers from everywhere, so some of the width is lost. Give
        // it back, and a little more.
        const double wide=std::clamp(1.15*before.width()/std::max(after.width(),1e-6),1.0,1.6);
        for (std::size_t i=0;i<frames;++i) {
            const float middle=(mix[2*i]+mix[2*i+1])/2, side=(mix[2*i]-mix[2*i+1])/2*float(wide);
            mix[2*i]=middle+side;
            mix[2*i+1]=middle-side;
        }
        // Go over to what came before the loop when it was played first, so
        // that it closes without a seam.
        constexpr std::size_t over=2048;
        if (loop>over && frames>loop+over)
            for (std::size_t i=0;i<2*over;++i) {
                const float part=float(i/2+1)/over;
                auto& x=mix[2*(frames-over)+i];
                x+=(mix[2*(loop-over)+i]-x)*part;
            }
        return mastered(mix,after.sum>0?std::sqrt(before.sum/after.sum):1);
    }

private:
    // As loud as the original, without its overload: peaks are eased down
    // before they arrive.
    static std::vector<std::int16_t> mastered(const std::vector<float>& mix, double gain) {
        constexpr std::size_t ahead=96;
        constexpr double most=32000;
        const std::size_t frames=mix.size()/2;
        std::vector<float> need(frames+ahead,1);
        for (std::size_t i=0;i<frames;++i) {
            const double peak=gain*std::max(std::abs(mix[2*i]),std::abs(mix[2*i+1]));
            if (peak>most) need[i]=float(most/peak);
        }
        // The least of the next `ahead` samples, then its running mean.
        std::vector<float> least(frames+ahead,1);
        std::vector<std::size_t> queue;
        std::size_t head=0;
        for (std::size_t i=0;i<frames+ahead;++i) {
            while (queue.size()>head && need[queue.back()]>=need[i]) queue.pop_back();
            queue.push_back(i);
            if (queue[head]+ahead<=i) ++head;
            if (i+1>=ahead) least[i+1-ahead]=need[queue[head]];
        }
        std::vector<std::int16_t> out(mix.size());
        std::array<double,ahead> recent;
        recent.fill(1);
        double held=1, sum=ahead;
        std::uint32_t seed=1;
        const auto noise=[&] { seed^=seed<<13; seed^=seed>>17; seed^=seed<<5; return seed/4294967296.0; };
        for (std::size_t i=0;i<frames;++i) {
            held=std::min<double>(least[i],held+(1-held)*0.0003);
            sum+=held-recent[i%ahead];
            recent[i%ahead]=held;
            const double now=gain*sum/ahead;
            for (int s=0;s<2;++s)
                out[2*i+s]=std::int16_t(std::clamp(std::floor(mix[2*i+s]*now+noise()+noise()-0.5),-32768.0,32767.0));
        }
        return out;
    }
};
} // namespace fmimport::studio
