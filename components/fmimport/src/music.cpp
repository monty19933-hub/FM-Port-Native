#include "fmimport/music.hpp"
#include "fmimport/importer.hpp"
#include "studio.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <memory>
#include <numbers>
#include <stdexcept>
#include <vector>

// Plays a sequence the way the supplied game does: its own 20-voice driver on
// a timer, and the integer arithmetic of the console's sound chip. The rules
// were read from the driver in the supplied program and compared with the
// registers it writes. Samples, notes, instruments and echo settings come
// from the private import; none of them are in this file.
namespace fmimport {
namespace {
constexpr unsigned rate = 44100;
constexpr auto bank_hash = "69f43b469272079701e62ff45b99061f5bdf321b9032406e051b4d0b0c3b3c39";
constexpr auto program_hash = "84a54ed74f3d0edd6d81380839f7e4ef5bfb21ecea18be9a062bd6bfa5a45c88";
constexpr unsigned echo_presets = 0x83990, echo_areas = 0x83918;

void require(bool ok) {
    if (!ok) throw std::runtime_error("invalid or unsupported SD_BGM music bank");
}

// Verify the same bytes we actually interpret. No dependency on a live disc,
// runtime snapshots, ROM routines, BIOS or synthesizer provided by the OS.
struct Bank {
    std::string bytes;
    Bank(const std::filesystem::path& path, std::size_t size, const char* hash) {
        std::ifstream in(path,std::ios::binary);
        bytes.resize(size);
        require(bool(in.read(bytes.data(),std::streamsize(size))) && in.peek()==EOF &&
                sha256_string(bytes)==hash);
    }
    unsigned operator[](unsigned p) const { return static_cast<unsigned char>(bytes.at(p)); }
    unsigned word(unsigned p) const { return (*this)[p]+256*(*this)[p+1]; }
    unsigned tempo(unsigned p) const { return (*this)[p]*65536+(*this)[p+1]*256+(*this)[p+2]; }
};

int limit(int x) { return std::clamp(x,-32768,32767); }

// Four-point interpolation. The weights follow from a windowed sine whose
// four taps always add up to 0x7f80.
const std::array<int,512>& weights() {
    static const auto table = [] {
        std::array<double,512> raw{};
        double sum=0;
        for (int n=0;n<512;++n) {
            const double k=n+0.5, pi=std::numbers::pi;
            const double window=1+(std::cos(pi*k*2/1023)-1)*0.5+(std::cos(pi*k*4/1023)-1)*0.08;
            sum+=raw[511-n]=std::sin(pi*k*2.048/1024)*window/k;
        }
        std::array<int,512> out{};
        for (auto& x:raw) x*=0x7f80*128/sum;
        for (int i=0;i<128;++i) {
            const int at[]={i,i+256,511-i,255-i};
            double four=0;
            for (int j:at) four+=raw[j];
            for (int j:at) out[j]=int(std::lround(raw[j]-(four-0x7f80)/4));
        }
        return out;
    }();
    return table;
}

// One step of a volume envelope: a 7-bit rate, straight or curved.
struct Envelope {
    enum Phase { attack, decay, sustain, release };
    int level=0, wait=0;
    Phase phase=release;
    unsigned lower=0, upper=0;

