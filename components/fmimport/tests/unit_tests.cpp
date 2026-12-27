#include "fmimport/importer.hpp"
#include "fmimport/movie.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {

void require(bool condition, const std::string& message) {
    if (!condition) throw std::runtime_error(message);
}

void write_u32_both(std::uint8_t* out, std::uint32_t value) {
    out[0] = static_cast<std::uint8_t>(value);
    out[1] = static_cast<std::uint8_t>(value >> 8U);
    out[2] = static_cast<std::uint8_t>(value >> 16U);
    out[3] = static_cast<std::uint8_t>(value >> 24U);
    out[4] = static_cast<std::uint8_t>(value >> 24U);
    out[5] = static_cast<std::uint8_t>(value >> 16U);
    out[6] = static_cast<std::uint8_t>(value >> 8U);
    out[7] = static_cast<std::uint8_t>(value);
}

void write_directory_record(std::uint8_t* out,
                            std::uint32_t lba,
                            std::uint32_t size,
                            std::uint8_t flags,
                            const std::string& name) {
    const auto padded = name.size() % 2 == 0 ? 1U : 0U;
    const auto length = static_cast<std::uint8_t>(33 + name.size() + padded);
    out[0] = length;
    write_u32_both(out + 2, lba);
    write_u32_both(out + 10, size);
    out[25] = flags;
    out[28] = 1;
    out[31] = 1;
    out[32] = static_cast<std::uint8_t>(name.size());
    std::copy(name.begin(), name.end(), out + 33);
}

void initialize_sector(std::array<std::uint8_t, fmimport::kRawSectorSize>& sector) {
    sector.fill(0);
    sector[0] = 0;
    for (std::size_t i = 1; i <= 10; ++i) sector[i] = 0xff;
    sector[11] = 0;
    sector[15] = 2;
    sector[16] = 0;
    sector[17] = 0;
    sector[18] = 8;
    sector[19] = 0;
    std::copy(sector.begin() + 16, sector.begin() + 20, sector.begin() + 20);
}

std::filesystem::path make_synthetic_disc(const std::filesystem::path& root) {
    std::vector<std::array<std::uint8_t, fmimport::kRawSectorSize>> sectors(24);
    for (auto& sector : sectors) initialize_sector(sector);

    auto* pvd = sectors[16].data() + 24;
    pvd[0] = 1;
    std::copy_n("CD001", 5, pvd + 1);
    pvd[6] = 1;
    pvd[128] = 0;
    pvd[129] = 8;
    pvd[130] = 8;
    pvd[131] = 0;
    auto* root_record = pvd + 156;
    root_record[0] = 34;
    write_u32_both(root_record + 2, 20);
    write_u32_both(root_record + 10, 2048);
    root_record[25] = 2;
    root_record[28] = 1;
    root_record[31] = 1;
    root_record[32] = 1;
    root_record[33] = 0;

    auto* directory = sectors[20].data() + 24;
    write_directory_record(directory, 21, 4, 0, "TEST.BIN;1");
    auto* payload = sectors[21].data() + 24;
    payload[0] = 1;
    payload[1] = 2;
    payload[2] = 3;
    payload[3] = 4;

    const auto bin = root / "synthetic.bin";
    std::ofstream output(bin, std::ios::binary);
    for (const auto& sector : sectors) {
        output.write(reinterpret_cast<const char*>(sector.data()), sector.size());
    }
    output.close();
    const auto cue = root / "synthetic.cue";
    std::ofstream cue_out(cue, std::ios::binary);
    cue_out << "FILE \"synthetic.bin\" BINARY\r\n"
               "  TRACK 01 MODE2/2352\r\n"
               "    INDEX 01 00:00:00\r\n";
    return cue;
}

} // namespace

// Writes the movie format's sixteen-bit words, most significant bit first.
struct BitWriter {
    std::vector<std::uint8_t> bytes;
    unsigned used = 0;
    void put(unsigned value, unsigned count) {
        while (count-- > 0) {
            if (used % 16 == 0) bytes.insert(bytes.end(), 2, 0);
            const auto word = bytes.size() - 2;
            if (value >> count & 1U) bytes[word + (used % 16 < 8 ? 1 : 0)] |= std::uint8_t(0x80U >> used % 8);
            ++used;
        }
    }
};

