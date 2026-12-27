#include "fmimport/music.hpp"
#include "fmimport/importer.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <memory>
#include <stdexcept>
#include <vector>

namespace fmimport {
namespace {
constexpr unsigned rate = 44100;
constexpr auto bank_hash = "69f43b469272079701e62ff45b99061f5bdf321b9032406e051b4d0b0c3b3c39";
void require(bool ok) {
    if (!ok) throw std::runtime_error("invalid or unsupported SD_BGM music bank");
}

// Verify the same bytes we actually interpret. No dependency on a live disc,
// runtime snapshots, ROM routines, BIOS or synthesizer provided by the OS.
struct Bank {
    std::string bytes;
    explicit Bank(const std::filesystem::path& cache) {
        std::ifstream in(cache/"files"/"DATA"/"SD_BGM.DAT",std::ios::binary);
        bytes.resize(14675968);
        require(bool(in.read(bytes.data(),bytes.size())) && in.peek()==EOF &&
                sha256_string(bytes)==bank_hash);
    }
    unsigned operator[](unsigned p) const { return static_cast<unsigned char>(bytes.at(p)); }
    unsigned word(unsigned p) const { return (*this)[p]+256*(*this)[p+1]; }
    unsigned tempo(unsigned p) const { return (*this)[p]*65536+(*this)[p+1]*256+(*this)[p+2]; }
};

struct Sample {
    std::vector<float> pcm;
    int loop = -1;

    void decode(const Bank& bank, unsigned start, unsigned size) {
        constexpr int coeff[][2] = {{0,0},{60,0},{115,-52},{98,-55},{122,-60}};
        int older=0, last=0;
        for (unsigned p=start; p+16<=start+size; p+=16) {
            const auto filter=bank[p]>>4, shift=bank[p]&15, flags=bank[p+1];
            require(filter<5 && shift<=12);
            if (flags&4) loop=int(pcm.size());
            for (int i=0;i<28;++i) {
                int raw=(bank[p+2+i/2]>>((i&1)*4))&15;
                if (raw>7) raw-=16;
                const auto x=std::clamp(((raw*4096)>>shift)+
                    ((last*coeff[filter][0]+older*coeff[filter][1]+32)>>6),-32768,32767);
                pcm.push_back(float(x));
                older=last;
                last=x;
            }
            if (flags&1) {
                if (!(flags&2)) loop=-1;
                return;
            }
        }
        require(false);
    }
};

struct Tone {
    unsigned sample, low, high, down, up, attack, release;
    float key, volume;
    int pan;
    bool reverb;
};
struct Channel {
    unsigned program=0, volume=127, expression=127;
    int pan=64, bend=0;
};
struct Voice {
    const Tone* tone;
    const Sample* source;
    unsigned channel, note, velocity;
    double cursor=0, step=1;
    float left=0, right=0, envelope=0;
    bool releasing=false;

    void update(const Channel& c) {
        const float pitch=float(note)-tone->key+c.bend*(c.bend<0?tone->down:tone->up)/8192.f;
        step=std::clamp(std::round(4096.0*std::exp2(pitch/12.0)),1.0,16383.0)/4096;
        float gain=velocity*c.expression*c.volume/(127.f*127*127)*tone->volume;
        const int pan=std::clamp(c.pan+tone->pan,0,127);
        left=gain*std::min(1.f,(127-pan)/63.f);
        right=gain*std::min(1.f,pan/64.f);
        left*=left;
        right*=right;
    }