    void start(unsigned a, unsigned b) { lower=a; upper=b; level=wait=0; phase=attack; }
    void stop() { phase=release; wait=0; }
    void run() {
        int speed=0;
        bool curved=false, falling=true;
        switch (phase) {
        case attack: speed=(lower>>8)&127; curved=lower>>15; falling=false; break;
        case decay: speed=int((lower>>4)&15)*4; curved=true; break;
        case sustain: speed=(upper>>6)&127; curved=upper>>15; falling=(upper>>14)&1; break;
        case release: speed=int(upper&31)*4; curved=(upper>>5)&1; break;
        }
        int step=7-(speed&3), pace=0x8000;
        if (falling) step=~step;
        if (speed<44) step=step*(1<<((47-speed)>>2));
        if (speed>=48) pace>>=(speed-44)>>2;
        if (curved && falling) step=(level*step)>>15;
        else if (curved && level>=0x6000) {
            if (speed<40) step>>=2;
            else if (speed>=44) pace>>=2;
            else { step>>=1; pace>>=1; }
        }
        if (!pace && speed<127) pace=1;
        wait+=pace;
        if (!(wait&0x8000)) return;
        wait=0;
        level+=step;
        if (phase==attack && (level<0 || level>=0x7fff)) { level=0x7fff; phase=decay; }
        else if (level<0 || level>0x7fff) level=falling?0:0x7fff;
        if (phase==decay && level<int((lower&15)+1)*0x800) phase=sustain;
    }
};

struct Voice {
    // The chip
    const Bank* bank=nullptr;
    unsigned block=0, repeat=0, step=0, position=0;
    std::array<int,31> pcm{}; // the last three of the block before, then 28
    int older=0, last=0;
    bool looped=false, wet=false, sounding=false;
    Envelope envelope;
    int left=0, right=0;
    // The driver
    unsigned channel=none, note=0, velocity=0, center=0, shift=0, up=0, down=0;
    unsigned volume=0, tone_volume=0, pan=0, tone_pan=0, age=0, busy=0;
    int bend=64;
    bool pressed=false;
    static constexpr unsigned none=99;

    void decode() {
        constexpr int coeff[][2] = {{0,0},{60,0},{115,-52},{98,-55},{122,-60}};
        std::copy(pcm.end()-3,pcm.end(),pcm.begin());
        const auto filter=(*bank)[block]>>4, scale=(*bank)[block]&15, flags=(*bank)[block+1];
        require(filter<5 && scale<=12);
        if (flags&4) repeat=block;
        for (unsigned i=0;i<28;++i) {
            int raw=int((*bank)[block+2+i/2]>>((i&1)*4)&15);
            if (raw>7) raw-=16;
            const int x=limit((raw*4096>>scale)+(last*coeff[filter][0]>>6)+(older*coeff[filter][1]>>6));
            older=last;
            pcm[3+i]=last=x;
        }
        if (flags&1) {
            block=repeat;
            looped=true;
            if (!(flags&2)) { envelope.level=0; envelope.stop(); }
        } else block+=16;
    }
    void key_on(const Bank& source, unsigned start, unsigned a, unsigned b) {
        bank=&source;
        block=repeat=start;
        position=3<<12;
        older=last=0;
        pcm.fill(0);
        looped=false;
        sounding=true;
        envelope.start(a,b);
        decode();
    }
    int render() {
        const auto& w=weights();
        const unsigned at=position>>12, f=(position>>4)&255;
        const int x=(pcm[at]*w[255-f]>>15)+(pcm[at+1]*w[511-f]>>15)+
                    (pcm[at+2]*w[256+f]>>15)+(pcm[at+3]*w[f]>>15);
        const int out=x*envelope.level>>15;
        envelope.run();
        position+=step;
        if (position>=28u<<12) {
            position-=28u<<12;
            decode();
        }
        if (!envelope.level && envelope.phase==Envelope::release) sounding=false;
        return out;
    }
};

// The chip's echo unit, at half the output rate with a 39-tap filter.
struct Echo {
    std::array<int,32> set{};
    std::vector<std::int16_t> area;
    unsigned at=0;
    std::array<std::array<int,64>,2> in{}, out{};
    unsigned clock=0;
    int depth=0;

