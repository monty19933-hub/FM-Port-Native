#include "fmimport/importer.hpp"
#include "../../platform/native_io.hpp"

#include <algorithm>
#include <array>
#include <bit>
#include <cctype>
#include <chrono>
#include <cstddef>
#include <cstring>
#include <fstream>
#include <iomanip>
#include <ios>
#include <iterator>
#include <limits>
#include <locale>
#include <set>
#include <sstream>
#include <string_view>
#include <system_error>
#include <utility>

namespace fmimport {
namespace {

using ByteVector = std::vector<std::uint8_t>;

constexpr std::size_t kNumCards = 722;
constexpr std::size_t kNumDuelists = 39;
constexpr std::size_t kThumbnailWidth = 40;
constexpr std::size_t kThumbnailHeight = 32;
constexpr std::size_t kFullArtWidth = 102;
constexpr std::size_t kFullArtHeight = 96;

constexpr std::uint64_t kSlusCardStats = 0x1c4a44;
constexpr std::uint64_t kSlusLevelAttribute = 0x1c5b33;
constexpr std::uint64_t kSlusCardNamePointers = 0x1c6002;
constexpr std::uint64_t kSlusDuelistNamePointers = 0x1c6652;
constexpr std::uint64_t kSlusNamePoolDelta = 0x1c0800;
constexpr std::uint64_t kSlusDescriptionPointers = 0x1b0a02;
constexpr std::uint64_t kSlusDescriptionPoolDelta = 0x1b0800;

constexpr std::uint64_t kWaThumbnailStart = 0x000000;
constexpr std::uint64_t kWaThumbnailBlockSize = 0x800;
constexpr std::uint64_t kWaThumbnailPalette = 0x500;
constexpr std::uint64_t kWaFullArtStart = 0x169000;
constexpr std::uint64_t kWaFullArtBlockSize = 0x3800;
constexpr std::uint64_t kWaFullArtPalette = 0x2640;
constexpr std::uint64_t kWaEquipTable = 0xb85000;
constexpr std::uint64_t kWaFusionTable = 0xb87800;
constexpr std::uint64_t kWaDuelistTable = 0xe9b000;
constexpr std::uint64_t kWaStarchipTable = 0xfb9808;
constexpr std::uint64_t kWaDuelistStride = 0x1800;
constexpr std::uint64_t kWaDuelistDeck = 0x0000;
constexpr std::uint64_t kWaDuelistSaPow = 0x05b4;
constexpr std::uint64_t kWaDuelistBcdPow = 0x0b68;
constexpr std::uint64_t kWaDuelistSaTec = 0x111c;

// Proven USA WA_MRG static presentation pages. These are complete 256x256
// PS1 4bpp pages, not guessed sprite crops or reconstructed layouts.
constexpr std::size_t kRetailUiPageWidth = 256;
constexpr std::size_t kRetailUiPageHeight = 256;
constexpr std::uint64_t kRetailUiPageLength = 0x8000;
constexpr std::uint64_t kRetailUiPaletteLength = 0x20;
constexpr std::uint64_t kWaRetailFontPage = 0xb48000;
constexpr std::uint64_t kWaGeneralUiIconPage = 0xb50000;
constexpr std::uint64_t kWaRetailFontPalette = 0xb60700;
constexpr std::uint64_t kWaGeneralUiIconPalette = 0xb60880;
constexpr std::uint64_t kWaStoryPanelPage = 0xf2b800;
constexpr std::uint64_t kWaStoryPanelPalette0 = 0xf33800;
constexpr std::uint64_t kWaStoryPanelPalette1 = 0xf33820;

// Proven USA SU.MRG presentation pages and CLUT bank. Each P8 page is stored
// on disc as two sequential 128x256 columns and is reassembled into a
// row-major 256x256 index page before palette application.
constexpr std::uint64_t kSuMainMenuLabelPage = 0x00000;
constexpr std::uint64_t kSuMainMenuLabelPalette = 0x30000;
constexpr std::uint64_t kSuTitleIndexedPage = 0x10000;
constexpr std::uint64_t kRetailUiP8PageLength = 0x10000;
constexpr std::uint64_t kSuTitleBackgroundPage = 0x28000;
constexpr std::uint64_t kSuTitleLogoPalette = 0x30200;
constexpr std::uint64_t kSuTitleCopyrightPalette = 0x30400;
constexpr std::uint64_t kSuTitlePushStartPalette = 0x30600;
constexpr std::uint64_t kSuTitleBackgroundPalette = 0x30800;
constexpr std::uint64_t kRetailUiP8PaletteLength = 0x200;

constexpr std::array<std::uint8_t, 12> kCdSync = {
    0x00, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x00,
};

std::string trim(std::string value) {
    const auto not_space = [](unsigned char c) { return std::isspace(c) == 0; };
    const auto first = std::find_if(value.begin(), value.end(), not_space);
    const auto last = std::find_if(value.rbegin(), value.rend(), not_space).base();
    if (first >= last) {
        return {};
    }
    return std::string(first, last);
}

std::string uppercase(std::string value) {
    std::transform(value.begin(), value.end(), value.begin(), [](unsigned char c) {
        return static_cast<char>(std::toupper(c));
    });
    return value;
}

std::string json_escape(std::string_view value) {
    std::ostringstream out;
    out << '"';
    for (const unsigned char c : value) {
        switch (c) {
        case '"': out << "\\\""; break;
        case '\\': out << "\\\\"; break;
        case '\b': out << "\\b"; break;
        case '\f': out << "\\f"; break;
        case '\n': out << "\\n"; break;
        case '\r': out << "\\r"; break;
        case '\t': out << "\\t"; break;
        default:
            if (c < 0x20) {
                out << "\\u" << std::hex << std::setw(4) << std::setfill('0')
                    << static_cast<unsigned int>(c) << std::dec;
            } else {
                out << static_cast<char>(c);
            }
        }
    }
    out << '"';
    return out.str();
}

std::uint16_t read_u16_le(const ByteVector& bytes, std::uint64_t offset) {
    if (offset + 2 > bytes.size()) {
        throw Error("read past end of decoded game file at offset " + std::to_string(offset));
    }
    return static_cast<std::uint16_t>(bytes[static_cast<std::size_t>(offset)]) |
           static_cast<std::uint16_t>(bytes[static_cast<std::size_t>(offset + 1)] << 8U);
}

std::uint32_t read_u32_le(const ByteVector& bytes, std::uint64_t offset) {
    if (offset + 4 > bytes.size()) {
        throw Error("read past end of decoded game file at offset " + std::to_string(offset));
    }
    return static_cast<std::uint32_t>(bytes[static_cast<std::size_t>(offset)]) |
           (static_cast<std::uint32_t>(bytes[static_cast<std::size_t>(offset + 1)]) << 8U) |
           (static_cast<std::uint32_t>(bytes[static_cast<std::size_t>(offset + 2)]) << 16U) |
           (static_cast<std::uint32_t>(bytes[static_cast<std::size_t>(offset + 3)]) << 24U);
}

class Sha256 {
public:
    Sha256() { reset(); }

    void update(const std::uint8_t* data, std::size_t size) {
        total_bytes_ += size;
        while (size > 0) {
            const auto copy_size = std::min(size, block_.size() - block_size_);
            std::memcpy(block_.data() + block_size_, data, copy_size);
            block_size_ += copy_size;
            data += copy_size;
            size -= copy_size;
            if (block_size_ == block_.size()) {
                transform(block_.data());
                block_size_ = 0;
            }
        }
    }

    void update(const ByteVector& bytes) { update(bytes.data(), bytes.size()); }

    std::string finish() {
        const auto bit_count = static_cast<std::uint64_t>(total_bytes_) * 8U;
        block_[block_size_++] = 0x80;
        if (block_size_ > 56) {
            std::fill(block_.begin() + static_cast<std::ptrdiff_t>(block_size_), block_.end(), 0);
            transform(block_.data());
            block_size_ = 0;
        }
        std::fill(block_.begin() + static_cast<std::ptrdiff_t>(block_size_), block_.begin() + 56, 0);
        for (std::size_t i = 0; i < 8; ++i) {
            block_[63 - i] = static_cast<std::uint8_t>(bit_count >> (i * 8U));
        }
        transform(block_.data());

        std::ostringstream out;
        out << std::hex << std::setfill('0');
        for (const auto word : state_) {
            out << std::setw(8) << word;
        }
        return out.str();
    }

private:
    static constexpr std::array<std::uint32_t, 64> kRound = {
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
        0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
        0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
        0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
        0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
        0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
        0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
        0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
        0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    };

    void reset() {
        state_ = {0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
                  0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19};
        block_.fill(0);
        block_size_ = 0;
        total_bytes_ = 0;
    }

    void transform(const std::uint8_t* data) {
        std::array<std::uint32_t, 64> words{};
        for (std::size_t i = 0; i < 16; ++i) {
            words[i] = (static_cast<std::uint32_t>(data[i * 4]) << 24U) |
                       (static_cast<std::uint32_t>(data[i * 4 + 1]) << 16U) |
                       (static_cast<std::uint32_t>(data[i * 4 + 2]) << 8U) |
                       static_cast<std::uint32_t>(data[i * 4 + 3]);
        }
        for (std::size_t i = 16; i < words.size(); ++i) {
            const auto s0 = std::rotr(words[i - 15], 7) ^ std::rotr(words[i - 15], 18) ^
                            (words[i - 15] >> 3U);
            const auto s1 = std::rotr(words[i - 2], 17) ^ std::rotr(words[i - 2], 19) ^
                            (words[i - 2] >> 10U);
            words[i] = words[i - 16] + s0 + words[i - 7] + s1;
        }

        auto a = state_[0];
        auto b = state_[1];
        auto c = state_[2];
        auto d = state_[3];
        auto e = state_[4];
        auto f = state_[5];
        auto g = state_[6];
        auto h = state_[7];
        for (std::size_t i = 0; i < 64; ++i) {
            const auto sum1 = std::rotr(e, 6) ^ std::rotr(e, 11) ^ std::rotr(e, 25);
            const auto choice = (e & f) ^ (~e & g);
            const auto t1 = h + sum1 + choice + kRound[i] + words[i];
            const auto sum0 = std::rotr(a, 2) ^ std::rotr(a, 13) ^ std::rotr(a, 22);
            const auto majority = (a & b) ^ (a & c) ^ (b & c);
            const auto t2 = sum0 + majority;
            h = g;
            g = f;
            f = e;
            e = d + t1;
            d = c;
            c = b;
            b = a;
            a = t1 + t2;
        }
        state_[0] += a;
        state_[1] += b;
        state_[2] += c;
        state_[3] += d;
        state_[4] += e;
        state_[5] += f;
        state_[6] += g;
        state_[7] += h;
    }

    std::array<std::uint32_t, 8> state_{};
    std::array<std::uint8_t, 64> block_{};
    std::size_t block_size_ = 0;
    std::size_t total_bytes_ = 0;
};

std::string sha256_bytes(const ByteVector& bytes) {
    Sha256 hash;
    hash.update(bytes);
    return hash.finish();
}

void ensure_stream(bool good, const std::string& message) {
    if (!good) {
        throw Error(message);
    }
}

struct Sector {
    std::array<std::uint8_t, kRawSectorSize> raw{};
    bool form2 = false;
    std::uint8_t submode = 0;
};

class DiscReader {
public:
    explicit DiscReader(std::filesystem::path path) : path_(std::move(path)), stream_(path_, std::ios::binary) {
        ensure_stream(stream_.is_open(), "cannot open BIN: " + fmplatform::path_to_utf8(path_));
        const auto bytes = std::filesystem::file_size(path_);
        if (bytes == 0 || bytes % kRawSectorSize != 0) {
            throw Error("BIN size is not an exact multiple of 2352 bytes");
        }
        sector_count_ = bytes / kRawSectorSize;
    }

    std::uint64_t sector_count() const { return sector_count_; }

    Sector read_sector(std::uint64_t lba) const {
        if (lba >= sector_count_) {
            throw Error("sector LBA is outside BIN: " + std::to_string(lba));
        }
        Sector sector;
        stream_.clear();
        stream_.seekg(static_cast<std::streamoff>(lba * kRawSectorSize), std::ios::beg);
        stream_.read(reinterpret_cast<char*>(sector.raw.data()),
                     static_cast<std::streamsize>(sector.raw.size()));
        ensure_stream(stream_.good(), "short read at BIN sector " + std::to_string(lba));
        if (!std::equal(kCdSync.begin(), kCdSync.end(), sector.raw.begin())) {
            throw Error("invalid CD sync pattern at sector " + std::to_string(lba));
        }
        if (sector.raw[15] != 2) {
            throw Error("non-Mode-2 sector encountered at LBA " + std::to_string(lba));
        }
        if (!std::equal(sector.raw.begin() + 16, sector.raw.begin() + 20, sector.raw.begin() + 20)) {
            throw Error("Mode 2 subheader copies disagree at LBA " + std::to_string(lba));
        }
        sector.submode = sector.raw[18];
        sector.form2 = (sector.submode & 0x20U) != 0;
        return sector;
    }

