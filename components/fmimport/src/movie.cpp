#include "fmimport/movie.hpp"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <numbers>
#include <stdexcept>

// The opening movie: pictures packed like the frames of an MPEG-1 movie, with
// compressed sound in every eighth sector. The formats are documented; the
// data comes from the private import and none of it is in this file.
namespace fmimport {
namespace {
constexpr unsigned raw_sector = 2352, sector_data = 24;
constexpr unsigned sectors_per_picture = 10;
// The game stops here. The screen has been white for a while by then.
constexpr unsigned shown = 303;
constexpr unsigned rate = 37800;
// The disc's sound is mixed at this level, and turned down before the title.
constexpr double level = 0.677;
constexpr double fade_begin = 19.84, fade_end = 20.12;

void require(bool ok) {
    if (!ok) throw std::runtime_error("invalid or unsupported opening movie");
}

constexpr std::array<std::uint8_t, 64> zigzag{
    0,1,8,16,9,2,3,10,17,24,32,25,18,11,4,5,12,19,26,33,40,48,41,34,27,20,13,6,7,14,21,28,
    35,42,49,56,57,50,43,36,29,22,15,23,30,37,44,51,58,59,52,45,38,31,39,46,53,60,61,54,47,55,62,63};

// The intra matrix of MPEG-1; the console's first entry is 2 instead of 8.
constexpr std::array<std::uint8_t, 64> matrix{
    2,16,19,22,26,27,29,34,16,16,22,24,27,29,34,37,19,22,26,27,29,34,34,38,22,22,26,27,29,34,37,40,
    22,26,27,29,32,35,40,48,26,27,29,32,35,40,48,58,26,27,29,34,38,46,56,69,27,29,35,38,46,56,69,83};

// The variable-length codes of MPEG-1 for a run of zeros and a level. They
// are listed by length; the number is the code without its sign bit.
struct Code { std::uint8_t length; std::uint16_t bits; std::uint8_t run, level; };
constexpr Code codes[] = {
    {2,3,0,1},{3,3,1,1},{4,4,0,2},{4,5,2,1},{5,5,0,3},{5,7,3,1},{5,6,4,1},
    {6,6,1,2},{6,7,5,1},{6,5,6,1},{6,4,7,1},{7,6,0,4},{7,4,2,2},{7,7,8,1},{7,5,9,1},
    {8,38,0,5},{8,33,0,6},{8,37,1,3},{8,36,3,2},{8,39,10,1},{8,35,11,1},{8,34,12,1},{8,32,13,1},
    {10,10,0,7},{10,12,1,4},{10,11,2,3},{10,15,4,2},{10,9,5,2},{10,14,14,1},{10,13,15,1},{10,8,16,1},
    {12,29,0,8},{12,24,0,9},{12,19,0,10},{12,16,0,11},{12,27,1,5},{12,20,2,4},{12,28,3,3},{12,18,4,3},
    {12,30,6,2},{12,21,7,2},{12,17,8,2},{12,31,17,1},{12,26,18,1},{12,25,19,1},{12,23,20,1},{12,22,21,1},
    {13,26,0,12},{13,25,0,13},{13,24,0,14},{13,23,0,15},{13,22,1,6},{13,21,1,7},{13,20,2,5},{13,19,3,4},
    {13,18,5,3},{13,17,9,2},{13,16,10,2},{13,31,22,1},{13,30,23,1},{13,29,24,1},{13,28,25,1},{13,27,26,1},
    {14,31,0,16},{14,30,0,17},{14,29,0,18},{14,28,0,19},{14,27,0,20},{14,26,0,21},{14,25,0,22},{14,24,0,23},
    {14,23,0,24},{14,22,0,25},{14,21,0,26},{14,20,0,27},{14,19,0,28},{14,18,0,29},{14,17,0,30},{14,16,0,31},
    {15,24,0,32},{15,23,0,33},{15,22,0,34},{15,21,0,35},{15,20,0,36},{15,19,0,37},{15,18,0,38},{15,17,0,39},
    {15,16,0,40},{15,31,1,8},{15,30,1,9},{15,29,1,10},{15,28,1,11},{15,27,1,12},{15,26,1,13},{15,25,1,14},
    {16,19,1,15},{16,18,1,16},{16,17,1,17},{16,16,1,18},{16,20,6,3},{16,26,11,2},{16,25,12,2},{16,24,13,2},
    {16,23,14,2},{16,22,15,2},{16,21,16,2},{16,31,27,1},{16,30,28,1},{16,29,29,1},{16,28,30,1},{16,27,31,1}};

// The next sixteen bits lead straight to their code.
const std::vector<Code>& lookup() {
    static const auto table = [] {
        std::vector<Code> out(65536, Code{0,0,0,0});
        for (const auto& code : codes) {
            const unsigned first = unsigned(code.bits) << (16-code.length);
            std::fill_n(out.begin()+first, std::size_t(1) << (16-code.length), code);
        }
        return out;
    }();
    return table;
}

// Words of sixteen bits with the low byte first, read from the top bit down.
class Bits {
public:
    explicit Bits(std::span<const std::uint8_t> data) : data_(data) {}
    unsigned peek(unsigned count) {
        while (have_ < count) {
            // The last code may look past the end, never read beyond it.
            unsigned word = 0;
            if (at_+1 < data_.size()) word = data_[at_] | unsigned(data_[at_+1]) << 8;
            else require(at_ < data_.size()+4);
            at_ += 2;
            held_ = held_ << 16 | word;
            have_ += 16;
        }
        return unsigned(held_ >> (have_-count)) & ((1u << count)-1);
    }
    void skip(unsigned count) { peek(count); have_ -= count; }
    unsigned take(unsigned count) { const unsigned out = peek(count); have_ -= count; return out; }
private:
    std::span<const std::uint8_t> data_;
    std::size_t at_ = 0;
    std::uint64_t held_ = 0;
    unsigned have_ = 0;
};

int tens(unsigned value) { return value & 512 ? int(value)-1024 : int(value); }

// The inverse cosine transform with the console's whole numbers.
void transform(std::array<int, 64>& block) {
    static const auto table = [] {
        std::array<int, 64> out{};
        for (int u = 0; u < 8; ++u) for (int x = 0; x < 8; ++x) {
            const double k = u ? std::cos((2*x+1)*u*std::numbers::pi/16) : std::sqrt(0.5);
            out[u*8+x] = int(std::lround(k*4096));
        }
        return out;
    }();
    for (int pass = 0; pass < 2; ++pass) {
        std::array<int, 64> next{};
        for (int x = 0; x < 8; ++x) for (int y = 0; y < 8; ++y) {
            long long sum = 0;
            for (int z = 0; z < 8; ++z) sum += static_cast<long long>(block[y+z*8])*table[x+z*8];
            next[x+y*8] = int((sum+4096) >> 13);
        }
        block = next;
    }
}

std::uint32_t u16(std::span<const std::uint8_t> d, std::size_t at) { return d[at] | unsigned(d[at+1]) << 8; }
std::uint32_t u32(std::span<const std::uint8_t> d, std::size_t at) { return u16(d,at) | u16(d,at+2) << 16; }

std::FILE* create(const std::filesystem::path& path) {
#ifdef _WIN32
    auto file = _wfopen(path.c_str(), L"wbx");
#else
    auto file = std::fopen(path.c_str(), "wbx");
#endif
    if (!file) throw std::runtime_error("cannot create a new movie file");
    return file;
}

void write(std::FILE* file, const std::vector<std::uint8_t>& data) {
    if (std::fwrite(data.data(), 1, data.size(), file) != data.size()) {
        std::fclose(file);
        throw std::runtime_error("failed writing the movie");
    }
}

void finish(std::FILE* file) {
    if (std::fclose(file)) throw std::runtime_error("failed writing the movie");
}
} // namespace

std::vector<std::uint8_t> decode_picture(std::span<const std::uint8_t> packed) {
    require(packed.size() > 8 && u16(packed,2) == 0x3800 && u16(packed,6) == 2);
    const int scale = int(u16(packed,4));
    require(scale > 0 && scale < 64);
    Bits bits(packed.subspan(8));
    const auto& table = lookup();
    std::vector<std::uint8_t> out(movie_picture_bytes);
    // Squares of 16 x 16 points, one column after the other. Each is one
    // block for red, one for blue and four for brightness.
    for (unsigned left = 0; left < movie_width; left += 16)
    for (unsigned top = 0; top < movie_height; top += 16)
    for (unsigned part = 0; part < 6; ++part) {
        std::array<int, 64> block{};
        block[0] = tens(bits.take(10))*matrix[0];
        for (unsigned place = 0;;) {
            if (bits.peek(2) == 2) { bits.skip(2); break; }
            unsigned run; int value;
            if (bits.peek(6) == 1) {
                bits.skip(6);
                run = bits.take(6);
                value = tens(bits.take(10));
            } else {
                const Code code = table[bits.peek(16)];
                require(code.length != 0);
                bits.skip(code.length);
                run = code.run;
                value = bits.take(1) ? -int(code.level) : int(code.level);
            }
            place += run+1;
            require(place < 64);
            block[zigzag[place]] = (value*matrix[zigzag[place]]*scale+4) >> 3;
        }
        transform(block);
        for (unsigned y = 0; y < 8; ++y) for (unsigned x = 0; x < 8; ++x) {
            const auto value = std::uint8_t(std::clamp(block[y*8+x],-128,127)+128);
            if (part < 2) out[movie_width*movie_height + ((top/2+y)*movie_width/2+left/2+x)*2 + (part == 0)] = value;
            else out[(top+(part-2)/2*8+y)*movie_width + left+(part-2)%2*8+x] = value;
        }
    }
    return out;
}

void decode_sound_group(std::span<const std::uint8_t, 128> group,
                        std::array<std::array<int, 2>, 2>& history,
                        std::vector<std::int16_t>& interleaved) {
    constexpr int first[] = {0,60,115,98}, second[] = {0,0,-52,-55};
    const std::size_t start = interleaved.size();
    interleaved.resize(start+8*28);
    for (unsigned unit = 0; unit < 8; ++unit) {
        const unsigned head = group[4+unit], channel = unit & 1;
        const int shift = int(head & 15), filter = int(head >> 4 & 3);
        auto& past = history[channel];
        for (unsigned i = 0; i < 28; ++i) {
            const unsigned both = group[16+i*4+unit/2];
            int value = int(unit & 1 ? both >> 4 : both & 15);
            if (value > 7) value -= 16;
            value = (value*4096) >> std::min(shift,12);
            value = std::clamp(value+((past[0]*first[filter]+past[1]*second[filter]+32) >> 6),-32768,32767);
            interleaved[start+unit/2*56+i*2+channel] = std::int16_t(value);
            past[1] = past[0];
            past[0] = value;
        }
    }
}

MovieInfo render_movie(const std::filesystem::path& cache,
                       const std::filesystem::path& pictures,
                       const std::filesystem::path& sound) {
    std::ifstream in(cache/"raw"/"DATA"/"MOVIE.STR.raw2352", std::ios::binary);
    require(bool(in));
    std::vector<std::uint8_t> sector(raw_sector), frame, wave;
    std::vector<std::int16_t> mix;
    std::array<std::array<int, 2>, 2> history{};
    MovieInfo info{0,0,rate};
    auto file = create(pictures);
    unsigned number = 0, expected = 0, size = 0;
    try {
        // A second more than is seen, because the sound comes a little later.
        for (unsigned n = 0; n < (shown+15)*sectors_per_picture; ++n) {
            require(bool(in.read(reinterpret_cast<char*>(sector.data()), raw_sector)));
            const std::span<const std::uint8_t> data(sector);
            if (data[18] & 4) {
                require((data[18] & 32) && data[19] == 1);
                for (unsigned g = 0; g < 18; ++g)
                    decode_sound_group(std::span<const std::uint8_t,128>(data.data()+sector_data+g*128,128),history,mix);
                continue;
            }
            require(u16(data,sector_data) == 0x160 && u16(data,sector_data+2) == 0x8001);
            require(u16(data,sector_data+16) == movie_width && u16(data,sector_data+18) == movie_height);
            if (u32(data,sector_data+8) != number) {
                require(expected == 0 && u32(data,sector_data+8) == number+1);
                ++number;
                expected = u16(data,sector_data+6);
                size = u32(data,sector_data+12);
                frame.clear();
                require(expected > 0 && size > 8 && size <= expected*2016);
            }
            require(expected > 0 && u16(data,sector_data+4)*2016u == frame.size());
            frame.insert(frame.end(),data.begin()+sector_data+32,data.begin()+sector_data+2048);
            if (--expected == 0 && number <= shown) {
                write(file,decode_picture(frame));
                ++info.pictures;
            }
        }
    } catch (...) {
        std::fclose(file);
        throw;
    }
    finish(file);
    require(info.pictures == shown);
    info.samples = unsigned(fade_end*rate);
    require(mix.size() >= std::size_t(info.samples)*2);
    auto put16 = [&](unsigned v) { wave.push_back(v & 255); wave.push_back(v >> 8 & 255); };
    auto put32 = [&](unsigned v) { put16(v); put16(v >> 16); };
    auto tag = [&](const char* t) { wave.insert(wave.end(),t,t+4); };
    tag("RIFF"); put32(36+info.samples*4); tag("WAVE"); tag("fmt ");
    put32(16); put16(1); put16(2); put32(rate); put32(rate*4); put16(4); put16(16);
    tag("data"); put32(info.samples*4);
    for (unsigned i = 0; i < info.samples; ++i) {
        const double left = std::clamp((fade_end-double(i)/rate)/(fade_end-fade_begin),0.0,1.0);
        for (unsigned c = 0; c < 2; ++c) put16(unsigned(std::lround(mix[i*2+c]*level*left)) & 0xffff);
    }
    file = create(sound);
    write(file,wave);
    finish(file);
    return info;
}

} // namespace fmimport
