#pragma once

#include <filesystem>
#include <stdexcept>
#include <string>
#include <string_view>
#include <system_error>
#include <vector>

#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#endif

namespace fmplatform {

inline std::filesystem::path path_from_utf8(std::string_view value) {
    return std::filesystem::path(std::u8string(value.begin(), value.end()));
}

inline std::string path_to_utf8(const std::filesystem::path& value) {
    const auto encoded = value.u8string();
    return {reinterpret_cast<const char*>(encoded.data()), encoded.size()};
}

inline bool path_component_equal(const std::filesystem::path& left,
                                 const std::filesystem::path& right) {
#ifdef _WIN32
    return CompareStringOrdinal(left.c_str(), -1, right.c_str(), -1, TRUE) == CSTR_EQUAL;
#else
    return left == right;
#endif
}

// Both files live in the same directory. A failed replacement must retain the
// previous save; deleting it to make rename succeed creates a data-loss gap.
inline void replace_file(const std::filesystem::path& temporary,
                         const std::filesystem::path& destination) {
#ifdef _WIN32
    if (!MoveFileExW(temporary.c_str(), destination.c_str(),
                     MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)) {
        throw std::system_error(static_cast<int>(GetLastError()), std::system_category(),
                                "cannot replace session file");
    }
#else
    std::filesystem::rename(temporary, destination);
#endif
}

#ifdef _WIN32
// Windows supplies UTF-16 arguments. Convert once at the process boundary so
// JSON, profile names, and filesystem paths have the same UTF-8 contract as Mac.
class Utf8Arguments {
public:
    Utf8Arguments(int count, wchar_t** values) {
        strings_.reserve(static_cast<std::size_t>(count));
        for (int index = 0; index < count; ++index) {
            const int size = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, values[index],
                                                -1, nullptr, 0, nullptr, nullptr);
            if (size <= 0) throw std::runtime_error("invalid UTF-16 command-line argument");
            std::string encoded(static_cast<std::size_t>(size), '\0');
            if (WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, values[index], -1,
                                    encoded.data(), size, nullptr, nullptr) != size) {
                throw std::runtime_error("could not encode command-line argument");
            }
            encoded.pop_back();
            strings_.push_back(std::move(encoded));
        }
        pointers_.reserve(strings_.size() + 1);
        for (auto& value : strings_) pointers_.push_back(value.data());
        pointers_.push_back(nullptr);
    }

    char** data() { return pointers_.data(); }

private:
    std::vector<std::string> strings_;
    std::vector<char*> pointers_;
};
#endif

} // namespace fmplatform