    ByteVector read_iso_projection(std::uint32_t lba, std::uint64_t iso_size) const {
        ByteVector out;
        if (iso_size > static_cast<std::uint64_t>(std::numeric_limits<std::size_t>::max())) {
            throw Error("ISO file is too large for this process");
        }
        out.reserve(static_cast<std::size_t>(iso_size));
        auto remaining = iso_size;
        const auto sectors = static_cast<std::uint32_t>((iso_size + kIsoLogicalSectorSize - 1) /
                                                        kIsoLogicalSectorSize);
        for (std::uint32_t i = 0; i < sectors; ++i) {
            const auto sector = read_sector(static_cast<std::uint64_t>(lba) + i);
            const auto amount = static_cast<std::size_t>(
                std::min<std::uint64_t>(remaining, kIsoLogicalSectorSize));
            out.insert(out.end(), sector.raw.begin() + 24, sector.raw.begin() + 24 + amount);
            remaining -= amount;
        }
        return out;
    }

private:
    std::filesystem::path path_;
    mutable std::ifstream stream_;
    std::uint64_t sector_count_ = 0;
};

struct RawIsoEntry {
    std::string path;
    std::uint32_t lba = 0;
    std::uint64_t size = 0;
    bool directory = false;
};

std::string iso_name(const std::uint8_t* data, std::size_t size) {
    std::string name(reinterpret_cast<const char*>(data), size);
    if (const auto semicolon = name.find(';'); semicolon != std::string::npos) {
        name.resize(semicolon);
    }
    if (name.empty() || name == "." || name == ".." || name.find('/') != std::string::npos ||
        name.find('\\') != std::string::npos) {
        throw Error("unsafe or empty ISO9660 filename");
    }
    return name;
}

void parse_directory(const DiscReader& disc,
                     std::uint32_t lba,
                     std::uint64_t size,
                     const std::string& prefix,
                     std::vector<RawIsoEntry>& entries,
                     std::set<std::pair<std::uint32_t, std::uint64_t>>& visited,
                     unsigned int depth) {
    if (depth > 16) {
        throw Error("ISO9660 directory nesting exceeds safety limit");
    }
    if (!visited.emplace(lba, size).second) {
        return;
    }
    const auto bytes = disc.read_iso_projection(lba, size);
    std::size_t position = 0;
    while (position < bytes.size()) {
        const auto record_size = bytes[position];
        if (record_size == 0) {
            position = ((position / kIsoLogicalSectorSize) + 1) * kIsoLogicalSectorSize;
            continue;
        }
        if (record_size < 34 || position + record_size > bytes.size()) {
            throw Error("malformed ISO9660 directory record");
        }
        const auto* record = bytes.data() + position;
        const auto child_lba = static_cast<std::uint32_t>(record[2]) |
                               (static_cast<std::uint32_t>(record[3]) << 8U) |
                               (static_cast<std::uint32_t>(record[4]) << 16U) |
                               (static_cast<std::uint32_t>(record[5]) << 24U);
        const auto child_size = static_cast<std::uint64_t>(record[10]) |
                                (static_cast<std::uint64_t>(record[11]) << 8U) |
                                (static_cast<std::uint64_t>(record[12]) << 16U) |
                                (static_cast<std::uint64_t>(record[13]) << 24U);
        const auto flags = record[25];
        const auto name_size = record[32];
        if (33U + name_size > record_size) {
            throw Error("malformed ISO9660 filename record");
        }
        if (record[26] != 0 || record[27] != 0) {
            throw Error("interleaved ISO9660 files are not supported");
        }
        const bool dot_entry = name_size == 1 && (record[33] == 0 || record[33] == 1);
        if (!dot_entry) {
            const auto name = iso_name(record + 33, name_size);
            const auto full_path = prefix.empty() ? name : prefix + "/" + name;
            const bool is_directory = (flags & 0x02U) != 0;
            if ((flags & 0x80U) != 0) {
                throw Error("multi-extent ISO9660 entry is not supported: " + full_path);
            }
            entries.push_back({full_path, child_lba, child_size, is_directory});
            if (is_directory) {
                parse_directory(disc, child_lba, child_size, full_path, entries, visited, depth + 1);
            }
        }
        position += record_size;
    }
}

std::vector<RawIsoEntry> inventory_iso(const DiscReader& disc) {
    const auto pvd = disc.read_iso_projection(16, kIsoLogicalSectorSize);
    if (pvd.size() != kIsoLogicalSectorSize || pvd[0] != 1 ||
        std::string(reinterpret_cast<const char*>(pvd.data() + 1), 5) != "CD001" || pvd[6] != 1) {
        throw Error("sector 16 is not an ISO9660 primary volume descriptor");
    }
    constexpr std::size_t root = 156;
    const auto root_lba = read_u32_le(pvd, root + 2);
    const auto root_size = read_u32_le(pvd, root + 10);
    std::vector<RawIsoEntry> entries;
    std::set<std::pair<std::uint32_t, std::uint64_t>> visited;
    parse_directory(disc, root_lba, root_size, "", entries, visited, 0);
    std::sort(entries.begin(), entries.end(), [](const auto& left, const auto& right) {
        return left.path < right.path;
    });
    return entries;
}

bool needs_raw_extent(const std::string& path) {
    return path == "DATA/MASTER.XA" || path == "DATA/MOVIE.STR";
}

void hash_entry(const DiscReader& disc, IsoFileEntry& entry) {
    Sha256 logical;
    Sha256 raw;
    auto remaining = entry.iso_size;
    for (std::uint32_t i = 0; i < entry.sector_count; ++i) {
        const auto sector = disc.read_sector(static_cast<std::uint64_t>(entry.lba) + i);
        if (sector.form2) {
            ++entry.form2_sector_count;
        } else {
            ++entry.form1_sector_count;
        }
        const auto amount = static_cast<std::size_t>(
            std::min<std::uint64_t>(remaining, kIsoLogicalSectorSize));
        logical.update(sector.raw.data() + 24, amount);
        remaining -= amount;
        if (entry.raw_extent_preserved) {
            raw.update(sector.raw.data(), sector.raw.size());
        }
    }
    entry.logical_sha256 = logical.finish();
    if (entry.raw_extent_preserved) {
        entry.raw_extent_sha256 = raw.finish();
    }
}

DiscManifest build_manifest(const CueSheet& cue) {
    DiscManifest manifest;
    manifest.cue_filename = fmplatform::path_to_utf8(cue.cue_path.filename());
    manifest.cue_sha256 = sha256_file(cue.cue_path);
    manifest.bin_filename = cue.bin_filename;
    manifest.bin_size = std::filesystem::file_size(cue.bin_path);
    manifest.bin_sha256 = sha256_file(cue.bin_path);
    manifest.supported = manifest.bin_sha256 == kSupportedUsaBinSha256;
    DiscReader disc(cue.bin_path);
    manifest.sector_count = disc.sector_count();
    for (const auto& raw_entry : inventory_iso(disc)) {
        if (raw_entry.directory) {
            continue;
        }
        IsoFileEntry entry;
        entry.path = raw_entry.path;
        entry.lba = raw_entry.lba;
        entry.iso_size = raw_entry.size;
        entry.sector_count = static_cast<std::uint32_t>(
            (raw_entry.size + kIsoLogicalSectorSize - 1) / kIsoLogicalSectorSize);
        entry.raw_extent_preserved = needs_raw_extent(entry.path);
        hash_entry(disc, entry);
        manifest.files.push_back(std::move(entry));
    }
    return manifest;
}

const IsoFileEntry& find_file(const DiscManifest& manifest, const std::string& path) {
    const auto found = std::find_if(manifest.files.begin(), manifest.files.end(), [&](const auto& file) {
        return file.path == path;
    });
    if (found == manifest.files.end()) {
        throw Error("required disc file is missing: " + path);
    }
    return *found;
}

ByteVector read_disc_file(const DiscReader& disc, const DiscManifest& manifest, const std::string& path) {
    const auto& file = find_file(manifest, path);
    return disc.read_iso_projection(file.lba, file.iso_size);
}

} // namespace

CueSheet parse_cue(const std::filesystem::path& cue_path) {
    std::ifstream input(cue_path, std::ios::binary);
    ensure_stream(input.is_open(), "cannot open CUE: " + fmplatform::path_to_utf8(cue_path));
    std::string text((std::istreambuf_iterator<char>(input)), std::istreambuf_iterator<char>());
    if (text.empty()) {
        throw Error("CUE is empty");
    }

    std::string filename;
    std::size_t file_count = 0;
    std::size_t track_count = 0;
    std::size_t index_count = 0;
    bool correct_track = false;
    bool correct_index = false;
    std::istringstream lines(text);
    std::string line;
    while (std::getline(lines, line)) {
        line = trim(line);
        if (line.empty() || line[0] == '#') {
            continue;
        }
        const auto upper = uppercase(line);
        if (upper.rfind("FILE ", 0) == 0) {
            ++file_count;
            const auto first_quote = line.find('"');
            const auto last_quote = line.rfind('"');
            if (first_quote == std::string::npos || last_quote <= first_quote ||
                uppercase(trim(line.substr(last_quote + 1))) != "BINARY") {
                throw Error("CUE FILE line must use a quoted BINARY filename");
            }
            filename = line.substr(first_quote + 1, last_quote - first_quote - 1);
        } else if (upper.rfind("TRACK ", 0) == 0) {
            ++track_count;
            correct_track = upper == "TRACK 01 MODE2/2352";
        } else if (upper.rfind("INDEX ", 0) == 0) {
            ++index_count;
            correct_index = upper == "INDEX 01 00:00:00";
        }
    }
    if (file_count != 1 || track_count != 1 || index_count != 1 || !correct_track || !correct_index) {
        throw Error("only a single TRACK 01 MODE2/2352 with INDEX 01 00:00:00 is supported");
    }
    if (filename.empty() || filename.find('/') != std::string::npos ||
        filename.find('\\') != std::string::npos) {
        throw Error("CUE BIN must be a filename beside the CUE, not another path");
    }
    auto bin_path = cue_path.parent_path() / fmplatform::path_from_utf8(filename);
    if (!std::filesystem::is_regular_file(bin_path)) {
        throw Error("CUE-referenced BIN does not exist: " + fmplatform::path_to_utf8(bin_path));
    }
    return {std::filesystem::absolute(cue_path), std::filesystem::absolute(bin_path), filename,
            "MODE2/2352"};
}

std::string sha256_file(const std::filesystem::path& path) {
    std::ifstream input(path, std::ios::binary);
    ensure_stream(input.is_open(), "cannot hash file: " + fmplatform::path_to_utf8(path));
    Sha256 hash;
    std::array<std::uint8_t, 1024 * 1024> buffer{};
    while (input) {
        input.read(reinterpret_cast<char*>(buffer.data()), static_cast<std::streamsize>(buffer.size()));
        const auto count = input.gcount();
        if (count > 0) {
            hash.update(buffer.data(), static_cast<std::size_t>(count));
        }
    }
    if (!input.eof()) {
        throw Error("failed while hashing file: " + fmplatform::path_to_utf8(path));
    }
    return hash.finish();
}

std::string sha256_string(const std::string& value) {
    Sha256 hash;
    hash.update(reinterpret_cast<const std::uint8_t*>(value.data()), value.size());
    return hash.finish();
}

InspectResult inspect_disc(const std::filesystem::path& cue_path) {
    const auto cue = parse_cue(cue_path);
    auto manifest = build_manifest(cue);
    return {manifest, disc_manifest_json(manifest, false)};
}

namespace {

std::string decode_text(const ByteVector& bytes, std::uint64_t offset, std::size_t max_length) {
    static const std::array<const char*, 92> table = [] {
        std::array<const char*, 92> result{};
        result[0] = " "; result[1] = "e"; result[2] = "t"; result[3] = "a";
        result[4] = "o"; result[5] = "i"; result[6] = "n"; result[7] = "s";
        result[8] = "r"; result[9] = "h"; result[10] = "l"; result[11] = ".";
        result[12] = "d"; result[13] = "u"; result[14] = "m"; result[15] = "c";
        result[16] = "g"; result[17] = "y"; result[18] = "w"; result[19] = "f";
        result[20] = "p"; result[21] = "b"; result[22] = "k"; result[23] = "!";
        result[24] = "A"; result[25] = "v"; result[26] = "I"; result[27] = "'";
        result[28] = "T"; result[29] = "S"; result[30] = "M"; result[31] = ",";
        result[32] = "D"; result[33] = "O"; result[34] = "W"; result[35] = "H";
        result[36] = "Y"; result[37] = "E"; result[38] = "R"; result[39] = "<";
        result[40] = ">"; result[41] = "G"; result[42] = "L"; result[43] = "C";
        result[44] = "N"; result[45] = "B"; result[46] = "?"; result[47] = "P";
        result[48] = "-"; result[49] = "F"; result[50] = "z"; result[51] = "K";
        result[52] = "j"; result[53] = "U"; result[54] = "x"; result[55] = "q";
        result[56] = "0"; result[57] = "V"; result[58] = "2"; result[59] = "J";
        result[60] = "#"; result[61] = "1"; result[62] = "Q"; result[63] = "Z";
        result[64] = "\""; result[65] = "3"; result[66] = "5"; result[67] = "&";
        result[68] = "/"; result[69] = "7"; result[70] = "X"; result[72] = ":";
        result[74] = "4"; result[75] = ")"; result[76] = "("; result[78] = "6";
        result[79] = "$"; result[80] = "*"; result[81] = ">"; result[84] = "<";
        result[85] = "a"; result[86] = "+"; result[87] = "8"; result[89] = "9";
        result[91] = "%";
        return result;
    }();

    if (offset >= bytes.size()) {
        throw Error("text pointer is outside the PS-X executable");
    }
    std::string result;
    for (std::size_t i = 0; i < max_length && offset + i < bytes.size(); ++i) {
        const auto value = bytes[static_cast<std::size_t>(offset + i)];
        if (value == 0xff) {
            return result;
        }
        if (value == 0xfe) {
            result.push_back('\n');
            continue;
        }
        if (value == 0xf8) {
            i += 2;
            continue;
        }
        if (value < table.size() && table[value] != nullptr) {
            result += table[value];
        } else {
            std::ostringstream unknown;
            unknown << '[' << std::hex << std::uppercase << std::setw(2) << std::setfill('0')
                    << static_cast<unsigned int>(value) << ']';
            result += unknown.str();
        }
    }
    throw Error("unterminated game text at executable offset " + std::to_string(offset));
}

std::string card_password(const ByteVector& wa, std::size_t index) {
    const auto offset = kWaStarchipTable + index * 8 + 4;
    const auto raw = read_u32_le(wa, offset);
    if (raw == 0xfffffffeU || raw == 0) {
        return {};
    }
    std::string result;
    result.reserve(8);
    for (int byte = 3; byte >= 0; --byte) {
        const auto value = wa[static_cast<std::size_t>(offset + byte)];
        const auto high = static_cast<unsigned int>(value >> 4U);
        const auto low = static_cast<unsigned int>(value & 0x0fU);
        if (high > 9 || low > 9) {
            throw Error("non-BCD card password at retail card " + std::to_string(index + 1));
        }
        result.push_back(static_cast<char>('0' + high));
        result.push_back(static_cast<char>('0' + low));
    }
    return result;
}

std::vector<CardDefinition> decode_cards(const ByteVector& slus, const ByteVector& wa) {
    if (slus.size() < kSlusCardStats + kNumCards * 4 ||
        slus.size() < kSlusLevelAttribute + kNumCards ||
        wa.size() < kWaStarchipTable + kNumCards * 8) {
        throw Error("SLUS or WA_MRG is too small for the USA retail tables");
    }
    std::vector<CardDefinition> cards;
    cards.reserve(kNumCards);
    for (std::size_t i = 0; i < kNumCards; ++i) {
        const auto packed = read_u32_le(slus, kSlusCardStats + i * 4);
        const auto level_attribute = slus[static_cast<std::size_t>(kSlusLevelAttribute + i)];
        const auto name_pointer = read_u16_le(slus, kSlusCardNamePointers + i * 2);
        const auto description_pointer = read_u16_le(slus, kSlusDescriptionPointers + i * 2);
        CardDefinition card;
        card.retail_id = static_cast<std::uint16_t>(i + 1);
        card.name = decode_text(slus, kSlusNamePoolDelta + name_pointer, 256);
        card.description = decode_text(slus, kSlusDescriptionPoolDelta + description_pointer, 1024);
        card.attack = static_cast<std::uint16_t>((packed & 0x1ffU) * 10U);
        card.defense = static_cast<std::uint16_t>(((packed >> 9U) & 0x1ffU) * 10U);
        // The game presents the high packed guardian-star nibble first.
        card.guardian_star_1 = static_cast<std::uint8_t>((packed >> 22U) & 0x0fU);
        card.guardian_star_2 = static_cast<std::uint8_t>((packed >> 18U) & 0x0fU);
        card.type = static_cast<std::uint8_t>((packed >> 26U) & 0x1fU);
        card.level = static_cast<std::uint8_t>(level_attribute & 0x0fU);
        card.attribute = static_cast<std::uint8_t>((level_attribute >> 4U) & 0x0fU);
        card.starchip_cost = read_u32_le(wa, kWaStarchipTable + i * 8);
        card.password = card_password(wa, i);
        const bool invalid_monster_fields =
            card.type < 20 && (card.guardian_star_1 >= 11 || card.guardian_star_2 >= 11 ||
                               card.attribute >= 6);
        if (card.type >= 24 || invalid_monster_fields || card.starchip_cost > 999999) {
            throw Error("invalid packed fields for retail card " + std::to_string(i + 1));
        }
        cards.push_back(std::move(card));
    }
    return cards;
}

std::vector<std::uint16_t> read_weight_array(const ByteVector& wa, std::uint64_t offset) {
    std::vector<std::uint16_t> values;
    values.reserve(kNumCards);
    for (std::size_t i = 0; i < kNumCards; ++i) {
        const auto value = read_u16_le(wa, offset + i * 2);
        if (value > 2048) {
            throw Error("duelist weight exceeds the PS1 RNG pool at offset " +
                        std::to_string(offset + i * 2));
        }
        values.push_back(value);
    }
    return values;
}

std::vector<DuelistDefinition> decode_duelists(const ByteVector& slus, const ByteVector& wa) {
    if (wa.size() < kWaDuelistTable + kNumDuelists * kWaDuelistStride) {
        throw Error("WA_MRG is too small for all 39 USA duelist records");
    }
    std::vector<DuelistDefinition> duelists;
    duelists.reserve(kNumDuelists);
    for (std::size_t i = 0; i < kNumDuelists; ++i) {
        DuelistDefinition duelist;
        duelist.retail_id = static_cast<std::uint8_t>(i + 1);
        const auto name_pointer = read_u16_le(slus, kSlusDuelistNamePointers + i * 2);
        duelist.name = decode_text(slus, kSlusNamePoolDelta + name_pointer, 256);
        const auto base = kWaDuelistTable + i * kWaDuelistStride;
        duelist.deck_weights = read_weight_array(wa, base + kWaDuelistDeck);
        duelist.sa_pow_weights = read_weight_array(wa, base + kWaDuelistSaPow);
        duelist.bcd_pow_weights = read_weight_array(wa, base + kWaDuelistBcdPow);
        duelist.sa_tec_weights = read_weight_array(wa, base + kWaDuelistSaTec);
        duelists.push_back(std::move(duelist));
    }
    return duelists;
}

std::vector<FusionDefinition> decode_fusions(const ByteVector& wa) {
    constexpr std::uint64_t table_size = 0x10000;
    if (wa.size() < kWaFusionTable + table_size) {
        throw Error("WA_MRG is too small for the fusion table");
    }
    std::vector<FusionDefinition> fusions;
    for (std::size_t first = 0; first < kNumCards; ++first) {
        auto position = static_cast<std::uint64_t>(read_u16_le(wa, kWaFusionTable + 2 + first * 2));
        if (position == 0) {
            continue;
        }
        if (position >= table_size) {
            throw Error("fusion pointer leaves the 64 KiB fusion table");
        }
        auto count = static_cast<std::size_t>(wa[static_cast<std::size_t>(kWaFusionTable + position++)]);
        if (count == 0) {
            if (position >= table_size) {
                throw Error("truncated extended fusion count");
            }
            count = 511U - wa[static_cast<std::size_t>(kWaFusionTable + position++)];
        }
        std::size_t decoded = 0;
        while (decoded < count) {
            if (position + 5 > table_size) {
                throw Error("fusion record leaves the 64 KiB fusion table");
            }
            const auto control = wa[static_cast<std::size_t>(kWaFusionTable + position)];
            const auto b1 = wa[static_cast<std::size_t>(kWaFusionTable + position + 1)];
            const auto b2 = wa[static_cast<std::size_t>(kWaFusionTable + position + 2)];
            const auto b3 = wa[static_cast<std::size_t>(kWaFusionTable + position + 3)];
            const auto b4 = wa[static_cast<std::size_t>(kWaFusionTable + position + 4)];
            const auto append = [&](std::uint16_t second, std::uint16_t result) {
                if (second < 1 || second > kNumCards || result < 1 || result > kNumCards) {
                    throw Error("fusion contains an invalid retail card ID");
                }
                fusions.push_back({static_cast<std::uint16_t>(first + 1), second, result});
            };
            append(static_cast<std::uint16_t>(((control & 0x03U) << 8U) | b1),
                   static_cast<std::uint16_t>((((control >> 2U) & 0x03U) << 8U) | b2));
            ++decoded;
            if (decoded < count) {
                append(static_cast<std::uint16_t>((((control >> 4U) & 0x03U) << 8U) | b3),
                       static_cast<std::uint16_t>((((control >> 6U) & 0x03U) << 8U) | b4));
                ++decoded;
            }
            position += 5;
        }
    }
    if (fusions.size() != 25131) {
        throw Error("fusion count mismatch: expected 25131, decoded " +
                    std::to_string(fusions.size()));
    }
    return fusions;
}

std::vector<EquipDefinition> decode_equips(const ByteVector& wa) {
    constexpr std::uint64_t table_size = 0x2800;
    if (wa.size() < kWaEquipTable + table_size) {
        throw Error("WA_MRG is too small for the equipment table");
    }
    std::vector<EquipDefinition> equips;
    std::uint64_t position = 0;
    while (position + 2 <= table_size) {
        const auto equip_id = read_u16_le(wa, kWaEquipTable + position);
        position += 2;
        if (equip_id == 0) {
            return equips;
        }
        if (equip_id > kNumCards || position + 2 > table_size) {
            throw Error("malformed equipment table header");
        }
        const auto count = read_u16_le(wa, kWaEquipTable + position);
        position += 2;
        if (count == 0 || count > kNumCards || position + count * 2 > table_size) {
            throw Error("malformed equipment compatibility count");
        }
        EquipDefinition equip;
        equip.equip_card = equip_id;
        equip.compatible_monsters.reserve(count);
        for (std::size_t i = 0; i < count; ++i) {
            const auto monster = read_u16_le(wa, kWaEquipTable + position);
            position += 2;
            if (monster < 1 || monster > kNumCards) {
                throw Error("equipment table contains an invalid retail card ID");
            }
            equip.compatible_monsters.push_back(monster);
        }
        equips.push_back(std::move(equip));
    }
    throw Error("equipment table has no zero terminator");
}

RetailCatalog decode_catalog(const CueSheet& cue, const DiscManifest& manifest) {
    if (!manifest.supported) {
        throw Error("retail decoding is locked to the supported USA BIN SHA-256");
    }
    DiscReader disc(cue.bin_path);
    const auto slus = read_disc_file(disc, manifest, "SLUS_014.11");
    const auto wa = read_disc_file(disc, manifest, "DATA/WA_MRG.MRG");
    RetailCatalog catalog;
    catalog.cards = decode_cards(slus, wa);
    catalog.duelists = decode_duelists(slus, wa);
    catalog.fusions = decode_fusions(wa);
    catalog.equips = decode_equips(wa);
    if (catalog.cards.size() != kNumCards || catalog.duelists.size() != kNumDuelists ||
        catalog.cards.front().name != "Blue-eyes White Dragon" ||
        catalog.cards.front().attack != 3000 || catalog.cards.front().defense != 2500 ||
        catalog.cards.front().level != 8 || catalog.cards.front().password != "89631139" ||
        catalog.cards.front().starchip_cost != 999999) {
        throw Error("supported retail catalog failed Blue-Eyes/count acceptance probes");
    }
    return catalog;
}

constexpr std::array<const char*, 24> kCardTypeNames = {
    "Dragon", "Spellcaster", "Zombie", "Warrior", "Beast-Warrior", "Beast",
    "Winged Beast", "Fiend", "Fairy", "Insect", "Dinosaur", "Reptile", "Fish",
    "Sea Serpent", "Machine", "Thunder", "Aqua", "Pyro", "Rock", "Plant",
    "Magic", "Trap", "Ritual", "Equip",
};
constexpr std::array<const char*, 11> kGuardianStarNames = {
    "None", "Mars", "Jupiter", "Saturn", "Uranus", "Pluto", "Neptune", "Mercury",
    "Sun", "Moon", "Venus",
};
constexpr std::array<const char*, 6> kAttributeNames = {
    "Light", "Dark", "Earth", "Water", "Fire", "Wind",
};

const char* guardian_star_name(std::uint8_t id) {
    return id < kGuardianStarNames.size() ? kGuardianStarNames[id] : "N/A";
}

const char* attribute_name(std::uint8_t id) {
    return id < kAttributeNames.size() ? kAttributeNames[id] : "N/A";
}

std::string retail_id(std::uint16_t id) {
    std::ostringstream out;
    out << "retail:" << std::setw(4) << std::setfill('0') << id;
    return out.str();
}

void write_weight_array(std::ostringstream& out, const std::vector<std::uint16_t>& values) {
    out << '[';
    for (std::size_t i = 0; i < values.size(); ++i) {
        if (i != 0) out << ',';
        out << values[i];
    }
    out << ']';
}

} // namespace

RetailCatalog decode_retail_catalog(const std::filesystem::path& cue_path) {
    const auto cue = parse_cue(cue_path);
    const auto manifest = build_manifest(cue);
    return decode_catalog(cue, manifest);
}

std::string disc_manifest_json(const DiscManifest& manifest, bool imported) {
    std::ostringstream out;
    out.imbue(std::locale::classic());
    out << "{\n"
        << "  \"schema\": \"fm.disc-manifest.v1\",\n"
        << "  \"cache_version\": " << manifest.cache_version << ",\n"
        << "  \"extraction_status\": \"" << (imported ? "complete" : "not_imported") << "\",\n"
        << "  \"source\": {\"bin_filename\": " << json_escape(manifest.bin_filename)
        << ", \"bin_sha256\": \"" << manifest.bin_sha256 << "\", \"bin_size\": "
        << manifest.bin_size << ", \"sector_count\": " << manifest.sector_count
        << ", \"track_mode\": \"MODE2/2352\"},\n"
        << "  \"support\": {\"supported\": " << (manifest.supported ? "true" : "false")
        << ", \"profile\": "
        << (manifest.supported ? "\"usa-slus-01411-v1\"" : "null") << "},\n"
        << "  \"filesystem\": {\"format\": \"ISO9660\", \"pvd_lba\": 16, \"files\": [\n";
    for (std::size_t i = 0; i < manifest.files.size(); ++i) {
        const auto& file = manifest.files[i];
        out << "    {\"path\": " << json_escape(file.path) << ", \"lba\": " << file.lba
            << ", \"iso_size\": " << file.iso_size << ", \"sector_count\": "
            << file.sector_count << ", \"form1_sectors\": " << file.form1_sector_count
            << ", \"form2_sectors\": " << file.form2_sector_count
            << ", \"logical_sha256\": \"" << file.logical_sha256 << "\""
            << ", \"logical_path\": "
            << (imported ? json_escape("files/" + file.path) : "null")
            << ", \"raw_extent\": ";
        if (file.raw_extent_preserved) {
            out << "{\"lba\": " << file.lba << ", \"sector_count\": " << file.sector_count
                << ", \"bytes\": " << static_cast<std::uint64_t>(file.sector_count) * kRawSectorSize
                << ", \"sha256\": \"" << file.raw_extent_sha256 << "\", \"path\": "
                << (imported ? json_escape("raw/" + file.path + ".raw2352") : "null") << '}';
        } else {
            out << "null";
        }
        out << '}' << (i + 1 == manifest.files.size() ? "\n" : ",\n");
    }
    out << "  ]}\n}\n";
    return out.str();
}

std::string cards_json(const std::vector<CardDefinition>& cards) {
    std::ostringstream out;
    out << "{\n  \"schema\": \"fm.cards.v1\",\n  \"cards\": [\n";
    for (std::size_t i = 0; i < cards.size(); ++i) {
        const auto& card = cards[i];
        out << "    {\"id\": \"" << retail_id(card.retail_id) << "\", \"retail_id\": "
            << card.retail_id << ", \"name\": " << json_escape(card.name)
            << ", \"description\": " << json_escape(card.description)
            << ", \"attack\": " << card.attack << ", \"defense\": " << card.defense
            << ", \"guardian_star_1\": {\"id\": " << static_cast<unsigned int>(card.guardian_star_1)
            << ", \"name\": " << json_escape(guardian_star_name(card.guardian_star_1)) << "}"
            << ", \"guardian_star_2\": {\"id\": " << static_cast<unsigned int>(card.guardian_star_2)
            << ", \"name\": " << json_escape(guardian_star_name(card.guardian_star_2)) << "}"
            << ", \"type\": {\"id\": " << static_cast<unsigned int>(card.type)
            << ", \"name\": " << json_escape(kCardTypeNames[card.type]) << "}"
            << ", \"level\": " << static_cast<unsigned int>(card.level)
            << ", \"attribute\": {\"id\": " << static_cast<unsigned int>(card.attribute)
            << ", \"name\": " << json_escape(attribute_name(card.attribute)) << "}"
            << ", \"starchip_cost\": " << card.starchip_cost << ", \"password\": "
            << (card.password.empty() ? "null" : json_escape(card.password))
            << ", \"images\": {\"thumbnail\": \"images/thumbnails/"
            << std::setw(4) << std::setfill('0') << card.retail_id << ".png\", \"full\": \"images/full/"
            << std::setw(4) << std::setfill('0') << card.retail_id << ".png\"}}"
            << (i + 1 == cards.size() ? "\n" : ",\n");
    }
    out << "  ]\n}\n";
    return out.str();
}

std::string duelists_json(const std::vector<DuelistDefinition>& duelists) {
    std::ostringstream out;
    out << "{\n  \"schema\": \"fm.duelists.v1\",\n  \"weight_semantics\": \"uint16 cumulative-selection weights over 722 retail card IDs\",\n"
        << "  \"duelists\": [\n";
    for (std::size_t i = 0; i < duelists.size(); ++i) {
        const auto& duelist = duelists[i];
        out << "    {\"id\": \"retail:duelist:" << std::setw(2) << std::setfill('0')
            << static_cast<unsigned int>(duelist.retail_id) << "\", \"retail_id\": "
            << static_cast<unsigned int>(duelist.retail_id) << ", \"name\": "
            << json_escape(duelist.name) << ", \"deck_weights\": ";
        write_weight_array(out, duelist.deck_weights);
        out << ", \"drop_weights\": {\"sa_pow\": ";
        write_weight_array(out, duelist.sa_pow_weights);
        out << ", \"bcd_pow\": ";
        write_weight_array(out, duelist.bcd_pow_weights);
        out << ", \"sa_tec\": ";
        write_weight_array(out, duelist.sa_tec_weights);
        out << "}}" << (i + 1 == duelists.size() ? "\n" : ",\n");
    }
    out << "  ]\n}\n";
    return out.str();
}

std::string fusions_json(const std::vector<FusionDefinition>& fusions) {
    std::ostringstream out;
    out << "{\n  \"schema\": \"fm.fusions.v1\",\n  \"count\": " << fusions.size()
        << ",\n  \"fusions\": [\n";
    for (std::size_t i = 0; i < fusions.size(); ++i) {
        const auto& fusion = fusions[i];
        out << "    {\"material_1\": \"" << retail_id(fusion.material_1)
            << "\", \"material_2\": \"" << retail_id(fusion.material_2)
            << "\", \"result\": \"" << retail_id(fusion.result) << "\"}"
            << (i + 1 == fusions.size() ? "\n" : ",\n");
    }
    out << "  ]\n}\n";
    return out.str();
}

std::string equips_json(const std::vector<EquipDefinition>& equips) {
    std::ostringstream out;
    out << "{\n  \"schema\": \"fm.equips.v1\",\n  \"equips\": [\n";
    for (std::size_t i = 0; i < equips.size(); ++i) {
        const auto& equip = equips[i];
        out << "    {\"equip_card\": \"" << retail_id(equip.equip_card)
            << "\", \"compatible_monsters\": [";
        for (std::size_t j = 0; j < equip.compatible_monsters.size(); ++j) {
            if (j != 0) out << ',';
            out << '"' << retail_id(equip.compatible_monsters[j]) << '"';
        }
        out << "]}" << (i + 1 == equips.size() ? "\n" : ",\n");
    }
    out << "  ]\n}\n";
    return out.str();
}

namespace {

std::string lowercase_ascii(std::string_view value) {
    std::string result(value);
    std::transform(result.begin(), result.end(), result.begin(), [](unsigned char c) {
        return static_cast<char>(std::tolower(c));
    });
    return result;
}

void write_native_cards(std::ostringstream& out, const std::vector<CardDefinition>& cards) {
    out << '[';
    for (std::size_t i = 0; i < cards.size(); ++i) {
        const auto& card = cards[i];
        if (i != 0) out << ',';
        out << "{\"id\":\"" << retail_id(card.retail_id) << "\",\"retail_id\":"
            << card.retail_id << ",\"name\":" << json_escape(card.name)
            << ",\"description\":" << json_escape(card.description)
            << ",\"attack\":" << card.attack << ",\"defense\":" << card.defense
            << ",\"guardian_star_1\":{\"id\":"
            << static_cast<unsigned int>(card.guardian_star_1) << ",\"name\":"
            << json_escape(lowercase_ascii(guardian_star_name(card.guardian_star_1))) << "}"
            << ",\"guardian_star_2\":{\"id\":"
            << static_cast<unsigned int>(card.guardian_star_2) << ",\"name\":"
            << json_escape(lowercase_ascii(guardian_star_name(card.guardian_star_2))) << "}"
            << ",\"type\":{\"id\":" << static_cast<unsigned int>(card.type)
            << ",\"name\":" << json_escape(lowercase_ascii(kCardTypeNames[card.type])) << "}"
            << ",\"level\":" << static_cast<unsigned int>(card.level)
            << ",\"attribute\":{\"id\":" << static_cast<unsigned int>(card.attribute)
            << ",\"name\":" << json_escape(lowercase_ascii(attribute_name(card.attribute))) << "}"
            << ",\"starchip_cost\":" << card.starchip_cost << ",\"password\":"
            << (card.password.empty() ? "null" : json_escape(card.password))
            << ",\"images\":{\"thumbnail\":\"images/thumbnails/"
            << std::setw(4) << std::setfill('0') << card.retail_id
            << ".png\",\"full\":\"images/full/" << std::setw(4) << std::setfill('0')
            << card.retail_id << ".png\"}}";
    }
    out << ']';
}

void write_native_duelists(std::ostringstream& out,
                           const std::vector<DuelistDefinition>& duelists) {
    out << '[';
    for (std::size_t i = 0; i < duelists.size(); ++i) {
        const auto& duelist = duelists[i];
        if (i != 0) out << ',';
        out << "{\"id\":\"retail:duelist:" << std::setw(2) << std::setfill('0')
            << static_cast<unsigned int>(duelist.retail_id) << "\",\"retail_id\":"
            << static_cast<unsigned int>(duelist.retail_id) << ",\"name\":"
            << json_escape(duelist.name) << ",\"deck_weights\":";
        write_weight_array(out, duelist.deck_weights);
        out << ",\"drop_pools\":{\"sa_pow\":";
        write_weight_array(out, duelist.sa_pow_weights);
        out << ",\"bcd_pow\":";
        write_weight_array(out, duelist.bcd_pow_weights);
        out << ",\"sa_tec\":";
        write_weight_array(out, duelist.sa_tec_weights);
        out << "}}";
    }
    out << ']';
}

void write_native_fusions(std::ostringstream& out,
                          const std::vector<FusionDefinition>& fusions) {
    out << '[';
    for (std::size_t i = 0; i < fusions.size(); ++i) {
        const auto& fusion = fusions[i];
        if (i != 0) out << ',';
        out << "{\"id\":\"retail:fusion:" << std::setw(5) << std::setfill('0') << i + 1
            << "\",\"material_1\":\"" << retail_id(fusion.material_1)
            << "\",\"material_2\":\"" << retail_id(fusion.material_2)
            << "\",\"result\":\"" << retail_id(fusion.result) << "\"}";
    }
    out << ']';
}

void write_native_equips(std::ostringstream& out,
                         const std::vector<EquipDefinition>& equips) {
    out << '[';
    for (std::size_t i = 0; i < equips.size(); ++i) {
        const auto& equip = equips[i];
        if (i != 0) out << ',';
        out << "{\"id\":\"retail:equip:" << std::setw(4) << std::setfill('0')
            << equip.equip_card << "\",\"equip_card\":\"" << retail_id(equip.equip_card)
            << "\",\"compatible_monsters\":[";
        for (std::size_t j = 0; j < equip.compatible_monsters.size(); ++j) {
            if (j != 0) out << ',';
            out << '"' << retail_id(equip.compatible_monsters[j]) << '"';
        }
        out << "]}";
    }
    out << ']';
}

void write_cache_file(std::ostringstream& out,
                      std::string_view path,
                      const std::string& contents) {
    out << "{\"path\":" << json_escape(path) << ",\"sha256\":\""
        << sha256_string(contents) << "\"}";
}

} // namespace

std::string native_payload_json(const RetailCatalog& catalog) {
    std::ostringstream out;
    out.imbue(std::locale::classic());
    out << "{\"cards\":";
    write_native_cards(out, catalog.cards);
    out << ",\"duelists\":";
    write_native_duelists(out, catalog.duelists);
    out << ",\"fusion_rules\":";
    write_native_fusions(out, catalog.fusions);
    out << ",\"equipment_rules\":";
    write_native_equips(out, catalog.equips);
    out << '}';
    return out.str();
}

std::string native_payload_sha256(const RetailCatalog& catalog) {
    return sha256_string(native_payload_json(catalog));
}

std::string native_content_json(const DiscManifest& manifest,
                                const RetailCatalog& catalog,
                                const std::string& assets_manifest) {
    if (!manifest.supported) {
        throw Error("native content serialization is locked to the supported USA disc");
    }
    if (catalog.cards.size() != kNumCards || catalog.duelists.size() != kNumDuelists ||
        catalog.fusions.size() != 25131 || catalog.equips.size() != 34) {
        throw Error("native content catalog does not have the locked USA retail counts");
    }
    for (const auto& duelist : catalog.duelists) {
        const auto valid_pool = [](const std::vector<std::uint16_t>& pool) {
            std::uint64_t total = 0;
            for (const auto weight : pool) total += weight;
            return pool.size() == kNumCards && total == 2048;
        };
        if (!valid_pool(duelist.deck_weights) || !valid_pool(duelist.sa_pow_weights) ||
            !valid_pool(duelist.bcd_pow_weights) || !valid_pool(duelist.sa_tec_weights)) {
            throw Error("native content duelist pools must contain 722 weights totaling 2048");
        }
    }
    const auto payload = native_payload_json(catalog);
    const auto payload_hash = sha256_string(payload);
    if (payload_hash != kSupportedUsaNativePayloadSha256) {
        throw Error("native content payload differs from the locked version-1 USA contract");
    }
    const auto cards = cards_json(catalog.cards);
    const auto duelists = duelists_json(catalog.duelists);
    const auto fusions = fusions_json(catalog.fusions);
    const auto equips = equips_json(catalog.equips);
    const auto disc = disc_manifest_json(manifest, true);

    std::ostringstream out;
    out.imbue(std::locale::classic());
    out << "{\n"
        << "  \"schema\": \"fm.native-content.v1\",\n"
        << "  \"contract_version\": 1,\n"
        << "  \"cache_version\": " << manifest.cache_version << ",\n"
        << "  \"profile\": \"usa-slus-01411-v1\",\n"
        << "  \"source\": {\"disc_id\": \"SLUS_014.11\", \"cue_filename\": "
        << json_escape(manifest.cue_filename) << ", \"cue_sha256\": \""
        << manifest.cue_sha256 << "\", \"bin_filename\": "
        << json_escape(manifest.bin_filename) << ", \"bin_sha256\": \""
        << manifest.bin_sha256 << "\", \"bin_size\": " << manifest.bin_size
        << ", \"sector_count\": " << manifest.sector_count
        << ", \"track_mode\": \"MODE2/2352\"},\n"
        << "  \"normalized_payload_sha256\": \"" << payload_hash << "\",\n"
        << "  \"counts\": {\"cards\": " << catalog.cards.size()
        << ", \"duelists\": " << catalog.duelists.size()
        << ", \"fusion_rules\": " << catalog.fusions.size()
        << ", \"equipment_rules\": " << catalog.equips.size()
        << ", \"deck_weights_per_duelist\": 722, \"drop_weights_per_pool\": 722"
        << ", \"thumbnails\": 722, \"full_art\": 722},\n"
        << "  \"weight_semantics\": {\"integer_type\": \"uint16\", "
           "\"card_order\": \"retail:0001..retail:0722\", \"pool_total\": 2048},\n"
        << "  \"cache_files\": {\n"
        << "    \"disc_manifest\": ";
    write_cache_file(out, "disc_manifest.json", disc);
    out << ",\n    \"assets_manifest\": ";
    write_cache_file(out, "assets_manifest.json", assets_manifest);
    out << ",\n    \"cards_catalog\": ";
    write_cache_file(out, "catalog/cards.json", cards);
    out << ",\n    \"duelists_catalog\": ";
    write_cache_file(out, "catalog/duelists.json", duelists);
    out << ",\n    \"fusions_catalog\": ";
    write_cache_file(out, "catalog/fusions.json", fusions);
    out << ",\n    \"equips_catalog\": ";
    write_cache_file(out, "catalog/equips.json", equips);
    out << "\n  },\n"
        << "  \"content\": " << payload << ",\n"
        << "  \"decode_status\": {\n"
        << "    \"available\": [\"card definitions and original text\", "
           "\"card shop costs and passwords\", \"card art and thumbnails\", "
           "\"duelist deck weights\", \"duelist rank drop weights\", "
           "\"fusion triples\", \"equipment compatibility\"],\n"
        << "    \"unavailable\": [\"ritual recipes and runtime card-effect behavior\", "
           "\"duelist AI strategy and duel scripting\", \"campaign and story state\", "
           "\"retail save serialization\", \"MODEL.MRG native 3D models and animation\", "
           "\"SU.MRG and SD_SE.DAT semantic audio maps\", "
           "\"runtime overlays and presentation timelines\"]\n"
        << "  }\n"
        << "}\n";
    return out.str();
}

namespace {

void append_u32_be(ByteVector& out, std::uint32_t value) {
    out.push_back(static_cast<std::uint8_t>(value >> 24U));
    out.push_back(static_cast<std::uint8_t>(value >> 16U));
    out.push_back(static_cast<std::uint8_t>(value >> 8U));
    out.push_back(static_cast<std::uint8_t>(value));
}

std::uint32_t crc32(const std::uint8_t* data, std::size_t size) {
    std::uint32_t crc = 0xffffffffU;
    for (std::size_t i = 0; i < size; ++i) {
        crc ^= data[i];
        for (int bit = 0; bit < 8; ++bit) {
            crc = (crc & 1U) != 0 ? (crc >> 1U) ^ 0xedb88320U : crc >> 1U;
        }
    }
    return crc ^ 0xffffffffU;
}

std::uint32_t adler32(const ByteVector& bytes) {
    constexpr std::uint32_t modulus = 65521;
    std::uint32_t a = 1;
    std::uint32_t b = 0;
    for (const auto value : bytes) {
        a = (a + value) % modulus;
        b = (b + a) % modulus;
    }
    return (b << 16U) | a;
}

void append_png_chunk(ByteVector& png, const char type[4], const ByteVector& data) {
    append_u32_be(png, static_cast<std::uint32_t>(data.size()));
    const auto crc_start = png.size();
    png.insert(png.end(), type, type + 4);
    png.insert(png.end(), data.begin(), data.end());
    append_u32_be(png, crc32(png.data() + crc_start, png.size() - crc_start));
}

ByteVector zlib_store(const ByteVector& raw) {
    ByteVector out;
    out.reserve(raw.size() + raw.size() / 65535 * 5 + 16);
    out.push_back(0x78);
    out.push_back(0x01);
    std::size_t offset = 0;
    while (offset < raw.size()) {
        const auto amount = std::min<std::size_t>(65535, raw.size() - offset);
        const bool final = offset + amount == raw.size();
        out.push_back(final ? 0x01 : 0x00);
        const auto length = static_cast<std::uint16_t>(amount);
        const auto inverse = static_cast<std::uint16_t>(~length);
        out.push_back(static_cast<std::uint8_t>(length));
        out.push_back(static_cast<std::uint8_t>(length >> 8U));
        out.push_back(static_cast<std::uint8_t>(inverse));
        out.push_back(static_cast<std::uint8_t>(inverse >> 8U));
        out.insert(out.end(), raw.begin() + static_cast<std::ptrdiff_t>(offset),
                   raw.begin() + static_cast<std::ptrdiff_t>(offset + amount));
        offset += amount;
    }
    append_u32_be(out, adler32(raw));
    return out;
}

ByteVector encode_png(const ByteVector& rgba, std::uint32_t width, std::uint32_t height) {
    if (rgba.size() != static_cast<std::size_t>(width) * height * 4) {
        throw Error("RGBA byte count does not match PNG dimensions");
    }
    ByteVector png = {137, 80, 78, 71, 13, 10, 26, 10};
    ByteVector header;
    append_u32_be(header, width);
    append_u32_be(header, height);
    header.insert(header.end(), {8, 6, 0, 0, 0});
    append_png_chunk(png, "IHDR", header);

    ByteVector scanlines;
    const auto row_size = static_cast<std::size_t>(width) * 4;
    scanlines.reserve((row_size + 1) * height);
    for (std::uint32_t y = 0; y < height; ++y) {
        scanlines.push_back(0);
        const auto first = rgba.begin() + static_cast<std::ptrdiff_t>(y * row_size);
        scanlines.insert(scanlines.end(), first, first + static_cast<std::ptrdiff_t>(row_size));
    }
    append_png_chunk(png, "IDAT", zlib_store(scanlines));
    append_png_chunk(png, "IEND", {});
    return png;
}

void append_rgb555(ByteVector& rgba, std::uint16_t value) {
    const auto expand = [](std::uint16_t component) {
        return static_cast<std::uint8_t>((component * 255U + 15U) / 31U);
    };
    rgba.push_back(expand(value & 0x1fU));
    rgba.push_back(expand((value >> 5U) & 0x1fU));
    rgba.push_back(expand((value >> 10U) & 0x1fU));
    rgba.push_back(255);
}

ByteVector thumbnail_png(const ByteVector& wa, std::size_t index) {
    const auto base = kWaThumbnailStart + index * kWaThumbnailBlockSize;
    if (base + kWaThumbnailPalette + 64 * 2 > wa.size()) {
        throw Error("thumbnail record is outside WA_MRG");
    }
    ByteVector rgba;
    rgba.reserve(kThumbnailWidth * kThumbnailHeight * 4);
    for (std::size_t pixel = 0; pixel < kThumbnailWidth * kThumbnailHeight; ++pixel) {
        const auto palette_index = wa[static_cast<std::size_t>(base + pixel)];
        if (palette_index >= 64) {
            throw Error("thumbnail palette index exceeds the 64-color CLUT");
        }
        append_rgb555(rgba, read_u16_le(wa, base + kWaThumbnailPalette + palette_index * 2));
    }
    return encode_png(rgba, kThumbnailWidth, kThumbnailHeight);
}

ByteVector full_art_png(const ByteVector& wa, std::size_t index) {
    const auto base = kWaFullArtStart + index * kWaFullArtBlockSize;
    if (base + kWaFullArtPalette + 256 * 2 > wa.size()) {
        throw Error("full-art record is outside WA_MRG");
    }
    ByteVector rgba;
    rgba.reserve(kFullArtWidth * kFullArtHeight * 4);
    for (std::size_t pixel = 0; pixel < kFullArtWidth * kFullArtHeight; ++pixel) {
        const auto palette_index = wa[static_cast<std::size_t>(base + pixel)];
        append_rgb555(rgba, read_u16_le(wa, base + kWaFullArtPalette + palette_index * 2));
    }
    return encode_png(rgba, kFullArtWidth, kFullArtHeight);
}

void append_retail_ui_rgb555(ByteVector& rgba, std::uint16_t value) {
    const auto expand = [](std::uint16_t component) {
        return static_cast<std::uint8_t>((component * 255U + 15U) / 31U);
    };
    rgba.push_back(expand(value & 0x1fU));
    rgba.push_back(expand((value >> 5U) & 0x1fU));
    rgba.push_back(expand((value >> 10U) & 0x1fU));
    // PS1 textured primitives discard a zero texel. The STP bit alone does
    // not define a blend result, so the static PNG keeps every nonzero CLUT
    // entry opaque and the manifest retains each raw 16-bit palette value.
    rgba.push_back(value == 0 ? 0 : 255);
}

ByteVector byte_slice(const ByteVector& bytes,
                      std::uint64_t offset,
                      std::uint64_t length,
                      std::string_view label) {
    if (offset > bytes.size() || length > bytes.size() - offset) {
        throw Error(std::string(label) + " is outside its source file");
    }
    const auto first = bytes.begin() + static_cast<std::ptrdiff_t>(offset);
    return ByteVector(first, first + static_cast<std::ptrdiff_t>(length));
}

ByteVector retail_ui_page_png(const ByteVector& wa,
                              std::uint64_t page_offset,
                              std::uint64_t palette_offset) {
    if (page_offset > wa.size() || kRetailUiPageLength > wa.size() - page_offset ||
        palette_offset > wa.size() || kRetailUiPaletteLength > wa.size() - palette_offset) {
        throw Error("retail UI P4 page or RGB555 palette is outside WA_MRG");
    }
    ByteVector rgba;
    rgba.reserve(kRetailUiPageWidth * kRetailUiPageHeight * 4);
    for (std::size_t pixel = 0; pixel < kRetailUiPageWidth * kRetailUiPageHeight; ++pixel) {
        const auto packed = wa[static_cast<std::size_t>(page_offset + pixel / 2)];
        const auto palette_index = static_cast<std::uint8_t>(
            pixel % 2 == 0 ? packed & 0x0fU : packed >> 4U);
        append_retail_ui_rgb555(
            rgba, read_u16_le(wa, palette_offset + static_cast<std::uint64_t>(palette_index) * 2));
    }
    return encode_png(rgba, kRetailUiPageWidth, kRetailUiPageHeight);
}

struct LegacyRetailUiAssetSpec {
    std::string_view id;
    std::string_view semantic;
    std::string_view path;
    std::uint64_t page_offset;
    std::uint64_t palette_offset;
};

constexpr std::array<LegacyRetailUiAssetSpec, 4> kLegacyRetailUiAssetSpecs = {{
    {"story-panel-page-palette-0", "story panel texture page, palette 0",
     "pages/story-panel-palette-0.png", kWaStoryPanelPage, kWaStoryPanelPalette0},
    {"story-panel-page-palette-1", "story panel texture page, palette 1",
     "pages/story-panel-palette-1.png", kWaStoryPanelPage, kWaStoryPanelPalette1},
    {"retail-font-page", "retail font texture page",
     "pages/retail-font.png", kWaRetailFontPage, kWaRetailFontPalette},
    {"general-ui-icon-page", "general UI and icon texture page",
     "pages/general-ui-icons.png", kWaGeneralUiIconPage, kWaGeneralUiIconPalette},
}};

struct LegacyRetailUiAssetRecord {
    LegacyRetailUiAssetSpec spec;
    ByteVector png;
    std::string page_sha256;
    std::string palette_sha256;
    std::string png_sha256;
    std::array<std::uint16_t, 16> palette{};
};

std::vector<LegacyRetailUiAssetRecord> decode_legacy_retail_ui_assets(const ByteVector& wa) {
    std::vector<LegacyRetailUiAssetRecord> assets;
    assets.reserve(kLegacyRetailUiAssetSpecs.size());
    for (const auto& spec : kLegacyRetailUiAssetSpecs) {
        LegacyRetailUiAssetRecord asset;
        asset.spec = spec;
        const auto page = byte_slice(wa, spec.page_offset, kRetailUiPageLength,
                                     "retail UI P4 page");
        const auto palette = byte_slice(wa, spec.palette_offset, kRetailUiPaletteLength,
                                        "retail UI RGB555 palette");
        asset.png = retail_ui_page_png(wa, spec.page_offset, spec.palette_offset);
        asset.page_sha256 = sha256_bytes(page);
        asset.palette_sha256 = sha256_bytes(palette);
        asset.png_sha256 = sha256_bytes(asset.png);
        for (std::size_t i = 0; i < asset.palette.size(); ++i) {
            asset.palette[i] = read_u16_le(wa, spec.palette_offset + i * 2);
        }
        assets.push_back(std::move(asset));
    }
    return assets;
}

std::string hex_offset(std::uint64_t value, unsigned int width) {
    std::ostringstream out;
    out << "0x" << std::hex << std::uppercase << std::setw(static_cast<int>(width))
        << std::setfill('0') << value;
    return out.str();
}

std::string legacy_retail_ui_manifest_json(
    const DiscManifest& manifest,
    const ByteVector& wa,
    const std::vector<LegacyRetailUiAssetRecord>& assets) {
    if (!manifest.supported || assets.size() != kLegacyRetailUiAssetSpecs.size()) {
        throw Error("retail UI manifest requires the locked USA disc and all proven pages");
    }
    std::ostringstream out;
    out.imbue(std::locale::classic());
    out << "{\n"
        << "  \"schema\": \"fm.retail-ui-cache.v1\",\n"
        << "  \"contract_version\": 1,\n"
        << "  \"profile\": \"usa-slus-01411-retail-ui-v1\",\n"
        << "  \"source\": {\"disc_id\": \"SLUS_014.11\", \"bin_sha256\": \""
        << manifest.bin_sha256
        << "\", \"cache_file\": \"files/DATA/WA_MRG.MRG\", \"cache_file_sha256\": \""
        << sha256_bytes(wa) << "\"},\n"
        << "  \"decode\": {\"storage\": \"PS1 P4 indexed\", \"width\": 256, "
           "\"height\": 256, \"packed_page_length\": 32768, "
           "\"pixel_order\": \"row-major\", \"nibble_order\": \"low-then-high\", "
           "\"palette\": \"16-entry little-endian PS1 RGB555/STP\", "
           "\"png\": \"8-bit RGBA\", \"alpha_policy\": "
           "\"raw 0x0000 transparent; all other entries opaque; STP retained as raw values and not blended\"},\n"
        << "  \"path_base\": \"manifest-directory\",\n"
        << "  \"assets\": [\n";
    for (std::size_t i = 0; i < assets.size(); ++i) {
        const auto& asset = assets[i];
        out << "    {\"id\": " << json_escape(asset.spec.id)
            << ", \"semantic\": " << json_escape(asset.spec.semantic)
            << ", \"source\": {\"page_offset\": "
            << json_escape(hex_offset(asset.spec.page_offset, 8))
            << ", \"page_length\": 32768, \"page_sha256\": \""
            << asset.page_sha256 << "\", \"palette_offset\": "
            << json_escape(hex_offset(asset.spec.palette_offset, 8))
            << ", \"palette_length\": 32, \"palette_sha256\": \""
            << asset.palette_sha256 << "\", \"palette_rgb555le\": [";
        for (std::size_t palette_index = 0; palette_index < asset.palette.size();
             ++palette_index) {
            if (palette_index != 0) out << ',';
            out << json_escape(hex_offset(asset.palette[palette_index], 4));
        }
        out << "]}, \"png\": {\"path\": " << json_escape(asset.spec.path)
            << ", \"sha256\": \"" << asset.png_sha256
            << "\", \"width\": 256, \"height\": 256}}"
            << (i + 1 == assets.size() ? "\n" : ",\n");
    }
    out << "  ],\n"
        << "  \"boundary\": {\"proven\": "
           "\"static page offsets, packed pixels, CLUT offsets, raw palette values and deterministic decode\", "
           "\"not_claimed\": "
           "\"sprite rectangles, UVs, screen coordinates, draw order, runtime CLUT selection, blending or animation timing\"}\n"
        << "}\n";
    return out.str();
}

enum class RetailUiSource {
    wa,
    su,
};

enum class RetailUiStorage {
    p4,
    p8_two_columns,
};

struct RetailUiAssetSpec {
    std::string_view id;
    std::string_view semantic;
    std::string_view path;
    RetailUiSource source;
    RetailUiStorage storage;
    std::uint64_t page_offset;
    std::uint64_t page_length;
    std::uint64_t palette_offset;
    std::uint64_t palette_length;
};

constexpr std::size_t kPreviousRetailUiAssetCount = 8;

constexpr std::array<RetailUiAssetSpec, 9> kRetailUiAssetSpecs = {{
    {"story-panel-page-palette-0", "story panel texture page, palette 0",
     "pages/story-panel-palette-0.png", RetailUiSource::wa, RetailUiStorage::p4,
     kWaStoryPanelPage, kRetailUiPageLength, kWaStoryPanelPalette0,
     kRetailUiPaletteLength},
    {"story-panel-page-palette-1", "story panel texture page, palette 1",
     "pages/story-panel-palette-1.png", RetailUiSource::wa, RetailUiStorage::p4,
     kWaStoryPanelPage, kRetailUiPageLength, kWaStoryPanelPalette1,
     kRetailUiPaletteLength},
    {"retail-font-page", "retail font texture page", "pages/retail-font.png",
     RetailUiSource::wa, RetailUiStorage::p4, kWaRetailFontPage,
     kRetailUiPageLength, kWaRetailFontPalette, kRetailUiPaletteLength},
    {"general-ui-icon-page", "general UI and icon texture page",
     "pages/general-ui-icons.png", RetailUiSource::wa, RetailUiStorage::p4,
     kWaGeneralUiIconPage, kRetailUiPageLength, kWaGeneralUiIconPalette,
     kRetailUiPaletteLength},
    {"title-background-page", "title hieroglyph background texture page",
     "pages/title-background.png", RetailUiSource::su, RetailUiStorage::p4,
     kSuTitleBackgroundPage, kRetailUiPageLength, kSuTitleBackgroundPalette,
     kRetailUiPaletteLength},
    {"title-logo-page", "title and logo indexed page with logo palette",
     "pages/title-logo.png", RetailUiSource::su, RetailUiStorage::p8_two_columns,
     kSuTitleIndexedPage, kRetailUiP8PageLength, kSuTitleLogoPalette,
     kRetailUiP8PaletteLength},
    {"title-copyright-page", "title indexed page with copyright palette",
     "pages/title-copyright.png", RetailUiSource::su,
     RetailUiStorage::p8_two_columns, kSuTitleIndexedPage,
     kRetailUiP8PageLength, kSuTitleCopyrightPalette,
     kRetailUiP8PaletteLength},
    {"title-push-start-page", "title indexed page with Push Start palette",
     "pages/title-push-start.png", RetailUiSource::su,
     RetailUiStorage::p8_two_columns, kSuTitleIndexedPage,
     kRetailUiP8PageLength, kSuTitlePushStartPalette,
     kRetailUiP8PaletteLength},
    {"main-menu-label-page",
     "main menu label texture page with selected and unselected retail artwork",
     "pages/main-menu-labels.png", RetailUiSource::su,
     RetailUiStorage::p8_two_columns, kSuMainMenuLabelPage,
     kRetailUiP8PageLength, kSuMainMenuLabelPalette,
     kRetailUiP8PaletteLength},
}};

// Matched byte-for-byte against the name-entry GPU dump's initial VRAM.
// The right P8 page overlaps the cursor P4 page in VRAM; only its first
// 64 pixel columns are sampled by the background's final draw packet.
constexpr std::array<RetailUiAssetSpec, 4> kRetailUiV2AssetSpecs = {{
    {"name-entry-background-left", "name entry background P8 page at VRAM 256,256",
     "pages/name-entry-background-left.png", RetailUiSource::wa,
     RetailUiStorage::p8_two_columns, 0xf6f800, kRetailUiP8PageLength,
     0xf8fe00, kRetailUiP8PaletteLength},
    {"name-entry-background-right", "name entry background P8 page at VRAM 384,256; first 64 pixel columns used",
     "pages/name-entry-background-right.png", RetailUiSource::wa,
     RetailUiStorage::p8_two_columns, 0xf7f800, kRetailUiP8PageLength,
     0xf8fe00, kRetailUiP8PaletteLength},
    {"name-entry-cursor", "name entry cursor P4 page at VRAM 448,256",
     "pages/name-entry-cursor.png", RetailUiSource::wa, RetailUiStorage::p4,
     0xf87800, kRetailUiPageLength, 0xf8f800, kRetailUiPaletteLength},
    {"retail-font-orange", "retail font page with name entry orange command palette",
     "pages/retail-font-orange.png", RetailUiSource::wa, RetailUiStorage::p4,
     kWaRetailFontPage, kRetailUiPageLength, 0xb610a0, kRetailUiPaletteLength},
}};

struct RetailUiAssetRecord {
    RetailUiAssetSpec spec;
    ByteVector png;
    std::string page_sha256;
    std::string index_sha256;
    std::string palette_sha256;
    std::string png_sha256;
    std::string cache_file_sha256;
    std::vector<std::uint16_t> palette;
};

const ByteVector& retail_ui_source(const RetailUiAssetSpec& spec,
                                   const ByteVector& wa,
                                   const ByteVector& su) {
    return spec.source == RetailUiSource::wa ? wa : su;
}

std::string_view retail_ui_cache_file(const RetailUiAssetSpec& spec) {
    return spec.source == RetailUiSource::wa ? "files/DATA/WA_MRG.MRG"
                                             : "files/DATA/SU.MRG";
}

std::string_view retail_ui_storage_name(const RetailUiAssetSpec& spec) {
    return spec.storage == RetailUiStorage::p4 ? "PS1 P4 indexed"
                                                : "PS1 P8 indexed";
}

std::string_view retail_ui_source_layout(const RetailUiAssetSpec& spec) {
    return spec.storage == RetailUiStorage::p4
               ? "row-major 256x256; two pixels per byte; low nibble then high nibble"
               : "two sequential 128x256 columns; reassembled row-by-row into row-major 256x256";
}

ByteVector retail_ui_indices(const RetailUiAssetSpec& spec,
                             const ByteVector& source) {
    const auto page = byte_slice(source, spec.page_offset, spec.page_length,
                                 "retail UI indexed page");
    ByteVector indices(kRetailUiPageWidth * kRetailUiPageHeight);
    if (spec.storage == RetailUiStorage::p4) {
        if (page.size() != kRetailUiPageLength) {
            throw Error("retail UI P4 page has an unexpected length");
        }
        for (std::size_t pixel = 0; pixel < indices.size(); ++pixel) {
            const auto packed = page[pixel / 2];
            indices[pixel] = static_cast<std::uint8_t>(
                pixel % 2 == 0 ? packed & 0x0fU : packed >> 4U);
        }
        return indices;
    }

    if (page.size() != kRetailUiP8PageLength) {
        throw Error("retail UI P8 two-column page has an unexpected length");
    }
    constexpr std::size_t kColumnWidth = 128;
    constexpr std::size_t kColumnLength = kColumnWidth * kRetailUiPageHeight;
    for (std::size_t y = 0; y < kRetailUiPageHeight; ++y) {
        for (std::size_t x = 0; x < kColumnWidth; ++x) {
            indices[y * kRetailUiPageWidth + x] = page[y * kColumnWidth + x];
            indices[y * kRetailUiPageWidth + kColumnWidth + x] =
                page[kColumnLength + y * kColumnWidth + x];
        }
    }
    return indices;
}

RetailUiAssetRecord decode_retail_ui_asset(const RetailUiAssetSpec& spec,
                                           const ByteVector& wa,
                                           const ByteVector& su) {
    const auto& source = retail_ui_source(spec, wa, su);
    const auto page = byte_slice(source, spec.page_offset, spec.page_length,
                                 "retail UI indexed page");
    const auto palette_bytes = byte_slice(source, spec.palette_offset,
                                          spec.palette_length,
                                          "retail UI RGB555 palette");
    const auto indices = retail_ui_indices(spec, source);
    const auto palette_count = static_cast<std::size_t>(spec.palette_length / 2);
    RetailUiAssetRecord asset;
    asset.spec = spec;
    asset.page_sha256 = sha256_bytes(page);
    asset.index_sha256 = sha256_bytes(indices);
    asset.palette_sha256 = sha256_bytes(palette_bytes);
    asset.cache_file_sha256 = sha256_bytes(source);
    asset.palette.reserve(palette_count);
    for (std::size_t i = 0; i < palette_count; ++i) {
        asset.palette.push_back(read_u16_le(source, spec.palette_offset + i * 2));
    }
    ByteVector rgba;
    rgba.reserve(indices.size() * 4);
    for (const auto palette_index : indices) {
        if (palette_index >= asset.palette.size()) {
            throw Error("retail UI index exceeds its declared palette");
        }
        append_retail_ui_rgb555(rgba, asset.palette[palette_index]);
    }
    asset.png = encode_png(rgba, kRetailUiPageWidth, kRetailUiPageHeight);
    asset.png_sha256 = sha256_bytes(asset.png);
    return asset;
}

std::vector<RetailUiAssetRecord> decode_retail_ui_assets(
    const ByteVector& wa,
    const ByteVector& su,
    std::size_t asset_count = kRetailUiAssetSpecs.size()) {
    if (asset_count > kRetailUiAssetSpecs.size()) {
        throw Error("retail UI asset contract exceeds the proven page table");
    }
    std::vector<RetailUiAssetRecord> assets;
    assets.reserve(asset_count);
    for (std::size_t i = 0; i < asset_count; ++i) {
        assets.push_back(decode_retail_ui_asset(kRetailUiAssetSpecs[i], wa, su));
    }
    return assets;
}

std::string title_screen_layout_json() {
    return R"JSON({
  "schema": "fm.retail-screen-layout.v1",
  "id": "title-screen",
  "profile": "usa-slus-01411-title-screen-v1",
  "viewport": [0,0,320,240],
  "source_trace": {"gpu_dump_sha256": "d1aac10633e446bd8611f6c98eb5a682ae5a88589f8bf6a80212605222112fb6", "screenshot_sha256": "abd0ae863889faeca66238a2b05ef9df5d7b289041e7dc7c7143bb039defe6b2", "first_vsync_dump_offset": "0x1003C2"},
  "double_buffer": {"physical_framebuffers": [[0,0,320,240],[320,0,320,240]], "first_traced_draw_x_offset": 320, "next_traced_draw_x_offset": 0},
  "draw_order": ["background","subtractive-gradient","sprites"],
  "background": {"asset_id": "title-background-page", "gp0": "0x2C", "tpage": "0x000F", "format": "P4", "page_words": [960,0,64,256], "clut": [0,244,16], "rgb": "808080", "packet_offsets": ["0x100172","0x10019A","0x1001C2","0x1001EA","0x100212"], "rects": [
    {"dst":[256,0,64,240],"uv":[0,0,64,240]},
    {"dst":[192,0,64,240],"uv":[192,0,64,240]},
    {"dst":[128,0,64,240],"uv":[128,0,64,240]},
    {"dst":[64,0,64,240],"uv":[64,0,64,240]},
    {"dst":[0,0,64,240],"uv":[0,0,64,240]}
  ]},
  "subtractive_gradient": {"gp0": "0x3A", "packet_offset": "0x10023A", "draw_mode": "0x0240", "abr": 2, "blend": "subtractive", "dst": [0,0,320,240], "top_rgb": "000000", "bottom_rgb": "FFFFFF"},
  "sprites": {"gp0": "0x64", "draw_mode": "0x029A", "format": "P8", "page_words": [640,256,128,256], "packet_range": ["0x100262","0x100382"], "rects": [
    {"role":"logo","asset_id":"title-logo-page","dst":[0,0,128,128],"uv":[0,0,128,128],"clut":[0,241,256],"rgb":"808080"},
    {"role":"logo","asset_id":"title-logo-page","dst":[128,0,128,128],"uv":[128,0,128,128],"clut":[0,241,256],"rgb":"808080"},
    {"role":"logo","asset_id":"title-logo-page","dst":[128,128,128,40],"uv":[0,168,128,40],"clut":[0,241,256],"rgb":"808080"},
    {"role":"logo","asset_id":"title-logo-page","dst":[256,56,56,80],"uv":[128,176,56,80],"clut":[0,241,256],"rgb":"808080"},
    {"role":"logo","asset_id":"title-logo-page","dst":[256,136,64,32],"uv":[192,224,64,32],"clut":[0,241,256],"rgb":"808080"},
    {"role":"logo","asset_id":"title-logo-page","dst":[256,24,64,32],"uv":[192,192,64,32],"clut":[0,241,256],"rgb":"808080"},
    {"role":"logo","asset_id":"title-logo-page","dst":[0,128,128,40],"uv":[0,128,128,40],"clut":[0,241,256],"rgb":"808080"},
    {"role":"copyright","asset_id":"title-copyright-page","dst":[27,200,128,16],"uv":[0,208,128,16],"clut":[0,242,256],"rgb":"808080"},
    {"role":"copyright","asset_id":"title-copyright-page","dst":[155,200,128,16],"uv":[0,224,128,16],"clut":[0,242,256],"rgb":"808080"},
    {"role":"copyright","asset_id":"title-copyright-page","dst":[283,200,16,16],"uv":[0,240,16,16],"clut":[0,242,256],"rgb":"808080"},
    {"role":"push_start","asset_id":"title-push-start-page","dst":[46,177,56,16],"uv":[128,128,56,16],"clut":[0,243,256],"rgb":"505050"},
    {"role":"push_start","asset_id":"title-push-start-page","dst":[102,177,72,16],"uv":[184,128,72,16],"clut":[0,243,256],"rgb":"505050"},
    {"role":"push_start","asset_id":"title-push-start-page","dst":[174,177,104,16],"uv":[128,144,104,16],"clut":[0,243,256],"rgb":"505050"}
  ]},
  "animation_evidence": {"push_start_rgb_first_frame": "505050", "push_start_rgb_next_frame": "4E4E4E", "proves": "the prompt modulation changes between consecutive traced frames", "not_claimed": "complete pulse curve, duration, cadence or input transition timing"},
  "boundary": {"proven": "native viewport, textured rectangles, UVs, CLUT coordinates, GPU draw order, modulation, subtractive gradient state and one prompt-pulse step", "not_claimed": "complete title animation timing, FMV-to-title transition timing or title input timing"}
}
)JSON";
}