    static int taps(const std::array<int,64>& line, unsigned end) {
        static constexpr int half[]={-1,2,-10,35,-103,266,-616,1332,-2960,10246};
        int sum=0x4000*line[(end-19)&63];
        for (unsigned i=0;i<10;++i) sum+=half[i]*(line[(end-2*i)&63]+line[(end-38+2*i)&63]);
        return sum>>15;
    }
    void setup(const Bank& program, unsigned kind) {
        require(kind<10);
        area.clear();
        if (!kind) return;
        for (unsigned i=0;i<32;++i) {
            set[i]=int(program.word(echo_presets+68*(kind-1)+2*i));
            // Addresses count in 8 bytes; volumes are signed.
            const bool address=i<2 || (i>=10 && i<30);
            set[i]=address?set[i]*4:int(std::int16_t(set[i]));
        }
        area.assign((0x10000-program.word(echo_areas+4*kind))*4,0);
        at=0;
    }
    std::int16_t& cell(int offset) { return area[(at+unsigned(offset)+unsigned(area.size()))%unsigned(area.size())]; }
    static int scale(int a,int b) { return a*b>>15; }

    void unit(int side,int input) {
        const auto wall=[&](int store,int from) {
            const int before=cell(set[store]-1);
            const int fed=limit(scale(input,set[30+side])+scale(cell(set[from]),set[7]));
            cell(set[store])=std::int16_t(limit(before+scale(fed-before,set[2])));
        };
        wall(10+side,16+side);
        wall(18+side,25-side);
        int x=0;
        for (int i:{0,1,2,3}) x+=scale(cell(set[std::array{12,14,20,22}[i]+side]),set[3+i]);
        x=limit(x);
        for (int i:{0,1}) {
            const int store=set[26+2*i+side], gain=set[8+i];
            const int late=cell(store-set[i]);
            x=limit(x-scale(late,gain));
            cell(store)=std::int16_t(x);
            x=limit(scale(x,gain)+late);
        }
        out[side][clock&63]=x*2;
    }
    void run(std::array<int,2>& mix, const std::array<int,2>& wet) {
        if (area.empty()) return;
        for (int side:{0,1}) {
            in[side][clock&63]=limit(wet[side]);
            out[side][clock&63]=0;
        }
        const int side=int(clock&1);
        unit(side,limit(taps(in[side],clock)));
        if (side) at=(at+1)%unsigned(area.size());
        for (int i:{0,1}) mix[i]+=limit(taps(out[i],clock))*depth>>15;
        ++clock;
    }
};

struct Tone {
    unsigned start, low, high, down, up, attack, release, center, shift, volume, pan;
    bool reverb;
};
struct Instrument { unsigned volume=0, pan=64; std::vector<Tone> tones; };
struct Channel {
    unsigned program=0, volume=127, expression=127, pan=64, bend=64;
    unsigned most=0, used=0, echo=0, parameter=0, mark=0;
};

struct Song {
    const Bank& bank;
    const Bank& program;
    std::array<Instrument,128> instruments;
    std::array<Channel,16> channels;
    std::array<Voice,20> voices;
    Echo echo;
    std::vector<std::int16_t> mix;
    MusicInfo info;
    unsigned position=0, end=0, status=0, level=127;
    unsigned back=0, passes=0;
    std::vector<std::size_t> turns;
    bool finished=false;
    static constexpr unsigned loudness=150; // of 128, set once by the game
    static constexpr int note_time=3;     // output samples
    std::unique_ptr<studio::Session> remaster;

    Song(const Bank& b, const Bank& p, unsigned id):bank(b),program(p) {
        require(id<57);
        const auto samples=bank.word(8*id+2)*2048;
        const auto h=samples+bank[8*id]*2048, vh=h+80;
        const auto sequence=vh+bank.word(h+4);
        require(bank.word(h)==id && bank.bytes.compare(vh,4,"pBAV")==0 &&
                bank.bytes.compare(sequence,4,"pQES")==0 && bank[vh+24]==127 && bank[vh+25]==64);
        std::vector<unsigned> starts{0};
        auto at=samples;
        for (unsigned i=1; i<=bank.word(vh+22); ++i) {
            starts.push_back(at);
            at+=bank.word(sequence-512+i*2)*8;
            require(at<=h);
        }
        unsigned group=vh+0x820;
        for (unsigned i=0; i<128; ++i) {
            const unsigned k=vh+32+i*16;
            if (!bank[k]) continue;
            instruments[i].volume=bank[k+1];
            instruments[i].pan=bank[k+4];
            for (unsigned j=0;j<bank[k];++j) {
                const unsigned t=group+j*32, sample=bank.word(t+22);
                require(sample>0 && sample<starts.size() && bank.word(t+20)==i);
                instruments[i].tones.push_back({starts[sample],bank[t+6],bank[t+7],bank[t+12],bank[t+13],
                    bank.word(t+16),bank.word(t+18),bank[t+4],bank[t+5],bank[t+2],bank[t+3],bool(bank[t+1]&4)});
            }
            group+=512;
        }
        require(group+512==sequence && bank[sequence+8]*256+bank[sequence+9]==480);
        end=sequence+bank.word(h+18);
        position=sequence+15;
        pace=speed(bank.tempo(sequence+10));
        clock=pace;
    }

