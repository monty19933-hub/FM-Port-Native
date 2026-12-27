#include "native_io.hpp"

#include <chrono>
#include <fstream>
#include <iostream>

namespace {
std::string read(const std::filesystem::path& path) {
    std::ifstream stream(path, std::ios::binary);
    return {std::istreambuf_iterator<char>(stream), std::istreambuf_iterator<char>()};
}

void require(bool value, const char* message) {
    if (!value) throw std::runtime_error(message);
}
} // namespace

int main() {
    const std::string unicode_name = "duelist-\xc3\xa9-\xe9\xbe\x8d.fmprofile";
    const auto directory = std::filesystem::temp_directory_path() /
        ("fm-native-io-" + std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));
    try {
        std::filesystem::create_directories(directory);
        const auto path = directory / fmplatform::path_from_utf8(unicode_name);
        require(fmplatform::path_to_utf8(path.filename()) == unicode_name, "UTF-8 path did not round-trip");
        auto temporary = path;
        temporary += ".tmp";
        std::ofstream(path, std::ios::binary) << "previous save";
        std::ofstream(temporary, std::ios::binary) << "new save";
        fmplatform::replace_file(temporary, path);
        require(read(path) == "new save", "existing save was not replaced");
        require(!std::filesystem::exists(temporary), "temporary file remains after successful replacement");
        bool rejected = false;
        try {
            fmplatform::replace_file(temporary, path);
        } catch (const std::exception&) {
            rejected = true;
        }
        require(rejected, "replacement from missing file was not rejected");
        require(read(path) == "new save", "failed replacement damaged previous save");
#ifdef _WIN32
        require(fmplatform::path_component_equal(L"Retail-Cache", L"retail-cache"), "Windows cache containment is case-sensitive");
        wchar_t text[] = L"Duelist-\x00e9-\x9f8d";
        wchar_t* values[] = {text};
        fmplatform::Utf8Arguments arguments(1, values);
        require(std::string(arguments.data()[0]) == "Duelist-\xc3\xa9-\xe9\xbe\x8d", "UTF-16 argument was not converted to UTF-8");
#endif
        std::filesystem::remove_all(directory);
        std::cout << "FM_NATIVE_IO_OK\n";
        return 0;
    } catch (const std::exception& error) {
        std::error_code ignored;
        std::filesystem::remove_all(directory, ignored);
        std::cerr << error.what() << '\n';
        return 1;
    }
}
