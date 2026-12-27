#include "retail_json.hpp"

#include <algorithm>
#include <charconv>
#include <cctype>
#include <cstdint>
#include <limits>
#include <map>
#include <optional>
#include <stdexcept>
#include <string>
#include <utility>
#include <variant>

namespace fmcore::detail {
namespace {

constexpr std::size_t kMaximumJsonBytes = 64U * 1024U * 1024U;
constexpr std::size_t kMaximumJsonDepth = 128U;
constexpr std::size_t kMaximumItems = 2'000'000U;

struct ParseFailure {
    std::string code;
    std::string message;
};

[[noreturn]] void fail(std::string code, std::string message) {
    throw ParseFailure{std::move(code), std::move(message)};
}

struct Value {
    using Array = std::vector<Value>;
    using Object = std::map<std::string, Value, std::less<>>;
    using Storage = std::variant<std::nullptr_t, bool, std::int64_t, std::string, Array, Object>;
    Storage storage;

    explicit Value(std::nullptr_t value) : storage(value) {}
    explicit Value(bool value) : storage(value) {}
    explicit Value(std::int64_t value) : storage(value) {}
    explicit Value(std::string value) : storage(std::move(value)) {}
    explicit Value(Array value) : storage(std::move(value)) {}
    explicit Value(Object value) : storage(std::move(value)) {}
};

class Parser {
public:
    explicit Parser(std::string_view input) : input_(input) {
        if (input.size() > kMaximumJsonBytes) fail("retail_json_invalid", "Retail JSON exceeds 64 MiB");
    }

    Value parse() {
        whitespace();
        auto result = value(0U);
        whitespace();
        if (position_ != input_.size()) error("unexpected trailing data");
        return result;
    }

private:
    [[noreturn]] void error(std::string_view message) const {
        fail("retail_json_invalid", "Invalid retail JSON at byte " + std::to_string(position_) + ": " + std::string(message));
    }

    void whitespace() noexcept {
        while (position_ < input_.size()) {
            const char ch = input_[position_];
            if (ch != ' ' && ch != '\t' && ch != '\r' && ch != '\n') break;
            ++position_;
        }
    }

    bool consume(char expected) noexcept {
        if (position_ >= input_.size() || input_[position_] != expected) return false;
        ++position_;
        return true;
    }

    void item() {
        if (++items_ > kMaximumItems) error("too many JSON collection entries");
    }

    Value value(std::size_t depth) {
        if (depth > kMaximumJsonDepth) error("maximum nesting depth exceeded");
        whitespace();
        if (position_ >= input_.size()) error("unexpected end of input");
        switch (input_[position_]) {
        case 'n': literal("null"); return Value(nullptr);
        case 't': literal("true"); return Value(true);
        case 'f': literal("false"); return Value(false);
        case '"': return Value(string());
        case '[': return Value(array(depth + 1U));
        case '{': return Value(object(depth + 1U));
        default: return Value(integer());
        }
    }

    void literal(std::string_view text) {
        if (input_.substr(position_, text.size()) != text) error("invalid literal");
        position_ += text.size();
    }

    static void append_utf8(std::string& out, std::uint32_t cp) {
        if (cp <= 0x7fU) {
            out.push_back(static_cast<char>(cp));
        } else if (cp <= 0x7ffU) {
            out.push_back(static_cast<char>(0xc0U | (cp >> 6U)));
            out.push_back(static_cast<char>(0x80U | (cp & 0x3fU)));
        } else if (cp <= 0xffffU) {
            out.push_back(static_cast<char>(0xe0U | (cp >> 12U)));
            out.push_back(static_cast<char>(0x80U | ((cp >> 6U) & 0x3fU)));
            out.push_back(static_cast<char>(0x80U | (cp & 0x3fU)));
        } else {
            out.push_back(static_cast<char>(0xf0U | (cp >> 18U)));
            out.push_back(static_cast<char>(0x80U | ((cp >> 12U) & 0x3fU)));
            out.push_back(static_cast<char>(0x80U | ((cp >> 6U) & 0x3fU)));
            out.push_back(static_cast<char>(0x80U | (cp & 0x3fU)));
        }
    }