std::string prior_title_screen_layout_json() {
    auto layout = title_screen_layout_json();
    const auto replace_once = [&layout](const std::string& current,
                                        const std::string& prior) {
        const auto offset = layout.find(current);
        if (offset == std::string::npos) {
            throw Error("internal prior title-layout migration contract is invalid");
        }
        layout.replace(offset, current.size(), prior);
    };
    // The first eight-page cache release transcribed x/y for two packets in
    // the otherwise exact GPU dump. Accept only that byte-exact document as a
    // migration source; the regenerated contract uses the packet coordinates.
    replace_once("\"dst\":[128,0,128,128],\"uv\":[128,0,128,128]",
                 "\"dst\":[0,128,128,128],\"uv\":[128,0,128,128]");
    replace_once("\"dst\":[0,128,128,40],\"uv\":[0,128,128,40]",
                 "\"dst\":[128,0,128,40],\"uv\":[0,128,128,40]");
    return layout;
}

std::string retail_ui_manifest_json(const DiscManifest& manifest,
                                    const ByteVector& wa,
                                    const ByteVector& su,
                                    const std::vector<RetailUiAssetRecord>& assets,
                                    const std::string& title_layout,
                                    bool include_main_menu_asset = true) {
    const auto expected_asset_count = include_main_menu_asset
                                          ? kRetailUiAssetSpecs.size()
                                          : kPreviousRetailUiAssetCount;
    if (!manifest.supported || assets.size() != expected_asset_count) {
        throw Error("retail UI manifest requires the locked USA disc and all proven pages");
    }
    std::ostringstream out;
    out.imbue(std::locale::classic());
    out << "{\n"
        << "  \"schema\": \"fm.retail-ui-cache.v1\",\n"
        << "  \"contract_version\": 1,\n"
        << "  \"profile\": \"usa-slus-01411-retail-ui-v1\",\n"
        << "  \"source\": {\"disc_id\": \"SLUS_014.11\", \"bin_sha256\": \""
        << manifest.bin_sha256 << "\", \"cache_files\": ["
        << "{\"path\":\"files/DATA/WA_MRG.MRG\",\"sha256\":\""
        << sha256_bytes(wa) << "\"},"
        << "{\"path\":\"files/DATA/SU.MRG\",\"sha256\":\""
        << sha256_bytes(su) << "\"}]},\n"
        << "  \"decode\": {\"formats\": [\"PS1 P4 indexed\",\"PS1 P8 indexed\"], "
           "\"width\": 256, \"height\": 256, \"png\": \"8-bit RGBA\", "
           "\"palette\": \"little-endian PS1 RGB555/STP\", \"alpha_policy\": "
           "\"raw 0x0000 transparent; all other entries opaque; STP retained as raw values and not blended\"},\n"
        << "  \"path_base\": \"manifest-directory\",\n"
        << "  \"assets\": [\n";
    for (std::size_t i = 0; i < assets.size(); ++i) {
        const auto& asset = assets[i];
        out << "    {\"id\": " << json_escape(asset.spec.id)
            << ", \"semantic\": " << json_escape(asset.spec.semantic)
            << ", \"source\": {\"cache_file\": "
            << json_escape(retail_ui_cache_file(asset.spec))
            << ", \"cache_file_sha256\": \"" << asset.cache_file_sha256
            << "\", \"format\": " << json_escape(retail_ui_storage_name(asset.spec))
            << ", \"source_layout\": "
            << json_escape(retail_ui_source_layout(asset.spec))
            << ", \"page_offset\": "
            << json_escape(hex_offset(asset.spec.page_offset, 8))
            << ", \"page_length\": " << asset.spec.page_length
            << ", \"page_sha256\": \"" << asset.page_sha256
            << "\", \"decoded_index_sha256\": \"" << asset.index_sha256
            << "\", \"palette_offset\": "
            << json_escape(hex_offset(asset.spec.palette_offset, 8))
            << ", \"palette_length\": " << asset.spec.palette_length
            << ", \"palette_entries\": " << asset.palette.size()
            << ", \"palette_sha256\": \"" << asset.palette_sha256
            << "\", \"palette_rgb555le\": [";
        for (std::size_t palette_index = 0; palette_index < asset.palette.size();
             ++palette_index) {
            if (palette_index != 0) out << ',';
            out << json_escape(hex_offset(asset.palette[palette_index], 4));
        }
        out << "]}, \"png\": {\"path\": " << json_escape(asset.spec.path)
            << ", \"sha256\": \"" << asset.png_sha256
            << "\", \"width\": 256, \"height\": 256}}"
            << (i + 1 == assets.size() ? "\n" : ",\n");
    }
    out << "  ],\n"
        << "  \"screens\": [{\"id\":\"title-screen\",\"path\":\"layouts/title-screen.json\"," 
           "\"sha256\":\"" << sha256_string(title_layout)
        << "\",\"width\":320,\"height\":240,\"schema\":\"fm.retail-screen-layout.v1\"}],\n";
    if (include_main_menu_asset) {
        out << "  \"boundary\": {\"proven\": "
               "\"static source pages and CLUTs, deterministic decodes including the source-exact main-menu label atlas, plus the separately hashed exact title-screen GPU layout\", "
               "\"not_claimed\": "
               "\"main-menu sprite crops, screen coordinates, draw order, runtime CLUT selection, animation or input timing; complete title pulse and transition timing\"}\n";
    } else {
        // Preserve the exact eight-asset v0.5 manifest so upgrade-ui can
        // authenticate and atomically replace that predecessor cache.
        out << "  \"boundary\": {\"proven\": "
               "\"static source pages and CLUTs, deterministic decodes, plus the separately hashed exact title-screen GPU layout\", "
               "\"not_claimed\": "
               "\"untraced screen layouts, complete title pulse timing, runtime transitions or input timing\"}\n";
    }
    out << "}\n";
    return out.str();
}