void test_movie() {
    // A plain picture: each block is one level. DC 1 stands for 2 * 1 / 8.
    BitWriter bits;
    for (const unsigned value : {0x0000U, 0x3800U, 0x0010U, 0x0002U}) bits.put(value, 16);
    for (unsigned square = 0; square < 300; ++square)
        for (const int level : {80, -40, 100, 200, -100, -512}) {
            bits.put(unsigned(level) & 1023U, 10);
            // One square also has a wave across, by code and by escape.
            if (square == 0 && level == 100) { bits.put(3, 2); bits.put(1, 1); }
            if (square == 0 && level == 200) { bits.put(1, 6); bits.put(0, 6); bits.put(1023, 10); }
            bits.put(2, 2);
        }
    const auto picture = fmimport::decode_picture(bits.bytes);
    require(picture.size() == fmimport::movie_picture_bytes, "movie picture size failed");
    const auto light = [&](unsigned x, unsigned y) { return int(picture[y * 320 + x]); };
    require(light(16, 0) == 153 && light(24, 0) == 178 && light(16, 8) == 103 && light(24, 8) == 0,
            "movie brightness failed");
    require(picture[76800 + 2] == 118 && picture[76800 + 3] == 148, "movie color order failed");
    // About 32 / 8 * sqrt(2) * cos(pi / 16) = 5.5 around levels of 153 and
    // 178, less what the console loses by rounding between its two passes.
    require(light(0, 0) == 148 && light(7, 0) == 158 && light(0, 7) == 148 && light(8, 0) == 172 && light(15, 0) == 183,
            "movie wave failed");
    bits.bytes.resize(bits.bytes.size() / 2);
    bool rejected = false;
    try { (void)fmimport::decode_picture(bits.bytes); } catch (const std::exception&) { rejected = true; }
    require(rejected, "a torn movie picture was not rejected");

    std::array<std::uint8_t, 128> group{};
    group[4] = 0x00;            // left: plain samples, no shift
    group[5] = 0x14;            // right: keeps 60/64 of the last sample
    group[16] = 0x21;           // unit 0 gets 1, unit 1 gets 2
    std::array<std::array<int, 2>, 2> history{};
    std::vector<std::int16_t> sound;
    fmimport::decode_sound_group(group, history, sound);
    require(sound.size() == 224 && sound[0] == 4096 && sound[2] == 0 && sound[1] == 512 &&
            sound[3] == 480 && sound[5] == 450, "movie sound failed");
}

int main() {
    try {
        test_movie();
        require(fmimport::sha256_string("") ==
                    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
                "SHA-256 empty vector failed");
        require(fmimport::sha256_string("abc") ==
                    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
                "SHA-256 abc vector failed");

        const auto unique = std::chrono::high_resolution_clock::now().time_since_epoch().count();
        const auto root = std::filesystem::temp_directory_path() /
                          ("fmimport-unit-" + std::to_string(unique));
        std::filesystem::create_directories(root);
        const auto cue = make_synthetic_disc(root);
        const auto parsed = fmimport::parse_cue(cue);
        require(parsed.track_mode == "MODE2/2352", "CUE mode did not parse");
        require(parsed.bin_filename == "synthetic.bin", "CUE filename did not parse");

        const auto inspection = fmimport::inspect_disc(cue);
        require(!inspection.manifest.supported, "synthetic image cannot be supported");
        require(inspection.manifest.files.size() == 1, "synthetic ISO inventory count failed");
        require(inspection.manifest.files[0].path == "TEST.BIN", "ISO version suffix not removed");
        require(inspection.manifest.files[0].iso_size == 4, "ISO logical size failed");
        require(inspection.manifest.files[0].logical_sha256 ==
                    fmimport::sha256_string(std::string("\x01\x02\x03\x04", 4)),
                "ISO logical hash failed");
        require(inspection.json.find("\"extraction_status\": \"not_imported\"") != std::string::npos,
                "inspect manifest status missing");

        std::ofstream invalid(root / "invalid.cue");
        invalid << "FILE \"synthetic.bin\" BINARY\nTRACK 01 MODE2/2352\nINDEX 01 00:00:00\n"
                   "TRACK 02 AUDIO\nINDEX 01 00:01:00\n";
        invalid.close();
        bool rejected = false;
        try {
            (void)fmimport::parse_cue(root / "invalid.cue");
        } catch (const fmimport::Error&) {
            rejected = true;
        }
        require(rejected, "multi-track CUE was not rejected");
        std::filesystem::remove_all(root);
        std::cout << "fmimport unit tests passed\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "fmimport unit test failure: " << error.what() << '\n';
        return 1;
    }
}