    // Whole beats per minute, then hundredths of the timer's 115.
    static unsigned speed(unsigned tempo) { return std::min(60000000/tempo*100/115,255u); }

    void loudness_of(Voice& v) {
        const auto& c=channels[v.channel];
        const int pan=std::clamp(int(64+v.pan+v.tone_pan+c.pan)-192,0,127);
        int x=int(127*level*c.expression*c.volume)>>14;
        x=x*int(v.volume)*int(v.tone_volume)>>14;
        int l=x, r=x;
        if (pan<64) r=pan*2*x>>7;
        if (pan>64) l=(64-(pan&63))*2*x>>7;
        for (int* side:{&l,&r}) {
            *side=(*side*127>>7)*int(v.velocity)>>7;
            *side=*side*int(loudness)>>7;
            // Fifteen bits with a sign, as the chip takes them.
            *side=std::int16_t(*side*2);
        }
        v.left=l;
        v.right=r;
    }
    void pitch_of(Voice& v) {
        const int b=v.bend;
        const int turn=b<64?-(64-b)*2*int(v.down):b>64?(b-63)*2*int(v.up):0;
        const int at=int(v.note)*128+turn, fine=(at&127)+int(v.shift);
        int key=(at>>7)+(fine>>7)-int(v.center), octave=0;
        while (key<0) { key+=12; --octave; }
        while (key>11) { key-=12; ++octave; }
        const int base=int(4096*std::exp2((key*128+(fine&127))/1536.0));
        v.step=unsigned(std::min(octave<0?base>>-octave:base<<octave,0x3fff));
    }
    void leave(Voice& v) {
        if (v.channel<16 && channels[v.channel].used) --channels[v.channel].used;
    }
    void key_off(Voice& v) {
        if (v.channel>=16) return;
        v.envelope.stop();
        v.pressed=false;
    }
    Voice* find(unsigned channel, unsigned note) {
        for (auto& v:voices) if (v.channel==Voice::none) return &v;
        for (auto& v:voices) if (!v.busy) return &v;
        for (auto& v:voices) if (v.channel==channel && v.note==note) return &v;
        Voice* old=nullptr;
        for (auto& v:voices) if (v.age<(old?old->age:0xffffu)) old=&v;
        return old;
    }
    void note_on(unsigned channel, unsigned note, unsigned velocity) {
        auto& c=channels[channel];
        const auto& instrument=instruments[c.program];
        for (const auto& tone:instrument.tones) {
            if (note<tone.low || note>tone.high) continue;
            Voice* v=nullptr;
            if (c.most && c.used>=c.most) {
                unsigned age=0xffff;
                for (auto& x:voices) if (x.age<=age && x.channel==channel && x.busy) { v=&x; age=x.age; }
            }
            if (!v) {
                if (!(v=find(channel,note))) continue;
                leave(*v);
                if (c.used<15) ++c.used;
            }
            v->channel=channel;
            v->note=note;
            v->velocity=velocity;
            v->center=tone.center;
            v->shift=tone.shift;
            v->up=tone.up;
            v->down=tone.down;
            v->volume=instrument.volume;
            v->tone_volume=tone.volume;
            v->pan=instrument.pan;
            v->tone_pan=tone.pan;
            v->age=0xffff;
            v->busy=1;
            v->pressed=true;
            v->bend=int(c.bend);
            v->wet=c.echo?c.echo!=1:tone.reverb;
            loudness_of(*v);
            pitch_of(*v);
            v->key_on(bank,tone.start,tone.attack,tone.release);
            if (remaster) remaster->begin(unsigned(v-voices.data()),mix.size()/2,tone.start,v->wet);
            ++info.notes;
            // Starting a note takes the processor a moment, so chords spread.
            for (int i=0;i<note_time;++i) sample();
        }
    }
    void control(unsigned channel, unsigned a, unsigned b) {
        auto& c=channels[channel];
        const auto update=[&](bool all) {
            for (auto& v:voices)
                if (v.channel<16 && (all || (v.channel==channel && v.busy))) loudness_of(v);
        };
        switch(a) {
        case 6:
            if (c.mark==20) passes=b;
            else if (c.mark!=30) {
                if (c.parameter==15) {
                    echo.setup(program,b);
                    if (remaster) remaster->echo(answer());
                }
                if (c.parameter==16) {
                    echo.depth=int(b)*256;
                    if (remaster) remaster->depth(mix.size()/2,echo.depth/32768.0);
                }
            }
            break;
        case 7: c.volume=b; update(false); break;
        case 10: c.pan=std::max(b,1u); update(false); break;
        case 11: c.expression=b; update(false); break;
        case 30: level=b; update(true); break;
        case 48: c.most=b&15; break;
        case 91: c.echo=b; break;
        case 98: c.parameter=b; break;
        case 99:
            c.mark=b;
            if (b==20) { passes=127; back=position; }
            if (b==30 && passes) {
                if (passes<127) --passes;
                position=back;
                turns.push_back(mix.size()/2);
            }
            break;
        }
    }
    unsigned byte() { require(position<end); return bank[position++]; }
    void event() {
        if (bank[position]>=128) status=byte();
        const auto a=byte(), channel=status&15;
        if (status==255) {
            if (a==47) { finished=true; return; }
            require(a==81);
            pace=speed(bank.tempo(position));
            clock=pace;
            position+=3;
            return;
        }
        const auto b=(status>>4)==12?0:byte();
        require(a<128 && b<128);
        switch (status>>4) {
        case 9:
            if (b) note_on(channel,a,b);
            else for (auto& v:voices) if (v.channel==channel && v.note==a) key_off(v);
            break;
        case 11: control(channel,a,b); break;
        case 12: channels[channel].program=a; break;
        case 14: channels[channel].bend=b; break;
        default: require(false);
        }
    }

