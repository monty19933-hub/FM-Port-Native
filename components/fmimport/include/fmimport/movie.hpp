#pragma once

#include <array>
#include <cstdint>
#include <filesystem>
#include <span>
#include <string>
#include <vector>

namespace fmimport {

// Brightness for every point of the 320 x 240 picture, then one pair of color
// differences (blue, red) for each 2 x 2 points. 128 stands for zero.
inline constexpr unsigned movie_width = 320, movie_height = 240;
inline constexpr unsigned movie_picture_bytes = movie_width*movie_height*3/2;

struct MovieInfo {
    std::uint32_t pictures{};
    std::uint32_t samples{};
    std::uint32_t rate{};
};

// One compressed picture of the console's movie format, version 2.
std::vector<std::uint8_t> decode_picture(std::span<const std::uint8_t> packed);

// One 128-byte group of compressed sound: 28 samples for each of 8 units.
// History holds the last two samples of the left and of the right channel.
void decode_sound_group(std::span<const std::uint8_t, 128> group,
                        std::array<std::array<int, 2>, 2>& history,
                        std::vector<std::int16_t>& interleaved);

// The opening movie of a USA import, as far as the game shows it: NAME.bin
// with the pictures one after the other and NAME.wav. Only creates new files.
MovieInfo render_movie(const std::filesystem::path& cache,
                       const std::filesystem::path& pictures,
                       const std::filesystem::path& sound);

} // namespace fmimport