    std::uint32_t hex4() {
        if (position_ + 4U > input_.size()) error("truncated Unicode escape");
        std::uint32_t result = 0;
        for (std::size_t index = 0; index < 4U; ++index) {
            const char ch = input_[position_++];
            result <<= 4U;
            if (ch >= '0' && ch <= '9') result |= static_cast<std::uint32_t>(ch - '0');
            else if (ch >= 'a' && ch <= 'f') result |= static_cast<std::uint32_t>(ch - 'a' + 10);
            else if (ch >= 'A' && ch <= 'F') result |= static_cast<std::uint32_t>(ch - 'A' + 10);
            else error("invalid Unicode escape");
        }
        return result;
    }

    std::string string() {
        static_cast<void>(consume('"'));
        std::string out;
        while (position_ < input_.size()) {
            const auto byte = static_cast<unsigned char>(input_[position_++]);
            if (byte == static_cast<unsigned char>('"')) return out;
            if (byte == static_cast<unsigned char>('\\')) {
                if (position_ >= input_.size()) error("truncated escape");
                switch (input_[position_++]) {
                case '"': out.push_back('"'); break;
                case '\\': out.push_back('\\'); break;
                case '/': out.push_back('/'); break;
                case 'b': out.push_back('\b'); break;
                case 'f': out.push_back('\f'); break;
                case 'n': out.push_back('\n'); break;
                case 'r': out.push_back('\r'); break;
                case 't': out.push_back('\t'); break;
                case 'u': {
                    auto cp = hex4();
                    if (cp >= 0xd800U && cp <= 0xdbffU) {
                        if (position_ + 2U > input_.size() || input_[position_] != '\\' || input_[position_ + 1U] != 'u') {
                            error("unpaired Unicode surrogate");
                        }
                        position_ += 2U;
                        const auto low = hex4();
                        if (low < 0xdc00U || low > 0xdfffU) error("invalid Unicode surrogate");
                        cp = 0x10000U + ((cp - 0xd800U) << 10U) + low - 0xdc00U;
                    } else if (cp >= 0xdc00U && cp <= 0xdfffU) {
                        error("unpaired Unicode surrogate");
                    }
                    append_utf8(out, cp);
                    break;
                }
                default: error("invalid escape");
                }
            } else if (byte < 0x20U) {
                error("unescaped control character");
            } else if (byte < 0x80U) {
                out.push_back(static_cast<char>(byte));
            } else {
                // Catalog files are generated UTF-8. Copy a validated sequence.
                std::size_t extra = 0U;
                if (byte >= 0xc2U && byte <= 0xdfU) extra = 1U;
                else if (byte >= 0xe0U && byte <= 0xefU) extra = 2U;
                else if (byte >= 0xf0U && byte <= 0xf4U) extra = 3U;
                else error("invalid UTF-8 lead byte");
                out.push_back(static_cast<char>(byte));
                for (std::size_t offset = 0; offset < extra; ++offset) {
                    if (position_ >= input_.size()) error("truncated UTF-8 sequence");
                    const auto continuation = static_cast<unsigned char>(input_[position_++]);
                    if (continuation < 0x80U || continuation > 0xbfU) error("invalid UTF-8 continuation");
                    out.push_back(static_cast<char>(continuation));
                }
            }
        }
        error("unterminated string");
    }

    std::int64_t integer() {
        const auto begin = input_.data() + position_;
        const auto end = input_.data() + input_.size();
        std::int64_t result = 0;
        const auto parsed = std::from_chars(begin, end, result);
        if (parsed.ec != std::errc{} || parsed.ptr == begin) error("expected an integer");
        position_ += static_cast<std::size_t>(parsed.ptr - begin);
        if (position_ < input_.size() && (input_[position_] == '.' || input_[position_] == 'e' || input_[position_] == 'E')) {
            error("retail catalog numbers must be integers");
        }
        return result;
    }