std::vector<RetailUiAssetRecord> decode_retail_ui_v2_assets(const ByteVector& wa) {
    std::vector<RetailUiAssetRecord> assets;
    for (const auto& spec : kRetailUiV2AssetSpecs) {
        assets.push_back(decode_retail_ui_asset(spec, wa, {}));
    }
    return assets;
}

std::string retail_ui_v2_manifest_json(
    const DiscManifest& manifest,
    const ByteVector& wa,
    const std::vector<RetailUiAssetRecord>& assets) {
    if (!manifest.supported || assets.size() != kRetailUiV2AssetSpecs.size()) {
        throw Error("retail UI v2 requires the locked USA disc and all traced pages");
    }
    std::ostringstream out;
    out.imbue(std::locale::classic());
    out << "{\n"
        << "  \"schema\": \"fm.retail-ui-cache.v2\",\n"
        << "  \"contract_version\": 2,\n"
        << "  \"profile\": \"usa-slus-01411-retail-ui-v2\",\n"
        << "  \"requires\": {\"profile\":\"usa-slus-01411-retail-ui-v1\","
           "\"manifest_sha256\":\"f0a179f361ea1c4e17e3927ea1cbfd972c31a3aa45865ca3aac17aad8d3e8efe\"},\n"
        << "  \"source\": {\"disc_id\":\"SLUS_014.11\",\"bin_sha256\":\""
        << manifest.bin_sha256 << "\",\"cache_file\":\"files/DATA/WA_MRG.MRG\","
        << "\"cache_file_sha256\":\"" << sha256_bytes(wa) << "\"},\n"
        << "  \"source_trace\": {\"gpu_dump_sha256\":\"e47c55143a7c5a6f88f34f73dcf180b118d2c3fb78ef477b65e1cc59425779e9\","
           "\"evidence\":\"source indexed pages and CLUT bytes match captured initial VRAM; font draw rows precede runtime CLUT uploads\"},\n"
        << "  \"decode\": {\"width\":256,\"height\":256,\"png\":\"8-bit RGBA\","
           "\"palette\":\"little-endian PS1 RGB555/STP\","
           "\"alpha_policy\":\"raw 0x0000 transparent; other entries opaque; draw-command blending uses retained STP palette values\"},\n"
        << "  \"path_base\": \"manifest-directory\",\n"
        << "  \"assets\": [\n";
    for (std::size_t i = 0; i < assets.size(); ++i) {
        const auto& asset = assets[i];
        out << "    {\"id\":" << json_escape(asset.spec.id)
            << ",\"semantic\":" << json_escape(asset.spec.semantic)
            << ",\"source\":{\"cache_file\":" << json_escape(retail_ui_cache_file(asset.spec))
            << ",\"cache_file_sha256\":\"" << asset.cache_file_sha256
            << "\",\"format\":" << json_escape(retail_ui_storage_name(asset.spec))
            << ",\"source_layout\":" << json_escape(retail_ui_source_layout(asset.spec))
            << ",\"page_offset\":" << json_escape(hex_offset(asset.spec.page_offset, 8))
            << ",\"page_length\":" << asset.spec.page_length
            << ",\"page_sha256\":\"" << asset.page_sha256
            << "\",\"decoded_index_sha256\":\"" << asset.index_sha256
            << "\",\"palette_offset\":" << json_escape(hex_offset(asset.spec.palette_offset, 8))
            << ",\"palette_length\":" << asset.spec.palette_length
            << ",\"palette_entries\":" << asset.palette.size()
            << ",\"palette_sha256\":\"" << asset.palette_sha256
            << "\",\"palette_rgb555le\":[";
        for (std::size_t palette_index = 0; palette_index < asset.palette.size(); ++palette_index) {
            if (palette_index != 0) out << ',';
            out << json_escape(hex_offset(asset.palette[palette_index], 4));
        }
        out << "]},\"png\":{\"path\":" << json_escape(asset.spec.path)
            << ",\"sha256\":\"" << asset.png_sha256
            << "\",\"width\":256,\"height\":256}}"
            << (i + 1 == assets.size() ? "\n" : ",\n");
    }
    out << "  ],\n"
        << "  \"boundary\": {\"proven\":\"source page and CLUT identity for the captured name entry screen\","
           "\"not_claimed\":\"name entry timing, audio, original name-dependent starter deck or complete campaign parity\"}\n"
        << "}\n";
    return out.str();
}