    // The driver counts a quarter of the file's ticks and carries the rest.
    unsigned pace=0, clock=0, wait=0, rest=0;
    void delay() {
        unsigned n=0;
        for (unsigned j=0;;++j) {
            require(j<4);
            const auto x=byte();
            n=n*128+(x&127);
            if (x<128) break;
        }
        wait=0;
        if (n) {
            n+=rest;
            rest=n&3;
            wait=n>>2;
        }
    }
    void tick() {
        clock+=pace;
        if (finished || clock<256) return;
        clock&=255;
        while (!wait) {
            event();
            if (finished) return;
            delay();
        }
        --wait;
    }
    // Eight steps for each interrupt of the timer, then the voices.
    void interrupt() {
        for (int i=0;i<8;++i) tick();
        for (auto& v:voices) if (v.age) --v.age;
        for (auto& v:voices) {
            if (v.channel<16 && v.bend!=int(channels[v.channel].bend)) {
                v.bend=int(channels[v.channel].bend);
                pitch_of(v);
            }
            if (v.envelope.level || !v.busy) continue;
            if (!v.pressed) {
                leave(v);
                v.busy=v.age=0;
                v.channel=Voice::none;
            } else if (v.busy>1) key_off(v);
            else ++v.busy;
        }
    }

    void sample() {
        std::array<int,2> dry{}, wet{};
        for (auto& v:voices) {
            if (!v.sounding) continue;
            if (remaster) remaster->follow(unsigned(&v-voices.data()),mix.size()/2,v.envelope.level,v.step,v.left,v.right);
            const int x=v.render(), l=x*v.left>>15, r=x*v.right>>15;
            dry[0]+=l;
            dry[1]+=r;
            if (v.wet) { wet[0]+=l; wet[1]+=r; }
        }
        echo.run(dry,wet);
        for (int i:{0,1}) mix.push_back(std::int16_t(limit(limit(dry[i])*0x7ffe>>15)));
    }