    Value::Array array(std::size_t depth) {
        static_cast<void>(consume('['));
        Value::Array out;
        whitespace();
        if (consume(']')) return out;
        while (true) {
            item();
            out.push_back(value(depth));
            whitespace();
            if (consume(']')) return out;
            if (!consume(',')) error("expected ',' or ']'");
        }
    }

    Value::Object object(std::size_t depth) {
        static_cast<void>(consume('{'));
        Value::Object out;
        whitespace();
        if (consume('}')) return out;
        while (true) {
            whitespace();
            if (position_ >= input_.size() || input_[position_] != '"') error("expected object key");
            auto key = string();
            whitespace();
            if (!consume(':')) error("expected ':'");
            item();
            auto child = value(depth);
            if (!out.emplace(std::move(key), std::move(child)).second) error("duplicate object key");
            whitespace();
            if (consume('}')) return out;
            if (!consume(',')) error("expected ',' or '}'");
        }
    }

    std::string_view input_;
    std::size_t position_ = 0;
    std::size_t items_ = 0;
};

const Value::Object& object(const Value& value, std::string_view path) {
    const auto* result = std::get_if<Value::Object>(&value.storage);
    if (!result) fail("retail_field_invalid", std::string(path) + " must be an object");
    return *result;
}

const Value::Array& array(const Value& value, std::string_view path) {
    const auto* result = std::get_if<Value::Array>(&value.storage);
    if (!result) fail("retail_field_invalid", std::string(path) + " must be an array");
    return *result;
}

const Value& field(const Value::Object& value, std::string_view name, std::string_view path) {
    const auto found = value.find(name);
    if (found == value.end()) fail("retail_field_invalid", std::string(path) + " is missing '" + std::string(name) + "'");
    return found->second;
}

const Value* optional(const Value::Object& value, std::string_view name) {
    const auto found = value.find(name);
    return found == value.end() ? nullptr : &found->second;
}

const std::string& string(const Value& value, std::string_view path) {
    const auto* result = std::get_if<std::string>(&value.storage);
    if (!result) fail("retail_field_invalid", std::string(path) + " must be a string");
    return *result;
}

std::uint32_t uint32(const Value& value, std::string_view path) {
    const auto* result = std::get_if<std::int64_t>(&value.storage);
    if (!result || *result < 0 || static_cast<std::uint64_t>(*result) > std::numeric_limits<std::uint32_t>::max()) {
        fail("retail_field_invalid", std::string(path) + " must be an unsigned 32-bit integer");
    }
    return static_cast<std::uint32_t>(*result);
}

std::int32_t int32(const Value& value, std::string_view path) {
    const auto* result = std::get_if<std::int64_t>(&value.storage);
    if (!result || *result < std::numeric_limits<std::int32_t>::min() || *result > std::numeric_limits<std::int32_t>::max()) {
        fail("retail_field_invalid", std::string(path) + " must be a 32-bit integer");
    }
    return static_cast<std::int32_t>(*result);
}

std::string lower(std::string value) {
    std::transform(value.begin(), value.end(), value.begin(), [](unsigned char ch) {
        return static_cast<char>(std::tolower(ch));
    });
    return value;
}

GuardianStar guardian(std::string_view name, std::string_view path) {
    const auto value = lower(std::string(name));
    if (value == "sun" || value == "sol") return GuardianStar::Sun;
    if (value == "moon" || value == "luna") return GuardianStar::Moon;
    if (value == "venus") return GuardianStar::Venus;
    if (value == "mercury") return GuardianStar::Mercury;
    if (value == "mars") return GuardianStar::Mars;
    if (value == "jupiter") return GuardianStar::Jupiter;
    if (value == "saturn") return GuardianStar::Saturn;
    if (value == "uranus") return GuardianStar::Uranus;
    if (value == "pluto") return GuardianStar::Pluto;
    if (value == "neptune") return GuardianStar::Neptune;
    if (value == "none" || value.empty()) return GuardianStar::None;
    fail("retail_field_invalid", std::string(path) + " has unknown guardian star '" + value + "'");
}

std::string named_value(const Value& value, std::string_view path) {
    if (const auto* direct = std::get_if<std::string>(&value.storage)) return *direct;
    const auto& entry = object(value, path);
    return string(field(entry, "name", path), std::string(path) + ".name");
}

std::vector<std::uint32_t> weights(const Value& value, std::string path) {
    const auto& values = array(value, path);
    std::vector<std::uint32_t> out;
    out.reserve(values.size());
    for (std::size_t index = 0; index < values.size(); ++index) {
        out.push_back(uint32(values[index], path + "[" + std::to_string(index) + "]"));
    }
    return out;
}

std::string image_path(const Value::Object& card, std::string_view key) {
    if (const auto* images_value = optional(card, "images")) {
        const auto& images = object(*images_value, "card.images");
        if (const auto* value = optional(images, key)) {
            if (const auto* path = std::get_if<std::string>(&value->storage)) return *path;
            const auto& entry = object(*value, "card.images entry");
            if (const auto* path = optional(entry, "path")) return string(*path, "card.images.path");
        }
    }
    if (const auto* art_value = optional(card, "art")) {
        const auto& art = object(*art_value, "card.art");
        if (const auto* value = optional(art, key)) {
            if (const auto* path = std::get_if<std::string>(&value->storage)) return *path;
            const auto& entry = object(*value, "card.art entry");
            if (const auto* path = optional(entry, "path")) return string(*path, "card.art.path");
        }
    }
    return {};
}

RetailCardInfo parse_card(const Value& value, std::size_t index) {
    const auto path = "cards[" + std::to_string(index) + "]";
    const auto& card = object(value, path);
    RetailCardInfo result;
    result.id = string(field(card, "id", path), path + ".id");
    result.retail_id = optional(card, "retail_id") ? uint32(*optional(card, "retail_id"), path + ".retail_id") : static_cast<std::uint32_t>(index + 1U);
    result.name = string(field(card, "name", path), path + ".name");
    if (const auto* description = optional(card, "description")) result.description = string(*description, path + ".description");
    result.attack = int32(field(card, "attack", path), path + ".attack");
    result.defense = int32(field(card, "defense", path), path + ".defense");
    result.retail_type = named_value(field(card, "type", path), path + ".type");
    const auto kind = lower(result.retail_type);
    if (kind == "magic" || kind == "equip" || kind == "terrain") result.kind = CardKind::Spell;
    else if (kind == "trap") result.kind = CardKind::Trap;
    else if (kind == "ritual") result.kind = CardKind::Ritual;
    else result.kind = CardKind::Monster;
    if (const auto* level = optional(card, "level")) result.level = uint32(*level, path + ".level");
    if (const auto* attribute = optional(card, "attribute")) result.attribute = named_value(*attribute, path + ".attribute");
    const Value* guardian_one = optional(card, "guardian_star_1");
    const Value* guardian_two = optional(card, "guardian_star_2");
    if (guardian_one && guardian_two) {
        result.guardian_primary = guardian(named_value(*guardian_one, path + ".guardian_star_1"), path + ".guardian_star_1");
        result.guardian_secondary = guardian(named_value(*guardian_two, path + ".guardian_star_2"), path + ".guardian_star_2");
    } else if (const auto* guardians_value = optional(card, "guardian_stars")) {
        const auto& guardians = array(*guardians_value, path + ".guardian_stars");
        if (guardians.size() != 2U) fail("retail_field_invalid", path + ".guardian_stars must have two entries");
        result.guardian_primary = guardian(named_value(guardians[0], path + ".guardian_stars[0]"), path + ".guardian_stars[0]");
        result.guardian_secondary = guardian(named_value(guardians[1], path + ".guardian_stars[1]"), path + ".guardian_stars[1]");
    }
    if (const auto* password = optional(card, "password")) {
        if (!std::holds_alternative<std::nullptr_t>(password->storage)) {
            result.password = string(*password, path + ".password");
        }
    }
    if (const auto* cost = optional(card, "starchip_cost")) result.starchip_cost = uint32(*cost, path + ".starchip_cost");
    result.thumbnail_path = image_path(card, "thumbnail");
    result.full_art_path = image_path(card, "full");
    return result;
}

RetailDuelistInfo parse_duelist(const Value& value, std::size_t index) {
    const auto path = "duelists[" + std::to_string(index) + "]";
    const auto& duelist = object(value, path);
    RetailDuelistInfo result;
    result.id = string(field(duelist, "id", path), path + ".id");
    result.retail_id = optional(duelist, "retail_id") ? uint32(*optional(duelist, "retail_id"), path + ".retail_id") : static_cast<std::uint32_t>(index + 1U);
    result.name = string(field(duelist, "name", path), path + ".name");
    if (const auto* ai = optional(duelist, "ai_level")) result.ai_level = uint32(*ai, path + ".ai_level");
    else result.ai_level = std::min<std::uint32_t>(9U, 1U + result.retail_id / 5U);
    result.deck_weights = weights(field(duelist, "deck_weights", path), path + ".deck_weights");
    const Value* drops_value = optional(duelist, "drop_pools");
    if (!drops_value) drops_value = optional(duelist, "drop_weights");
    if (!drops_value) fail("retail_field_invalid", path + " is missing drop pools");
    const auto& drops = object(*drops_value, path + ".drop_pools");
    result.drop_pools.sa_pow = weights(field(drops, "sa_pow", path), path + ".drop_pools.sa_pow");
    result.drop_pools.bcd_pow = weights(field(drops, "bcd_pow", path), path + ".drop_pools.bcd_pow");
    result.drop_pools.sa_tec = weights(field(drops, "sa_tec", path), path + ".drop_pools.sa_tec");
    return result;
}

FusionRule parse_fusion(const Value& value, std::size_t index) {
    const auto path = "fusion_rules[" + std::to_string(index) + "]";
    const auto& fusion = object(value, path);
    FusionRule result;
    if (const auto* id = optional(fusion, "id")) result.id = string(*id, path + ".id");
    else {
        std::string number = std::to_string(index + 1U);
        result.id = "retail:fusion:" + std::string(5U - std::min<std::size_t>(5U, number.size()), '0') + number;
    }
    const Value* left = optional(fusion, "material_1");
    if (!left) left = optional(fusion, "left_card_id");
    const Value* right = optional(fusion, "material_2");
    if (!right) right = optional(fusion, "right_card_id");
    const Value* output = optional(fusion, "result");
    if (!output) output = optional(fusion, "result_card_id");
    if (!left || !right || !output) fail("retail_field_invalid", path + " has incomplete materials/result");
    result.left_card_id = string(*left, path + ".material_1");
    result.right_card_id = string(*right, path + ".material_2");
    result.result_card_id = string(*output, path + ".result");
    return result;
}

void parse_cards(ParsedRetailData& result, const Value& root) {
    const auto& values = array(field(object(root, "cards root"), "cards", "cards root"), "cards");
    result.cards.reserve(values.size());
    for (std::size_t index = 0; index < values.size(); ++index) result.cards.push_back(parse_card(values[index], index));
}

void parse_duelists(ParsedRetailData& result, const Value& root) {
    const auto& values = array(field(object(root, "duelists root"), "duelists", "duelists root"), "duelists");
    result.opponents.reserve(values.size());
    for (std::size_t index = 0; index < values.size(); ++index) result.opponents.push_back(parse_duelist(values[index], index));
}

void parse_fusions(ParsedRetailData& result, const Value& root, std::string_view key) {
    const auto& values = array(field(object(root, "fusions root"), key, "fusions root"), key);
    result.fusions.reserve(values.size());
    for (std::size_t index = 0; index < values.size(); ++index) result.fusions.push_back(parse_fusion(values[index], index));
}

template <typename T>
Result<T> failure(const ParseFailure& error) {
    Result<T> result;
    result.errors.push_back({error.code, error.message});
    return result;
}

}  // namespace

Result<ParsedRetailData> parse_normalized_retail_json(std::string_view json) {
    try {
        const auto root = Parser(json).parse();
        const auto& top = object(root, "native content");
        if (string(field(top, "schema", "native content"), "native content.schema") != "fm.native-content.v1") {
            fail("unsupported_retail_schema", "native_content.json is not fm.native-content.v1");
        }
        if (uint32(field(top, "contract_version", "native content"), "native content.contract_version") != 1U ||
            uint32(field(top, "cache_version", "native content"), "native content.cache_version") != 1U) {
            fail("unsupported_retail_schema", "native_content.json contract/cache version is not supported");
        }
        ParsedRetailData parsed;
        parsed.normalized = true;
        parsed.profile = string(field(top, "profile", "native content"), "native content.profile");
        const auto& source = object(field(top, "source", "native content"), "native content.source");
        parsed.source_bin_sha256 = string(field(source, "bin_sha256", "native content.source"), "native content.source.bin_sha256");
        parsed.payload_sha256 = string(
            field(top, "normalized_payload_sha256", "native content"),
            "native content.normalized_payload_sha256");
        const auto& content = object(field(top, "content", "native content"), "native content.content");

        const auto& cards = array(field(content, "cards", "native content.content"), "native content.content.cards");
        parsed.cards.reserve(cards.size());
        for (std::size_t index = 0; index < cards.size(); ++index) parsed.cards.push_back(parse_card(cards[index], index));
        const auto& duelists = array(field(content, "duelists", "native content.content"), "native content.content.duelists");
        parsed.opponents.reserve(duelists.size());
        for (std::size_t index = 0; index < duelists.size(); ++index) parsed.opponents.push_back(parse_duelist(duelists[index], index));
        const auto& fusions = array(field(content, "fusion_rules", "native content.content"), "native content.content.fusion_rules");
        parsed.fusions.reserve(fusions.size());
        for (std::size_t index = 0; index < fusions.size(); ++index) parsed.fusions.push_back(parse_fusion(fusions[index], index));
        Result<ParsedRetailData> result;
        result.value = std::move(parsed);
        return result;
    } catch (const ParseFailure& error) {
        return failure<ParsedRetailData>(error);
    }
}

Result<ParsedRetailData> parse_legacy_retail_json(
    std::string_view summary_json,
    std::string_view cards_json,
    std::string_view duelists_json,
    std::string_view fusions_json) {
    try {
        ParsedRetailData parsed;
        const auto summary_root = Parser(summary_json).parse();
        const auto& summary = object(summary_root, "catalog summary");
        parsed.profile = string(field(summary, "profile", "catalog summary"), "catalog summary.profile");
        parsed.source_bin_sha256 = string(field(summary, "source_bin_sha256", "catalog summary"), "catalog summary.source_bin_sha256");
        parsed.payload_sha256 = parsed.source_bin_sha256;
        parse_cards(parsed, Parser(cards_json).parse());
        parse_duelists(parsed, Parser(duelists_json).parse());
        parse_fusions(parsed, Parser(fusions_json).parse(), "fusions");
        Result<ParsedRetailData> result;
        result.value = std::move(parsed);
        return result;
    } catch (const ParseFailure& error) {
        return failure<ParsedRetailData>(error);
    }
}

}  // namespace fmcore::detail