std::string image_filename(std::size_t index) {
    std::ostringstream out;
    out << std::setw(4) << std::setfill('0') << index + 1 << ".png";
    return out.str();
}

struct AssetRecord {
    std::string id;
    std::string thumbnail_path;
    std::string thumbnail_sha256;
    std::string full_path;
    std::string full_sha256;
};

std::string assets_json(const std::vector<AssetRecord>& assets) {
    std::ostringstream out;
    out << "{\n  \"schema\": \"fm.assets.v1\",\n"
        << "  \"thumbnail_format\": {\"media_type\": \"image/png\", \"width\": 40, \"height\": 32, \"source\": \"8bpp/64-color PSX RGB555 CLUT\"},\n"
        << "  \"full_art_format\": {\"media_type\": \"image/png\", \"width\": 102, \"height\": 96, \"source\": \"8bpp/256-color PSX RGB555 CLUT\"},\n"
        << "  \"assets\": [\n";
    for (std::size_t i = 0; i < assets.size(); ++i) {
        const auto& asset = assets[i];
        out << "    {\"id\": " << json_escape(asset.id)
            << ", \"thumbnail\": {\"path\": " << json_escape(asset.thumbnail_path)
            << ", \"sha256\": \"" << asset.thumbnail_sha256
            << "\"}, \"full\": {\"path\": " << json_escape(asset.full_path)
            << ", \"sha256\": \"" << asset.full_sha256 << "\"}}"
            << (i + 1 == assets.size() ? "\n" : ",\n");
    }
    out << "  ]\n}\n";
    return out.str();
}

