#include "fmimport/importer.hpp"
#include "fmimport/movie.hpp"
#include "fmimport/music.hpp"
#include <charconv>
#include "../../platform/native_io.hpp"

#include <filesystem>
#include <iostream>
#include <string>
#include <string_view>

#ifndef FMIMPORT_VERSION
#define FMIMPORT_VERSION "development"
#endif

namespace {

constexpr int kUsageExit = 64;
constexpr int kFailureExit = 2;

std::string json_string(std::string_view value) {
    std::string out = "\"";
    for (const char c : value) {
        switch (c) {
        case '"': out += "\\\""; break;
        case '\\': out += "\\\\"; break;
        case '\n': out += "\\n"; break;
        case '\r': out += "\\r"; break;
        case '\t': out += "\\t"; break;
        default: out += c; break;
        }
    }
    out += '"';
    return out;
}

void usage(std::ostream& out) {
    out << "fm-import - Yu-Gi-Oh! Forbidden Memories preservation importer\n\n"
        << "Usage:\n"
        << "  fm-import music <private-cache-directory> <number> <new.wav>\n"
        << "  fm-import movie <private-cache-directory> <new-pictures.bin> <new.wav>\n"
        << "  fm-import inspect <disc.cue>\n"
        << "  fm-import import  <disc.cue> --cache <private-cache-directory>\n"
        << "  fm-import upgrade-native <disc.cue> --cache <private-cache-directory>\n"
        << "  fm-import upgrade-ui <disc.cue> --cache <private-cache-directory>\n"
        << "  fm-import verify-ui <disc.cue> --cache <private-cache-directory>\n"
        << "  fm-import upgrade-ui-v2 <disc.cue> --cache <private-cache-directory>\n"
        << "  fm-import verify-ui-v2 <disc.cue> --cache <private-cache-directory>\n"
        << "  fm-import verify  <disc.cue> --cache <private-cache-directory>\n";
}

struct Arguments {
    std::string command;
    std::filesystem::path cue;
    std::filesystem::path cache;
};

Arguments parse_arguments(int argc, char** argv) {
    if (argc < 2) {
        throw std::invalid_argument("missing command");
    }
    Arguments args;
    args.command = argv[1];
    if (args.command != "inspect" && args.command != "import" &&
        args.command != "upgrade-native" && args.command != "upgrade-ui" &&
        args.command != "verify-ui" && args.command != "upgrade-ui-v2" &&
        args.command != "verify-ui-v2" && args.command != "verify") {
        throw std::invalid_argument("unknown command: " + args.command);
    }
    if (argc < 3) {
        throw std::invalid_argument("missing CUE path");
    }
    args.cue = fmplatform::path_from_utf8(argv[2]);
    for (int i = 3; i < argc; ++i) {
        const std::string option = argv[i];
        if (option == "--cache" && i + 1 < argc) {
            args.cache = fmplatform::path_from_utf8(argv[++i]);
        } else if (option.rfind("--cache=", 0) == 0) {
            args.cache = fmplatform::path_from_utf8(option.substr(8));
        } else {
            throw std::invalid_argument("unknown or incomplete option: " + option);
        }
    }
    if (args.command == "inspect" && !args.cache.empty()) {
        throw std::invalid_argument("inspect does not accept --cache");
    }
    if ((args.command == "import" || args.command == "upgrade-native" ||
         args.command == "upgrade-ui" || args.command == "verify-ui" ||
         args.command == "upgrade-ui-v2" || args.command == "verify-ui-v2" ||
         args.command == "verify") && args.cache.empty()) {
        throw std::invalid_argument(args.command + " requires --cache <directory>");
    }
    return args;
}

} // namespace