    // Most USA tones sustain at full level until key-off. Approximate
    // the SPU rate steps continuously rather than counting envelope clocks.
    float attack_step=0, release_step=0, sustain_step=0;
    void key_on() {
        int attack=(tone->attack>>8)&127;
        attack_step=std::ldexp(float(7-(attack&3)),11-(attack>>2))/32768;
        release_step=std::ldexp(8.f,11-int(tone->release&31))/32768;
        int sustain=(tone->release>>6)&127;
        sustain_step=(tone->release&0x4000) && sustain<127 ?
            std::ldexp(float(8-(sustain&3)),11-(sustain>>2))/32768 : 0;
    }
    bool holding=false;
    bool render(float& l,float& r) {
        const auto& pcm=source->pcm;
        const auto len=pcm.size();
        if (cursor>=len) {
            if (source->loop<0) return false;
            cursor-=len-source->loop;
        }
        if (releasing) envelope-=release_step;
        else if (holding) envelope-=sustain_step;
        else {
            envelope+=attack_step*(envelope>0.75f?0.25f:1.f);
            if (envelope>=1) { envelope=1; holding=true; }
        }
        if (envelope<=0) return false;
        const auto pos=std::size_t(cursor);
        const auto next=pos+1<len?pos+1:(source->loop<0?pos:std::size_t(source->loop));
        const auto x=(pcm[pos]+(pcm[next]-pcm[pos])*float(cursor-pos))*envelope;
        cursor+=step;
        l+=x*left;
        r+=x*right;
        return true;
    }
};

struct Stereo { float l=0,r=0; };

struct Song {
    const Bank& bank;
    std::array<std::vector<Tone>,128> programs;
    std::vector<Sample> samples;
    std::array<Channel,16> channels;
    std::vector<Voice> voices;
    std::vector<Stereo> mix;
    MusicInfo info;
    unsigned sequence=0, length=0;
    float depth=0;
    unsigned room=0;

    Song(const Bank& b, unsigned id):bank(b) {
        require(id<57);
        auto vb=bank.word(8*id+2)*2048;
        const auto h=vb+bank[8*id]*2048;
        const auto vh=h+80;
        sequence=vh+bank.word(h+4);
        length=bank.word(h+18);
        require(bank.word(h)==id && bank.bytes.compare(vh,4,"pBAV")==0 &&
                bank.bytes.compare(sequence,4,"pQES")==0);
        samples.resize(bank.word(vh+22)+1);
        for (unsigned i=1; i<samples.size(); ++i) {
            unsigned size=bank.word(sequence-512+i*2)*8;
            require(vb+size<=h);
            samples[i].decode(bank,vb,size);
            vb+=size;
        }
        unsigned group=vh+0x820;
        for (unsigned i=0; i<128; ++i) {
            const unsigned p=vh+32+i*16;
            if (!bank[p]) continue;
            for (unsigned j=0;j<bank[p];++j) {
                const unsigned t=group+j*32;
                auto sample=bank.word(t+22);
                require(sample>0 && sample<samples.size() && bank.word(t+20)==i);
                programs[i].push_back({sample,bank[t+6],bank[t+7],bank[t+12],bank[t+13],
                    bank.word(t+16),bank.word(t+18),bank[t+4]-bank[t+5]/128.f,
                    bank[p+1]*bank[t+2]/(127.f*127),int(bank[t+3]+bank[p+4])-128,
                    bool(bank[t+1]&4)});
            }
            group+=512;
        }
        require(group+512==sequence);
    }

    void event(unsigned status,unsigned a,unsigned b) {
        const unsigned ch=status&15;
        auto& c=channels[ch];
        switch (status>>4) {
        case 9:
            if (b==0) {
                for (auto& v:voices)
                    if (v.channel==ch && v.note==a) v.releasing=true;
                break;
            }
            for (const auto& tone:programs[c.program]) {
                if (a<tone.low || a>tone.high) continue;
                if (voices.size()==20) {
                    auto it=std::find_if(voices.begin(),voices.end(),
                        [](const Voice& v){return v.releasing;});
                    voices.erase(it==voices.end()?voices.begin():it);
                }
                Voice v{&tone,&samples[tone.sample],ch,a,b};
                v.update(c);
                v.key_on();
                voices.push_back(v);
                ++info.notes;
            }
            break;
        case 11:
            switch(a) {
            case 7: c.volume=b; break;
            case 10: c.pan=int(b); break;
            case 11: c.expression=b; break;
            case 91: depth=b/127.f; break;
            case 98: room=b; break;
            case 6:
                if (room==15) room=128+b;
                else if (room==16) depth=b/127.f;
                break;
            case 99:
                if (b==20) info.loop_begin=unsigned(mix.size());
                if (b==30) info.loop_end=unsigned(mix.size());
                break;
            }
            break;
        case 12: c.program=a; break;
        case 14: c.bend=int(128*b+a)-8192; break;
        default: require(false);
        }
        if ((status>>4)==11 || (status>>4)==14)
            for (auto& v:voices) if (v.channel==ch) v.update(c);
    }