std::string summary_json(const DiscManifest& manifest, const RetailCatalog& catalog) {
    std::ostringstream out;
    out << "{\n"
        << "  \"schema\": \"fm.retail-catalog-summary.v1\",\n"
        << "  \"source_bin_sha256\": \"" << manifest.bin_sha256 << "\",\n"
        << "  \"profile\": \"usa-slus-01411-v1\",\n"
        << "  \"counts\": {\"cards\": " << catalog.cards.size()
        << ", \"duelists\": " << catalog.duelists.size()
        << ", \"fusions\": " << catalog.fusions.size()
        << ", \"equips\": " << catalog.equips.size()
        << ", \"thumbnails\": 722, \"full_art\": 722},\n"
        << "  \"acceptance_probe\": {\"id\": \"retail:0001\", \"name\": "
        << json_escape(catalog.cards.front().name) << ", \"attack\": "
        << catalog.cards.front().attack << ", \"defense\": " << catalog.cards.front().defense
        << ", \"level\": " << static_cast<unsigned int>(catalog.cards.front().level)
        << ", \"attribute\": " << json_escape(attribute_name(catalog.cards.front().attribute))
        << ", \"password\": " << json_escape(catalog.cards.front().password)
        << ", \"starchip_cost\": " << catalog.cards.front().starchip_cost << "}\n"
        << "}\n";
    return out.str();
}

