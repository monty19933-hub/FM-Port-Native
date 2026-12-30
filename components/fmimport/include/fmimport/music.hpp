#pragma once

#include <cstdint>
#include <filesystem>

namespace fmimport {

struct MusicInfo {
    std::uint32_t frames{};
    std::uint32_t loop_begin{};
    std::uint32_t loop_end{};
    std::uint32_t notes{};
};

// Decode one sequence from a verified USA import. Only creates a new WAV.
// Remastered, the same notes are played with better means than the console's.
// Length and loop are the same.
MusicInfo render_music(const std::filesystem::path& cache, unsigned number,
                       const std::filesystem::path& output, bool remastered = false);

} // namespace fmimport