    // A short, damped cross-feedback delay for the voices routed to the
    // wet bus. This is not bit-identical to the console reverb.
    std::array<Stereo,8192> delays{};
    Stereo low;
    void advance(std::size_t frame) {
        require(frame<=rate*300u);
        while (mix.size()<frame) {
            Stereo dry,wet;
            for (auto it=voices.begin(); it!=voices.end();) {
                auto& dst=it->tone->reverb?wet:dry;
                if (it->render(dst.l,dst.r)) ++it;
                else it=voices.erase(it);
            }
            const auto k=mix.size();
            const auto a=delays[(k-1351)&8191], b=delays[(k-2357)&8191], c=delays[(k-3391)&8191];
            low.l=0.48f*low.l+(a.r+b.l+c.l)*0.16f;
            low.r=0.48f*low.r+(a.l+b.r+c.r)*0.16f;
            delays[k&8191]={wet.l+low.l*0.7f,wet.r+low.r*0.7f};
            mix.push_back({dry.l+wet.l+low.l*depth,dry.r+wet.r+low.r*depth});
        }
    }

    void render() {
        unsigned p=sequence+15;
        const unsigned resolution=bank[sequence+8]*256+bank[sequence+9];
        auto tempo=bank.tempo(sequence+10);
        unsigned status=0;
        std::uint64_t clock=0;
        const auto byte=[&]() { require(p<sequence+length); return bank[p++]; };
        require(resolution==480);
        while (true) {
            unsigned delta=0;
            for (unsigned j=0;;++j) {
                require(j<4);
                unsigned n=byte();
                delta=delta*128+(n&127);
                if (n<128) break;
            }
            clock+=std::uint64_t(delta)*tempo;
            advance((clock*rate+240000000)/480000000);
            if (bank[p]>=128) status=byte();
            const auto a=byte();
            if (status==255) {
                if (a==47) break;
                require(a==81);
                tempo=bank.tempo(p);
                p+=3;
            } else {
                const auto b=(status>>4)==12?0:byte();
                require(a<128 && b<128);
                event(status,a,b);
            }
        }
        require(info.notes>0 && !mix.empty());
        if (info.loop_end) {
            require(info.loop_begin<info.loop_end);
            mix.resize(info.loop_end);
        } else {
            for (auto& voice:voices) voice.releasing=true;
            advance(mix.size()+rate);
        }
        info.frames=unsigned(mix.size());
    }

    void save(const std::filesystem::path& path) const {
        require(path.extension()==".wav");
        std::vector<unsigned char> buffer;
        buffer.reserve(44+4*mix.size());
        auto u16=[&](unsigned n){buffer.push_back(n&255); buffer.push_back((n>>8)&255);};
        auto u32=[&](unsigned n){u16(n); u16(n>>16);};
        auto tag=[&](const char* t){buffer.insert(buffer.end(),t,t+4);};
        tag("RIFF"); u32(36+info.frames*4); tag("WAVE"); tag("fmt ");
        u32(16); u16(1); u16(2); u32(rate); u32(rate*4); u16(4); u16(16);
        tag("data"); u32(info.frames*4);
        float peak=1;
        for (const auto& s:mix) peak=std::max({peak,std::abs(s.l),std::abs(s.r)});
        const auto gain=29000.f/peak;
        for (const auto& s:mix) {
            u16(std::lround(s.l*gain));
            u16(std::lround(s.r*gain));
        }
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
                       const std::filesystem::path& output) {
    const Bank bank(cache);
    Song song(bank,number);
    song.render();
    song.save(output);
    return song.info;
}

} // namespace fmimport