void write_bytes(const std::filesystem::path& path, const ByteVector& bytes) {
    std::filesystem::create_directories(path.parent_path());
    std::ofstream output(path, std::ios::binary | std::ios::trunc);
    ensure_stream(output.is_open(), "cannot create cache file: " + fmplatform::path_to_utf8(path));
    output.write(reinterpret_cast<const char*>(bytes.data()), static_cast<std::streamsize>(bytes.size()));
    ensure_stream(output.good(), "failed to write cache file: " + fmplatform::path_to_utf8(path));
}

void write_text(const std::filesystem::path& path, const std::string& text) {
    write_bytes(path, ByteVector(text.begin(), text.end()));
}

ByteVector read_bytes(const std::filesystem::path& path) {
    std::ifstream input(path, std::ios::binary);
    ensure_stream(input.is_open(), "cannot read cache file: " + fmplatform::path_to_utf8(path));
    return ByteVector(std::istreambuf_iterator<char>(input), std::istreambuf_iterator<char>());
}

std::string read_text(const std::filesystem::path& path) {
    const auto bytes = read_bytes(path);
    return std::string(bytes.begin(), bytes.end());
}

void require_equal_text(const std::filesystem::path& path, const std::string& expected) {
    if (read_text(path) != expected) {
        throw Error("cache JSON differs from deterministic source decode: " + fmplatform::path_to_utf8(path));
    }
}

std::string write_retail_ui_extension(const DiscManifest& manifest,
                                      const ByteVector& wa,
                                      const ByteVector& su,
                                      const std::filesystem::path& root) {
    const auto assets = decode_retail_ui_assets(wa, su);
    const auto title_layout = title_screen_layout_json();
    const auto manifest_document =
        retail_ui_manifest_json(manifest, wa, su, assets, title_layout);
    for (const auto& asset : assets) {
        write_bytes(root / asset.spec.path, asset.png);
    }
    write_text(root / "layouts/title-screen.json", title_layout);
    write_text(root / "manifest.json", manifest_document);
    return manifest_document;
}

std::string verify_retail_ui_extension(const DiscManifest& manifest,
                                       const ByteVector& wa,
                                       const ByteVector& su,
                                       const std::filesystem::path& root,
                                       std::size_t& verified_files,
                                       std::size_t& verified_assets,
                                       const std::string& title_layout = {},
                                       std::size_t asset_count =
                                           kRetailUiAssetSpecs.size()) {
    if (!std::filesystem::is_directory(root) || std::filesystem::is_symlink(root)) {
        throw Error("retail UI extension directory is missing or unsafe: " + fmplatform::path_to_utf8(root));
    }
    if (asset_count != kRetailUiAssetSpecs.size() &&
        asset_count != kPreviousRetailUiAssetCount) {
        throw Error("retail UI verification requested an unknown asset contract");
    }
    const auto assets = decode_retail_ui_assets(wa, su, asset_count);
    const auto effective_title_layout =
        title_layout.empty() ? title_screen_layout_json() : title_layout;
    const auto manifest_document =
        retail_ui_manifest_json(manifest, wa, su, assets, effective_title_layout,
                                asset_count == kRetailUiAssetSpecs.size());
    std::set<std::string> expected_paths = {"manifest.json", "layouts/title-screen.json"};
    for (const auto& asset : assets) expected_paths.emplace(asset.spec.path);
    std::set<std::string> observed_paths;
    for (const auto& entry : std::filesystem::recursive_directory_iterator(root)) {
        if (entry.is_symlink()) {
            throw Error("retail UI extension contains a symlink: " + fmplatform::path_to_utf8(entry.path()));
        }
        if (entry.is_regular_file()) {
            observed_paths.emplace(std::filesystem::relative(entry.path(), root).generic_string());
        }
    }
    if (observed_paths != expected_paths) {
        throw Error("retail UI extension file set differs from its authenticated contract");
    }
    for (const auto& asset : assets) {
        const auto path = root / asset.spec.path;
        if (!std::filesystem::is_regular_file(path) || read_bytes(path) != asset.png) {
            throw Error("retail UI PNG differs from proven source page/CLUT decode: " +
                        fmplatform::path_to_utf8(path));
        }
        ++verified_files;
        ++verified_assets;
    }
    require_equal_text(root / "layouts/title-screen.json", effective_title_layout);
    ++verified_files;
    require_equal_text(root / "manifest.json", manifest_document);
    ++verified_files;
    return manifest_document;
}

std::string write_retail_ui_v2_extension(const DiscManifest& manifest,
                                        const ByteVector& wa,
                                        const std::filesystem::path& root) {
    const auto assets = decode_retail_ui_v2_assets(wa);
    const auto document = retail_ui_v2_manifest_json(manifest, wa, assets);
    for (const auto& asset : assets) write_bytes(root / asset.spec.path, asset.png);
    write_text(root / "manifest.json", document);
    return document;
}

std::string verify_retail_ui_v2_extension(const DiscManifest& manifest,
                                         const ByteVector& wa,
                                         const std::filesystem::path& root,
                                         std::size_t& verified_files,
                                         std::size_t& verified_assets) {
    if (!std::filesystem::is_directory(root) || std::filesystem::is_symlink(root)) {
        throw Error("retail UI v2 extension directory is missing or unsafe: " + fmplatform::path_to_utf8(root));
    }
    const auto assets = decode_retail_ui_v2_assets(wa);
    const auto document = retail_ui_v2_manifest_json(manifest, wa, assets);
    std::set<std::string> expected_paths = {"manifest.json"};
    for (const auto& asset : assets) expected_paths.emplace(asset.spec.path);
    std::set<std::string> observed_paths;
    for (const auto& entry : std::filesystem::recursive_directory_iterator(root)) {
        if (entry.is_symlink()) throw Error("retail UI v2 extension contains a symlink");
        if (entry.is_regular_file()) {
            observed_paths.emplace(std::filesystem::relative(entry.path(), root).generic_string());
        }
    }
    if (observed_paths != expected_paths) {
        throw Error("retail UI v2 extension file set differs from its authenticated contract");
    }
    for (const auto& asset : assets) {
        if (read_bytes(root / asset.spec.path) != asset.png) {
            throw Error("retail UI v2 PNG differs from traced source page/CLUT decode: " + std::string(asset.spec.id));
        }
        ++verified_assets;
        ++verified_files;
    }
    require_equal_text(root / "manifest.json", document);
    ++verified_files;
    return document;
}

std::string verify_legacy_retail_ui_extension(const DiscManifest& manifest,
                                              const ByteVector& wa,
                                              const std::filesystem::path& root) {
    if (!std::filesystem::is_directory(root) || std::filesystem::is_symlink(root)) {
        throw Error("prior retail UI extension directory is missing or unsafe: " +
                    fmplatform::path_to_utf8(root));
    }
    const auto assets = decode_legacy_retail_ui_assets(wa);
    const auto manifest_document = legacy_retail_ui_manifest_json(manifest, wa, assets);
    std::set<std::string> expected_paths = {"manifest.json"};
    for (const auto& asset : assets) expected_paths.emplace(asset.spec.path);
    std::set<std::string> observed_paths;
    for (const auto& entry : std::filesystem::recursive_directory_iterator(root)) {
        if (entry.is_symlink()) {
            throw Error("prior retail UI extension contains a symlink: " +
                        fmplatform::path_to_utf8(entry.path()));
        }
        if (entry.is_regular_file()) {
            observed_paths.emplace(
                std::filesystem::relative(entry.path(), root).generic_string());
        }
    }
    if (observed_paths != expected_paths) {
        throw Error("retail UI extension is neither the current contract nor the exact prior contract");
    }
    for (const auto& asset : assets) {
        if (read_bytes(root / asset.spec.path) != asset.png) {
            throw Error("prior retail UI PNG differs from the proven source decode");
        }
    }
    require_equal_text(root / "manifest.json", manifest_document);
    return manifest_document;
}

bool inside_git_worktree(std::filesystem::path path) {
    path = std::filesystem::absolute(path).lexically_normal();
    if (!std::filesystem::exists(path)) {
        path = path.parent_path();
    }
    while (!path.empty()) {
        if (std::filesystem::exists(path / ".git")) {
            return true;
        }
        const auto parent = path.parent_path();
        if (parent == path) {
            break;
        }
        path = parent;
    }
    return false;
}

bool path_contains(const std::filesystem::path& parent, const std::filesystem::path& child) {
    const auto normalized_parent = std::filesystem::absolute(parent).lexically_normal();
    const auto normalized_child = std::filesystem::absolute(child).lexically_normal();
    auto p = normalized_parent.begin();
    auto c = normalized_child.begin();
    for (; p != normalized_parent.end() && c != normalized_child.end(); ++p, ++c) {
        if (!fmplatform::path_component_equal(*p, *c)) return false;
    }
    return p == normalized_parent.end();
}

void validate_cache_target(const std::filesystem::path& cache,
                           const std::filesystem::path& cue,
                           const std::filesystem::path& bin) {
    if (cache.empty()) {
        throw Error("cache path is empty");
    }
    if (inside_git_worktree(cache)) {
        throw Error("refusing to place private extracted game data inside a Git worktree");
    }
    if (path_contains(cache, cue) || path_contains(cache, bin) || cache == cue.parent_path()) {
        throw Error("cache path overlaps the source CUE/BIN location");
    }
    if (std::filesystem::exists(cache)) {
        if (!std::filesystem::is_directory(cache) ||
            std::filesystem::directory_iterator(cache) != std::filesystem::directory_iterator()) {
            throw Error("cache target already exists and is not empty");
        }
    }
}

std::filesystem::path raw_cache_path(const std::filesystem::path& root, const std::string& iso_path) {
    return root / "raw" / std::filesystem::path(iso_path + ".raw2352");
}

void extract_iso_files(const DiscReader& disc,
                       const DiscManifest& manifest,
                       const std::filesystem::path& root) {
    for (const auto& file : manifest.files) {
        const auto logical_path = root / "files" / std::filesystem::path(file.path);
        std::filesystem::create_directories(logical_path.parent_path());
        std::ofstream logical(logical_path, std::ios::binary | std::ios::trunc);
        ensure_stream(logical.is_open(), "cannot create extracted ISO file: " + fmplatform::path_to_utf8(logical_path));
        std::ofstream raw;
        if (file.raw_extent_preserved) {
            const auto raw_path = raw_cache_path(root, file.path);
            std::filesystem::create_directories(raw_path.parent_path());
            raw.open(raw_path, std::ios::binary | std::ios::trunc);
            ensure_stream(raw.is_open(), "cannot create raw extent: " + fmplatform::path_to_utf8(raw_path));
        }
        auto remaining = file.iso_size;
        for (std::uint32_t i = 0; i < file.sector_count; ++i) {
            const auto sector = disc.read_sector(static_cast<std::uint64_t>(file.lba) + i);
            const auto amount = static_cast<std::streamsize>(
                std::min<std::uint64_t>(remaining, kIsoLogicalSectorSize));
            logical.write(reinterpret_cast<const char*>(sector.raw.data() + 24), amount);
            if (file.raw_extent_preserved) {
                raw.write(reinterpret_cast<const char*>(sector.raw.data()),
                          static_cast<std::streamsize>(sector.raw.size()));
            }
            remaining -= static_cast<std::uint64_t>(amount);
        }
        ensure_stream(logical.good(), "failed writing extracted ISO file: " + fmplatform::path_to_utf8(logical_path));
        logical.close();
        if (sha256_file(logical_path) != file.logical_sha256) {
            throw Error("logical extraction hash mismatch: " + file.path);
        }
        if (file.raw_extent_preserved) {
            ensure_stream(raw.good(), "failed writing raw extent for " + file.path);
            raw.close();
            if (sha256_file(raw_cache_path(root, file.path)) != file.raw_extent_sha256) {
                throw Error("raw extent hash mismatch: " + file.path);
            }
        }
    }
}

std::vector<AssetRecord> write_assets(const ByteVector& wa, const std::filesystem::path& root) {
    std::vector<AssetRecord> records;
    records.reserve(kNumCards);
    for (std::size_t i = 0; i < kNumCards; ++i) {
        const auto filename = image_filename(i);
        const auto thumbnail = thumbnail_png(wa, i);
        const auto full = full_art_png(wa, i);
        const auto thumbnail_relative = "images/thumbnails/" + filename;
        const auto full_relative = "images/full/" + filename;
        write_bytes(root / thumbnail_relative, thumbnail);
        write_bytes(root / full_relative, full);
        records.push_back({retail_id(static_cast<std::uint16_t>(i + 1)), thumbnail_relative,
                           sha256_bytes(thumbnail), full_relative, sha256_bytes(full)});
    }
    return records;
}

std::vector<AssetRecord> verify_assets(const ByteVector& wa,
                                       const std::filesystem::path& root,
                                       std::size_t& verified) {
    std::vector<AssetRecord> records;
    records.reserve(kNumCards);
    for (std::size_t i = 0; i < kNumCards; ++i) {
        const auto filename = image_filename(i);
        const auto thumbnail = thumbnail_png(wa, i);
        const auto full = full_art_png(wa, i);
        const auto thumbnail_relative = "images/thumbnails/" + filename;
        const auto full_relative = "images/full/" + filename;
        if (read_bytes(root / thumbnail_relative) != thumbnail || read_bytes(root / full_relative) != full) {
            throw Error("decoded image differs from source palette/pixels for card " +
                        std::to_string(i + 1));
        }
        verified += 2;
        records.push_back({retail_id(static_cast<std::uint16_t>(i + 1)), thumbnail_relative,
                           sha256_bytes(thumbnail), full_relative, sha256_bytes(full)});
    }
    return records;
}