#ifdef _WIN32
int wmain(int argc, wchar_t** wide_argv) {
    fmplatform::Utf8Arguments arguments(argc, wide_argv);
    char** argv = arguments.data();
#else
int main(int argc, char** argv) {
#endif
    if (argc == 2 && (std::string(argv[1]) == "--help" || std::string(argv[1]) == "-h")) {
        usage(std::cout);
        return 0;
    }
    if (argc == 2 && std::string(argv[1]) == "--version") {
        std::cout << "fm-import " << FMIMPORT_VERSION << " cache-v"
                  << fmimport::kCacheVersion
                  << " native-content-v1 retail-ui-v1 retail-ui-v2\n";
        return 0;
    }

    try {
        const bool remastered = argc == 6 && std::string_view(argv[5]) == "remastered";
        if ((argc == 5 || remastered) && std::string_view(argv[1]) == "music") {
            const std::string_view song(argv[3]);
            unsigned number{};
            const auto parsed = std::from_chars(song.begin(), song.end(), number);
            if (parsed.ec != std::errc{} || parsed.ptr != song.end() || number >= 57)
                throw std::invalid_argument("expected a music index between 0 and 56");
            const auto result = fmimport::render_music(fmplatform::path_from_utf8(argv[2]),
                number, fmplatform::path_from_utf8(argv[4]), remastered);
            std::cout << "{\"ok\":true,\"frames\":" << result.frames
                      << ",\"loop_begin\":" << result.loop_begin << ",\"loop_end\":" << result.loop_end
                      << ",\"notes\":" << result.notes << "}\n";
            return 0;
        }
        if (argc == 5 && std::string_view(argv[1]) == "movie") {
            const auto result = fmimport::render_movie(fmplatform::path_from_utf8(argv[2]),
                fmplatform::path_from_utf8(argv[3]), fmplatform::path_from_utf8(argv[4]));
            std::cout << "{\"ok\":true,\"pictures\":" << result.pictures << ",\"samples\":"
                      << result.samples << ",\"rate\":" << result.rate << "}\n";
            return 0;
        }
        const auto args = parse_arguments(argc, argv);
        if (args.command == "inspect") {
            std::cout << fmimport::inspect_disc(args.cue).json;
            return 0;
        }
        if (args.command == "import") {
            const auto result = fmimport::import_disc(args.cue, args.cache);
            std::cout << "{\"command\":\"import\",\"ok\":true,\"cache\":"
                      << json_string(fmplatform::path_to_utf8(result.cache_path)) << ",\"source_sha256\":\""
                      << result.manifest.bin_sha256 << "\",\"counts\":{\"cards\":"
                      << result.catalog.cards.size() << ",\"duelists\":"
                      << result.catalog.duelists.size() << ",\"fusions\":"
                      << result.catalog.fusions.size() << ",\"equips\":"
                      << result.catalog.equips.size()
                      << ",\"thumbnails\":722,\"full_art\":722},\"native_content\":{"
                      << "\"path\":\"catalog/native_content.json\","
                      << "\"schema\":\"fm.native-content.v1\","
                      << "\"normalized_payload_sha256\":\""
                      << result.normalized_payload_sha256 << "\",\"sha256\":\""
                      << result.native_content_sha256 << "\"}}\n";
            return 0;
        }
        if (args.command == "upgrade-native") {
            const auto result = fmimport::upgrade_native_content(args.cue, args.cache);
            std::cout << "{\"command\":\"upgrade-native\",\"ok\":true,\"cache\":"
                      << json_string(fmplatform::path_to_utf8(std::filesystem::absolute(args.cache).lexically_normal()))
                      << ",\"source_sha256\":\"" << result.source_sha256
                      << "\",\"verified_files\":" << result.verified_files
                      << ",\"verified_assets\":" << result.verified_assets
                      << ",\"native_content\":{\"path\":\"catalog/native_content.json\","
                      << "\"schema\":\"fm.native-content.v1\","
                      << "\"normalized_payload_sha256\":\""
                      << result.normalized_payload_sha256 << "\",\"sha256\":\""
                      << result.native_content_sha256 << "\"}}\n";
            return 0;
        }
        if (args.command == "upgrade-ui" || args.command == "verify-ui" ||
            args.command == "upgrade-ui-v2" || args.command == "verify-ui-v2") {
            const bool v2 = args.command.ends_with("-v2");
            const auto result = args.command == "upgrade-ui-v2"
                                    ? fmimport::upgrade_retail_ui_v2(args.cue, args.cache)
                                : args.command == "verify-ui-v2"
                                    ? fmimport::verify_retail_ui_v2(args.cue, args.cache)
                                : args.command == "upgrade-ui"
                                    ? fmimport::upgrade_retail_ui(args.cue, args.cache)
                                    : fmimport::verify_retail_ui(args.cue, args.cache);
            std::cout << "{\"command\":\"" << args.command
                      << "\",\"ok\":" << (result.ok ? "true" : "false")
                      << ",\"cache\":"
                      << json_string(fmplatform::path_to_utf8(std::filesystem::absolute(args.cache)
                                         .lexically_normal()))
                      << ",\"source_sha256\":\"" << result.source_sha256
                      << "\",\"base_cache\":{\"verified_files\":"
                      << result.verified_base_files << ",\"verified_assets\":"
                      << result.verified_base_assets
                      << "},\"retail_ui\":{\"path\":"
                      << json_string(v2 ? "presentation/retail-ui-v2/manifest.json"
                                        : "presentation/retail-ui-v1/manifest.json")
                      << ",\"schema\":"
                      << json_string(v2 ? "fm.retail-ui-cache.v2" : "fm.retail-ui-cache.v1")
                      << ",\"verified_files\":"
                      << result.verified_ui_files << ",\"verified_assets\":"
                      << result.verified_ui_assets << ",\"manifest_sha256\":\""
                      << result.manifest_sha256 << "\"}}\n";
            return result.ok ? 0 : kFailureExit;
        }
        const auto result = fmimport::verify_cache(args.cue, args.cache);
        std::cout << "{\"command\":\"verify\",\"ok\":" << (result.ok ? "true" : "false")
                  << ",\"source_sha256\":\"" << result.source_sha256
                  << "\",\"verified_files\":" << result.verified_files
                  << ",\"verified_assets\":" << result.verified_assets
                  << ",\"native_content\":{\"path\":\"catalog/native_content.json\","
                  << "\"schema\":\"fm.native-content.v1\",\"normalized_payload_sha256\":\""
                  << result.normalized_payload_sha256 << "\",\"sha256\":\""
                  << result.native_content_sha256 << "\"}}\n";
        return result.ok ? 0 : kFailureExit;
    } catch (const std::invalid_argument& error) {
        std::cerr << "fm-import: " << error.what() << "\n";
        usage(std::cerr);
        return kUsageExit;
    } catch (const std::exception& error) {
        std::cerr << "{\"ok\":false,\"error\":" << json_string(error.what()) << "}\n";
        return kFailureExit;
    }
}