    // What the chip's echo makes of a short burst, at full depth.
    studio::Shape answer() const {
        auto copy=echo;
        copy.depth=0x7fff;
        return studio::measured([&](double x) {
            std::array<int,2> out{};
            copy.run(out,{int(x),int(x)});
            return std::array<double,2>{double(out[0]),double(out[1])};
        });
    }

    void render() {
        // The timer fires every 0xe000 * 8 of the processor's 33.8688 MHz.
        constexpr std::size_t period=0xe000*8, tick_length=768;
        delay();
        std::size_t quiet=0;
        for (std::size_t n=1;;++n) {
            interrupt();
            if (turns.size()==2) break;
            const auto target=(n*period+tick_length-1)/tick_length;
            require(target<=rate*400u);
            const auto from=mix.size();
            while (mix.size()/2<target) sample();
            if (!finished) continue;
            const bool silent=std::all_of(mix.begin()+std::ptrdiff_t(from),mix.end(),[](int x){return std::abs(x)<4;});
            quiet=silent?quiet+1:0;
            if (quiet>8 || n>stop) break;
            if (!stop_set) { stop=n+650; stop_set=true; }
        }
        if (!turns.empty()) mix.resize(2*turns.back());
        require(info.notes>0 && !mix.empty());
        info.frames=unsigned(mix.size()/2);
        if (!turns.empty()) {
            // The second time round already carries the echo of the first.
            info.loop_begin=unsigned(turns[0]);
            info.loop_end=unsigned(turns.back());
            require(turns.size()==2 && info.loop_begin<info.loop_end);
        }
        if (remaster) mix=remaster->finish(mix,info.loop_begin);
    }
    std::size_t stop=~std::size_t{};
    bool stop_set=false;

    void save(const std::filesystem::path& path) const {
        require(path.extension()==".wav");
        std::vector<unsigned char> buffer;
        buffer.reserve(44+2*mix.size());
        auto u16=[&](unsigned n){buffer.push_back(n&255); buffer.push_back((n>>8)&255);};
        auto u32=[&](unsigned n){u16(n); u16(n>>16);};
        auto tag=[&](const char* t){buffer.insert(buffer.end(),t,t+4);};
        tag("RIFF"); u32(36+info.frames*4); tag("WAVE"); tag("fmt ");
        u32(16); u16(1); u16(2); u32(rate); u32(rate*4); u16(4); u16(16);
        tag("data"); u32(info.frames*4);
        for (const auto s:mix) u16(unsigned(s)&0xffff);
#ifdef _WIN32
        auto file=_wfopen(path.c_str(),L"wbx");
#else
        auto file=std::fopen(path.c_str(),"wbx");
#endif
        if (!file) throw std::runtime_error("cannot create new music WAV");
        const auto written=std::fwrite(buffer.data(),1,buffer.size(),file);
        if (std::fclose(file) || written!=buffer.size())
            throw std::runtime_error("failed writing music WAV");
    }
};
} // namespace

MusicInfo render_music(const std::filesystem::path& cache, unsigned number,
                       const std::filesystem::path& output, bool remastered) {
    const Bank bank(cache/"files"/"DATA"/"SD_BGM.DAT",14675968,bank_hash);
    const Bank program(cache/"files"/"SLUS_014.11",1902592,program_hash);
    Song song(bank,program,number);
    if (remastered) song.remaster=std::make_unique<studio::Session>(bank.bytes);
    song.render();
    song.save(output);
    return song.info;
}

} // namespace fmimport