std::size_t verify_extracted_files(const DiscManifest& manifest, const std::filesystem::path& root) {
    std::size_t verified = 0;
    for (const auto& file : manifest.files) {
        const auto logical = root / "files" / std::filesystem::path(file.path);
        if (!std::filesystem::is_regular_file(logical) ||
            std::filesystem::file_size(logical) != file.iso_size ||
            sha256_file(logical) != file.logical_sha256) {
            throw Error("logical cache file failed size/hash verification: " + file.path);
        }
        ++verified;
        if (file.raw_extent_preserved) {
            const auto raw = raw_cache_path(root, file.path);
            const auto expected_size = static_cast<std::uint64_t>(file.sector_count) * kRawSectorSize;
            if (!std::filesystem::is_regular_file(raw) ||
                std::filesystem::file_size(raw) != expected_size ||
                sha256_file(raw) != file.raw_extent_sha256) {
                throw Error("raw cache extent failed size/hash verification: " + file.path);
            }
            ++verified;
        }
    }
    return verified;
}

} // namespace

ImportResult import_disc(const std::filesystem::path& cue_path,
                         const std::filesystem::path& cache_path) {
    const auto cue = parse_cue(cue_path);
    const auto cache = std::filesystem::absolute(cache_path).lexically_normal();
    validate_cache_target(cache, cue.cue_path, cue.bin_path);
    auto manifest = build_manifest(cue);
    if (!manifest.supported) {
        throw Error("unsupported BIN SHA-256 " + manifest.bin_sha256 +
                    "; import is locked to " + kSupportedUsaBinSha256);
    }
    auto catalog = decode_catalog(cue, manifest);
    const auto source_hash_before = manifest.bin_sha256;

    const auto parent = cache.parent_path();
    std::filesystem::create_directories(parent);
    const auto unique = std::chrono::high_resolution_clock::now().time_since_epoch().count();
    auto staging = cache;
    staging += ".fmimport-staging-" + std::to_string(unique);
    std::filesystem::create_directories(staging);
    try {
        DiscReader disc(cue.bin_path);
        extract_iso_files(disc, manifest, staging);
        const auto wa = read_disc_file(disc, manifest, "DATA/WA_MRG.MRG");

        write_text(staging / "disc_manifest.json", disc_manifest_json(manifest, true));
        write_text(staging / "catalog/cards.json", cards_json(catalog.cards));
        write_text(staging / "catalog/duelists.json", duelists_json(catalog.duelists));
        write_text(staging / "catalog/fusions.json", fusions_json(catalog.fusions));
        write_text(staging / "catalog/equips.json", equips_json(catalog.equips));
        write_text(staging / "catalog/summary.json", summary_json(manifest, catalog));
        const auto assets = write_assets(wa, staging);
        const auto assets_document = assets_json(assets);
        write_text(staging / "assets_manifest.json", assets_document);
        write_text(staging / "catalog/native_content.json",
                   native_content_json(manifest, catalog, assets_document));

        const auto su = read_disc_file(disc, manifest, "DATA/SU.MRG");
        (void)write_retail_ui_extension(manifest, wa, su, staging / "presentation/retail-ui-v1");
        (void)write_retail_ui_v2_extension(manifest, wa, staging / "presentation/retail-ui-v2");

        const auto source_hash_after = sha256_file(cue.bin_path);
        if (source_hash_after != source_hash_before) {
            throw Error("source BIN changed during import; cache was not committed");
        }
        if (std::filesystem::exists(cache)) {
            std::filesystem::remove(cache); // previously validated as an empty directory
        }
        std::filesystem::rename(staging, cache);
    } catch (...) {
        std::error_code ignored;
        std::filesystem::remove_all(staging, ignored);
        throw;
    }
    const auto payload_hash = native_payload_sha256(catalog);
    const auto native_hash = sha256_file(cache / "catalog/native_content.json");
    return {std::move(manifest), std::move(catalog), cache, payload_hash, native_hash};
}

namespace {

VerifyResult verify_cache_impl(const std::filesystem::path& cue_path,
                               const std::filesystem::path& cache_path,
                               bool require_native_contract,
                               std::string* expected_native_contract) {
    const auto cue = parse_cue(cue_path);
    const auto cache = std::filesystem::absolute(cache_path).lexically_normal();
    if (!std::filesystem::is_directory(cache)) {
        throw Error("cache directory does not exist: " + fmplatform::path_to_utf8(cache));
    }
    const auto manifest = build_manifest(cue);
    if (!manifest.supported) {
        throw Error("verify is locked to the supported USA BIN SHA-256");
    }
    const auto catalog = decode_catalog(cue, manifest);
    require_equal_text(cache / "disc_manifest.json", disc_manifest_json(manifest, true));
    require_equal_text(cache / "catalog/cards.json", cards_json(catalog.cards));
    require_equal_text(cache / "catalog/duelists.json", duelists_json(catalog.duelists));
    require_equal_text(cache / "catalog/fusions.json", fusions_json(catalog.fusions));
    require_equal_text(cache / "catalog/equips.json", equips_json(catalog.equips));
    require_equal_text(cache / "catalog/summary.json", summary_json(manifest, catalog));

    auto verified_files = verify_extracted_files(manifest, cache);
    DiscReader disc(cue.bin_path);
    const auto wa = read_disc_file(disc, manifest, "DATA/WA_MRG.MRG");
    std::size_t verified_assets = 0;
    const auto assets = verify_assets(wa, cache, verified_assets);
    const auto assets_document = assets_json(assets);
    require_equal_text(cache / "assets_manifest.json", assets_document);
    const auto native_document = native_content_json(manifest, catalog, assets_document);
    if (expected_native_contract != nullptr) {
        *expected_native_contract = native_document;
    }
    if (require_native_contract) {
        require_equal_text(cache / "catalog/native_content.json", native_document);
    }
    verified_files += require_native_contract ? 8 : 7;

    return {true, verified_files, verified_assets, manifest.bin_sha256,
            native_payload_sha256(catalog), sha256_string(native_document)};
}

} // namespace

VerifyResult verify_cache(const std::filesystem::path& cue_path,
                          const std::filesystem::path& cache_path) {
    return verify_cache_impl(cue_path, cache_path, true, nullptr);
}

VerifyResult upgrade_native_content(const std::filesystem::path& cue_path,
                                    const std::filesystem::path& cache_path) {
    const auto cache = std::filesystem::absolute(cache_path).lexically_normal();
    std::string native_document;
    auto result = verify_cache_impl(cue_path, cache, false, &native_document);
    const auto target = cache / "catalog/native_content.json";
    if (std::filesystem::exists(target)) {
        if (!std::filesystem::is_regular_file(target) || read_text(target) != native_document) {
            throw Error("refusing to replace an unexpected existing native content contract: " +
                        fmplatform::path_to_utf8(target));
        }
        ++result.verified_files;
        return result;
    }

    const auto unique = std::chrono::high_resolution_clock::now().time_since_epoch().count();
    const auto temporary = target.parent_path() /
                           (".native_content.json.fmimport-staging-" + std::to_string(unique));
    try {
        write_text(temporary, native_document);
        if (sha256_file(temporary) != result.native_content_sha256) {
            throw Error("staged native content hash mismatch");
        }
        if (std::filesystem::exists(target)) {
            throw Error("native content target appeared during upgrade; refusing to overwrite it");
        }
        std::filesystem::rename(temporary, target);
        if (read_text(target) != native_document) {
            throw Error("native content differs after atomic cache upgrade");
        }
        const auto source = parse_cue(cue_path);
        if (sha256_file(source.bin_path) != result.source_sha256) {
            throw Error("source BIN changed during native cache upgrade");
        }
    } catch (...) {
        std::error_code ignored;
        std::filesystem::remove(temporary, ignored);
        throw;
    }
    ++result.verified_files;
    return result;
}

RetailUiVerifyResult verify_retail_ui(const std::filesystem::path& cue_path,
                                      const std::filesystem::path& cache_path) {
    const auto cache = std::filesystem::absolute(cache_path).lexically_normal();
    const auto base = verify_cache(cue_path, cache);
    const auto cue = parse_cue(cue_path);
    const auto manifest = build_manifest(cue);
    DiscReader disc(cue.bin_path);
    const auto wa = read_disc_file(disc, manifest, "DATA/WA_MRG.MRG");
    const auto su = read_disc_file(disc, manifest, "DATA/SU.MRG");
    std::size_t ui_files = 0;
    std::size_t ui_assets = 0;
    const auto document = verify_retail_ui_extension(
        manifest, wa, su, cache / "presentation/retail-ui-v1", ui_files, ui_assets);
    if (sha256_file(cue.bin_path) != base.source_sha256) {
        throw Error("source BIN changed during retail UI verification");
    }
    return {true, base.verified_files, base.verified_assets, ui_files, ui_assets,
            base.source_sha256, sha256_string(document)};
}

RetailUiVerifyResult upgrade_retail_ui(const std::filesystem::path& cue_path,
                                       const std::filesystem::path& cache_path) {
    const auto cache = std::filesystem::absolute(cache_path).lexically_normal();
    const auto base = verify_cache(cue_path, cache);
    const auto cue = parse_cue(cue_path);
    const auto manifest = build_manifest(cue);
    DiscReader disc(cue.bin_path);
    const auto wa = read_disc_file(disc, manifest, "DATA/WA_MRG.MRG");
    const auto su = read_disc_file(disc, manifest, "DATA/SU.MRG");
    const auto target = cache / "presentation/retail-ui-v1";

    if (std::filesystem::exists(target)) {
        if (!std::filesystem::is_directory(target)) {
            throw Error("retail UI extension target is not a directory: " + fmplatform::path_to_utf8(target));
        }
        try {
            std::size_t ui_files = 0;
            std::size_t ui_assets = 0;
            const auto document = verify_retail_ui_extension(
                manifest, wa, su, target, ui_files, ui_assets);
            if (sha256_file(cue.bin_path) != base.source_sha256) {
                throw Error("source BIN changed during retail UI cache upgrade");
            }
            return {true, base.verified_files, base.verified_assets, ui_files, ui_assets,
                    base.source_sha256, sha256_string(document)};
        } catch (const Error&) {
            // Accept only one of the three byte-exact predecessor contracts:
            // the corrected eight-page v0.5 cache, the first eight-page title
            // layout (with two transcribed x/y coordinates), or the earlier
            // four-page story-only extension. Tampered or otherwise
            // unexpected directories still fail closed.
            try {
                std::size_t prior_files = 0;
                std::size_t prior_assets = 0;
                (void)verify_retail_ui_extension(
                    manifest, wa, su, target, prior_files, prior_assets,
                    title_screen_layout_json(), kPreviousRetailUiAssetCount);
            } catch (const Error&) {
                try {
                    std::size_t prior_files = 0;
                    std::size_t prior_assets = 0;
                    (void)verify_retail_ui_extension(
                        manifest, wa, su, target, prior_files, prior_assets,
                        prior_title_screen_layout_json(),
                        kPreviousRetailUiAssetCount);
                } catch (const Error&) {
                    (void)verify_legacy_retail_ui_extension(manifest, wa, target);
                }
            }
        }
    }

    const auto presentation = target.parent_path();
    std::filesystem::create_directories(presentation);
    const auto unique = std::chrono::high_resolution_clock::now().time_since_epoch().count();
    const auto staging = presentation /
                         (".retail-ui-v1.fmimport-staging-" + std::to_string(unique));
    try {
        std::filesystem::create_directories(staging);
        const auto document = write_retail_ui_extension(manifest, wa, su, staging);
        std::size_t staged_files = 0;
        std::size_t staged_assets = 0;
        const auto staged_document = verify_retail_ui_extension(
            manifest, wa, su, staging, staged_files, staged_assets);
        if (document != staged_document || sha256_file(cue.bin_path) != base.source_sha256) {
            throw Error("staged retail UI extension or source BIN changed during upgrade");
        }
        if (std::filesystem::exists(target)) {
            // A pre-existing target reaches this point only after exact
            // predecessor verification above. Swap whole directories so a
            // partially written current contract is never observable.
            const auto backup = presentation /
                                (".retail-ui-v1.fmimport-prior-" +
                                 std::to_string(unique));
            if (std::filesystem::exists(backup)) {
                throw Error("retail UI migration backup path unexpectedly exists");
            }
            std::filesystem::rename(target, backup);
            try {
                std::filesystem::rename(staging, target);
            } catch (...) {
                std::filesystem::rename(backup, target);
                throw;
            }
            std::error_code remove_error;
            std::filesystem::remove_all(backup, remove_error);
            if (remove_error) {
                throw Error("could not remove verified prior retail UI extension backup");
            }
        } else {
            std::filesystem::rename(staging, target);
        }

        std::size_t ui_files = 0;
        std::size_t ui_assets = 0;
        const auto committed_document = verify_retail_ui_extension(
            manifest, wa, su, target, ui_files, ui_assets);
        if (committed_document != document || sha256_file(cue.bin_path) != base.source_sha256) {
            throw Error("retail UI extension differs after atomic cache upgrade");
        }
        return {true, base.verified_files, base.verified_assets, ui_files, ui_assets,
                base.source_sha256, sha256_string(document)};
    } catch (...) {
        std::error_code ignored;
        std::filesystem::remove_all(staging, ignored);
        throw;
    }
}

RetailUiVerifyResult verify_retail_ui_v2(const std::filesystem::path& cue_path,
                                         const std::filesystem::path& cache_path) {
    const auto base = verify_retail_ui(cue_path, cache_path);
    const auto cache = std::filesystem::absolute(cache_path).lexically_normal();
    const auto cue = parse_cue(cue_path);
    const auto manifest = build_manifest(cue);
    DiscReader disc(cue.bin_path);
    const auto wa = read_disc_file(disc, manifest, "DATA/WA_MRG.MRG");
    std::size_t files = 0;
    std::size_t assets = 0;
    const auto document = verify_retail_ui_v2_extension(
        manifest, wa, cache / "presentation/retail-ui-v2", files, assets);
    if (sha256_file(cue.bin_path) != base.source_sha256) {
        throw Error("source BIN changed during retail UI v2 verification");
    }
    return {true, base.verified_base_files, base.verified_base_assets, files, assets,
            base.source_sha256, sha256_string(document)};
}

RetailUiVerifyResult upgrade_retail_ui_v2(const std::filesystem::path& cue_path,
                                          const std::filesystem::path& cache_path) {
    const auto base = upgrade_retail_ui(cue_path, cache_path);
    const auto cache = std::filesystem::absolute(cache_path).lexically_normal();
    const auto cue = parse_cue(cue_path);
    const auto manifest = build_manifest(cue);
    DiscReader disc(cue.bin_path);
    const auto wa = read_disc_file(disc, manifest, "DATA/WA_MRG.MRG");
    const auto target = cache / "presentation/retail-ui-v2";
    if (std::filesystem::exists(target)) {
        std::size_t files = 0;
        std::size_t assets = 0;
        const auto document = verify_retail_ui_v2_extension(manifest, wa, target, files, assets);
        if (sha256_file(cue.bin_path) != base.source_sha256) {
            throw Error("source BIN changed during retail UI v2 upgrade");
        }
        return {true, base.verified_base_files, base.verified_base_assets, files, assets,
                base.source_sha256, sha256_string(document)};
    }
    const auto unique = std::chrono::high_resolution_clock::now().time_since_epoch().count();
    const auto staging = target.parent_path() /
        (".retail-ui-v2.fmimport-staging-" + std::to_string(unique));
    try {
        const auto document = write_retail_ui_v2_extension(manifest, wa, staging);
        std::size_t files = 0;
        std::size_t assets = 0;
        const auto checked = verify_retail_ui_v2_extension(manifest, wa, staging, files, assets);
        if (checked != document || sha256_file(cue.bin_path) != base.source_sha256) {
            throw Error("staged retail UI v2 extension or source BIN changed during upgrade");
        }
        if (std::filesystem::exists(target)) {
            throw Error("retail UI v2 target appeared during upgrade; refusing to overwrite it");
        }
        std::filesystem::rename(staging, target);
        return {true, base.verified_base_files, base.verified_base_assets, files, assets,
                base.source_sha256, sha256_string(document)};
    } catch (...) {
        std::error_code ignored;
        std::filesystem::remove_all(staging, ignored);
        throw;
    }
}

} // namespace fmimport
