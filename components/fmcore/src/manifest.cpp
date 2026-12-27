#include "fmcore/fmcore.hpp"
#include "digest.hpp"

#include <algorithm>
#include <array>
#include <charconv>
#include <cstdint>
#include <functional>
#include <initializer_list>
#include <limits>
#include <map>
#include <set>
#include <string>
#include <string_view>
#include <utility>
#include <variant>
#include <vector>

namespace fmcore {
namespace {

constexpr std::size_t kMaximumManifestBytes = 64U * 1024U * 1024U;
constexpr std::size_t kMaximumJsonDepth = 128U;
constexpr std::size_t kMaximumJsonItems = 1'000'000U;

struct ManifestFailure {
    std::string code;
    std::string message;
};

[[noreturn]] void fail(std::string code, std::string message) {
    throw ManifestFailure{std::move(code), std::move(message)};
}

struct JsonValue {
    using Array = std::vector<JsonValue>;
    using Object = std::map<std::string, JsonValue, std::less<>>;
    using Storage = std::variant<std::nullptr_t, bool, std::int64_t, std::string, Array, Object>;

    Storage storage;

    explicit JsonValue(std::nullptr_t value) : storage(value) {}
    explicit JsonValue(bool value) : storage(value) {}
    explicit JsonValue(std::int64_t value) : storage(value) {}
    explicit JsonValue(std::string value) : storage(std::move(value)) {}
    explicit JsonValue(Array value) : storage(std::move(value)) {}
    explicit JsonValue(Object value) : storage(std::move(value)) {}
};

class JsonParser {
public:
    explicit JsonParser(std::string_view input) : input_(input) {
        if (input_.size() > kMaximumManifestBytes) {
            fail("manifest_json_invalid", "Manifest JSON exceeds the 64 MiB size limit");
        }
    }

    JsonValue parse_document() {
        skip_whitespace();
        if (position_ == input_.size()) json_error("expected a JSON value");
        auto value = parse_value(0U);
        skip_whitespace();
        if (position_ != input_.size()) json_error("unexpected trailing data");
        return value;
    }

private:
    [[noreturn]] void json_error(std::string_view message) const {
        fail(
            "manifest_json_invalid",
            "Invalid JSON at byte " + std::to_string(position_) + ": " + std::string(message));
    }

    void skip_whitespace() noexcept {
        while (position_ < input_.size()) {
            const char value = input_[position_];
            if (value != ' ' && value != '\t' && value != '\r' && value != '\n') break;
            ++position_;
        }
    }

    bool consume(char expected) noexcept {
        if (position_ >= input_.size() || input_[position_] != expected) return false;
        ++position_;
        return true;
    }

    void count_item() {
        ++item_count_;
        if (item_count_ > kMaximumJsonItems) json_error("too many JSON collection items");
    }

    JsonValue parse_value(std::size_t depth) {
        if (depth > kMaximumJsonDepth) json_error("maximum nesting depth exceeded");
        skip_whitespace();
        if (position_ >= input_.size()) json_error("unexpected end of input");
        switch (input_[position_]) {
        case 'n': return parse_literal("null", JsonValue(nullptr));
        case 't': return parse_literal("true", JsonValue(true));
        case 'f': return parse_literal("false", JsonValue(false));
        case '"': return JsonValue(parse_string());
        case '[': return JsonValue(parse_array(depth + 1U));
        case '{': return JsonValue(parse_object(depth + 1U));
        default:
            if (input_[position_] == '-' ||
                (input_[position_] >= '0' && input_[position_] <= '9')) {
                return JsonValue(parse_integer_number());
            }
            json_error("unexpected token");
        }
    }

    JsonValue parse_literal(std::string_view literal, JsonValue value) {
        if (input_.substr(position_, literal.size()) != literal) json_error("invalid literal");
        position_ += literal.size();
        return value;
    }

    static bool is_continuation(unsigned char value) noexcept {
        return value >= 0x80U && value <= 0xbfU;
    }

    void append_literal_utf8(std::string& output, unsigned char lead) {
        const std::size_t start = position_ - 1U;
        std::size_t length = 0U;
        if (lead >= 0xc2U && lead <= 0xdfU) {
            length = 2U;
        } else if (lead >= 0xe0U && lead <= 0xefU) {
            length = 3U;
        } else if (lead >= 0xf0U && lead <= 0xf4U) {
            length = 4U;
        } else {
            json_error("invalid UTF-8 lead byte in string");
        }
        if (start + length > input_.size()) json_error("truncated UTF-8 sequence in string");
        const auto byte_at = [&](std::size_t offset) {
            return static_cast<unsigned char>(input_[start + offset]);
        };
        for (std::size_t offset = 1U; offset < length; ++offset) {
            if (!is_continuation(byte_at(offset))) json_error("invalid UTF-8 continuation byte in string");
        }
        if ((lead == 0xe0U && byte_at(1U) < 0xa0U) ||
            (lead == 0xedU && byte_at(1U) > 0x9fU) ||
            (lead == 0xf0U && byte_at(1U) < 0x90U) ||
            (lead == 0xf4U && byte_at(1U) > 0x8fU)) {
            json_error("non-canonical or invalid UTF-8 sequence in string");
        }
        output.append(input_.substr(start, length));
        position_ = start + length;
    }

    std::uint32_t parse_hex_quad() {
        if (position_ + 4U > input_.size()) json_error("truncated Unicode escape");
        std::uint32_t value = 0U;
        for (std::size_t i = 0U; i < 4U; ++i) {
            const char digit = input_[position_++];
            value <<= 4U;
            if (digit >= '0' && digit <= '9') {
                value |= static_cast<std::uint32_t>(digit - '0');
            } else if (digit >= 'a' && digit <= 'f') {
                value |= static_cast<std::uint32_t>(digit - 'a' + 10);
            } else if (digit >= 'A' && digit <= 'F') {
                value |= static_cast<std::uint32_t>(digit - 'A' + 10);
            } else {
                json_error("invalid hexadecimal digit in Unicode escape");
            }
        }
        return value;
    }

    static void append_codepoint(std::string& output, std::uint32_t codepoint) {
        if (codepoint <= 0x7fU) {
            output.push_back(static_cast<char>(codepoint));
        } else if (codepoint <= 0x7ffU) {
            output.push_back(static_cast<char>(0xc0U | (codepoint >> 6U)));
            output.push_back(static_cast<char>(0x80U | (codepoint & 0x3fU)));
        } else if (codepoint <= 0xffffU) {
            output.push_back(static_cast<char>(0xe0U | (codepoint >> 12U)));
            output.push_back(static_cast<char>(0x80U | ((codepoint >> 6U) & 0x3fU)));
            output.push_back(static_cast<char>(0x80U | (codepoint & 0x3fU)));
        } else {
            output.push_back(static_cast<char>(0xf0U | (codepoint >> 18U)));
            output.push_back(static_cast<char>(0x80U | ((codepoint >> 12U) & 0x3fU)));
            output.push_back(static_cast<char>(0x80U | ((codepoint >> 6U) & 0x3fU)));
            output.push_back(static_cast<char>(0x80U | (codepoint & 0x3fU)));
        }
    }

    void append_unicode_escape(std::string& output) {
        std::uint32_t codepoint = parse_hex_quad();
        if (codepoint >= 0xd800U && codepoint <= 0xdbffU) {
            if (position_ + 2U > input_.size() || input_[position_] != '\\' ||
                input_[position_ + 1U] != 'u') {
                json_error("high surrogate is not followed by a low surrogate");
            }
            position_ += 2U;
            const std::uint32_t low = parse_hex_quad();
            if (low < 0xdc00U || low > 0xdfffU) json_error("invalid low surrogate");
            codepoint = 0x10000U + ((codepoint - 0xd800U) << 10U) + (low - 0xdc00U);
        } else if (codepoint >= 0xdc00U && codepoint <= 0xdfffU) {
            json_error("unpaired low surrogate");
        }
        append_codepoint(output, codepoint);
    }

    std::string parse_string() {
        if (!consume('"')) json_error("expected string");
        std::string output;
        while (position_ < input_.size()) {
            const unsigned char value = static_cast<unsigned char>(input_[position_++]);
            if (value == static_cast<unsigned char>('"')) return output;
            if (value == static_cast<unsigned char>('\\')) {
                if (position_ >= input_.size()) json_error("truncated string escape");
                const char escaped = input_[position_++];
                switch (escaped) {
                case '"': output.push_back('"'); break;
                case '\\': output.push_back('\\'); break;
                case '/': output.push_back('/'); break;
                case 'b': output.push_back('\b'); break;
                case 'f': output.push_back('\f'); break;
                case 'n': output.push_back('\n'); break;
                case 'r': output.push_back('\r'); break;
                case 't': output.push_back('\t'); break;
                case 'u': append_unicode_escape(output); break;
                default: json_error("invalid string escape");
                }
            } else if (value < 0x20U) {
                json_error("unescaped control character in string");
            } else if (value < 0x80U) {
                output.push_back(static_cast<char>(value));
            } else {
                append_literal_utf8(output, value);
            }
        }
        json_error("unterminated string");
    }

    std::int64_t parse_integer_number() {
        const bool negative = consume('-');
        std::string digits;
        if (position_ >= input_.size()) json_error("truncated number");
        if (input_[position_] == '0') {
            digits.push_back('0');
            ++position_;
            if (position_ < input_.size() && input_[position_] >= '0' && input_[position_] <= '9') {
                json_error("leading zero in number");
            }
        } else if (input_[position_] >= '1' && input_[position_] <= '9') {
            while (position_ < input_.size() && input_[position_] >= '0' && input_[position_] <= '9') {
                digits.push_back(input_[position_++]);
            }
        } else {
            json_error("invalid number");
        }

        std::size_t fractional_digits = 0U;
        if (consume('.')) {
            if (position_ >= input_.size() || input_[position_] < '0' || input_[position_] > '9') {
                json_error("fraction has no digits");
            }
            while (position_ < input_.size() && input_[position_] >= '0' && input_[position_] <= '9') {
                digits.push_back(input_[position_++]);
                ++fractional_digits;
            }
        }

        std::int64_t exponent = 0;
        if (position_ < input_.size() && (input_[position_] == 'e' || input_[position_] == 'E')) {
            ++position_;
            const bool exponent_negative = consume('-');
            if (!exponent_negative) static_cast<void>(consume('+'));
            if (position_ >= input_.size() || input_[position_] < '0' || input_[position_] > '9') {
                json_error("exponent has no digits");
            }
            while (position_ < input_.size() && input_[position_] >= '0' && input_[position_] <= '9') {
                if (exponent <= 100000) {
                    exponent = exponent * 10 + static_cast<std::int64_t>(input_[position_] - '0');
                }
                ++position_;
            }
            if (exponent > 100000) fail("manifest_field_invalid", "JSON integer exponent is out of range");
            if (exponent_negative) exponent = -exponent;
        }

        const bool all_zero = std::all_of(digits.begin(), digits.end(), [](char value) { return value == '0'; });
        if (all_zero) return 0;
        const std::int64_t fractional = fractional_digits > static_cast<std::size_t>(std::numeric_limits<std::int64_t>::max())
            ? std::numeric_limits<std::int64_t>::max()
            : static_cast<std::int64_t>(fractional_digits);
        const std::int64_t scale = exponent - fractional;
        if (scale < 0) {
            const auto remove_count = static_cast<std::uint64_t>(-scale);
            if (remove_count > static_cast<std::uint64_t>(digits.size())) {
                fail("manifest_field_invalid", "Manifest numbers must have integral values");
            }
            for (std::uint64_t offset = 0U; offset < remove_count; ++offset) {
                const auto index = digits.size() - 1U - static_cast<std::size_t>(offset);
                if (digits[index] != '0') fail("manifest_field_invalid", "Manifest numbers must have integral values");
            }
            digits.resize(digits.size() - static_cast<std::size_t>(remove_count));
        } else if (scale > 0) {
            const auto append_count = static_cast<std::uint64_t>(scale);
            if (append_count > 19U || digits.size() + static_cast<std::size_t>(append_count) > 19U) {
                fail("manifest_field_invalid", "Manifest integer is out of range");
            }
            digits.append(static_cast<std::size_t>(append_count), '0');
        }

        const auto first_nonzero = digits.find_first_not_of('0');
        if (first_nonzero == std::string::npos) return 0;
        digits.erase(0U, first_nonzero);
        if (digits.size() > 19U) fail("manifest_field_invalid", "Manifest integer is out of range");
        std::uint64_t magnitude = 0U;
        const auto parsed = std::from_chars(digits.data(), digits.data() + digits.size(), magnitude, 10);
        if (parsed.ec != std::errc{} || parsed.ptr != digits.data() + digits.size()) {
            fail("manifest_field_invalid", "Manifest integer is out of range");
        }
        constexpr std::uint64_t maximum_positive = 0x7fffffffffffffffULL;
        constexpr std::uint64_t maximum_negative = 0x8000000000000000ULL;
        if ((!negative && magnitude > maximum_positive) || (negative && magnitude > maximum_negative)) {
            fail("manifest_field_invalid", "Manifest integer is out of range");
        }
        if (!negative) return static_cast<std::int64_t>(magnitude);
        if (magnitude == maximum_negative) return std::numeric_limits<std::int64_t>::min();
        return -static_cast<std::int64_t>(magnitude);
    }

    JsonValue::Array parse_array(std::size_t depth) {
        static_cast<void>(consume('['));
        JsonValue::Array values;
        skip_whitespace();
        if (consume(']')) return values;
        while (true) {
            count_item();
            values.push_back(parse_value(depth));
            skip_whitespace();
            if (consume(']')) return values;
            if (!consume(',')) json_error("expected ',' or ']' in array");
            skip_whitespace();
        }
    }

    JsonValue::Object parse_object(std::size_t depth) {
        static_cast<void>(consume('{'));
        JsonValue::Object values;
        skip_whitespace();
        if (consume('}')) return values;
        while (true) {
            if (position_ >= input_.size() || input_[position_] != '"') json_error("expected object key");
            std::string key = parse_string();
            skip_whitespace();
            if (!consume(':')) json_error("expected ':' after object key");
            count_item();
            auto value = parse_value(depth);
            if (!values.emplace(key, std::move(value)).second) {
                json_error("duplicate object key '" + key + "'");
            }
            skip_whitespace();
            if (consume('}')) return values;
            if (!consume(',')) json_error("expected ',' or '}' in object");
            skip_whitespace();
        }
    }

    std::string_view input_;
    std::size_t position_ = 0U;
    std::size_t item_count_ = 0U;
};

void append_json_string(std::string& output, std::string_view value) {
    constexpr char hex[] = "0123456789abcdef";
    output.push_back('"');
    for (const char raw_byte : value) {
        const auto byte = static_cast<unsigned char>(raw_byte);
        switch (byte) {
        case '"': output += "\\\""; break;
        case '\\': output += "\\\\"; break;
        case '\b': output += "\\b"; break;
        case '\f': output += "\\f"; break;
        case '\n': output += "\\n"; break;
        case '\r': output += "\\r"; break;
        case '\t': output += "\\t"; break;
        default:
            if (byte < 0x20U) {
                output += "\\u00";
                output.push_back(hex[(byte >> 4U) & 0x0fU]);
                output.push_back(hex[byte & 0x0fU]);
            } else {
                output.push_back(static_cast<char>(byte));
            }
        }
    }
    output.push_back('"');
}

void append_canonical_json(std::string& output, const JsonValue& value) {
    if (std::holds_alternative<std::nullptr_t>(value.storage)) {
        output += "null";
    } else if (const auto* boolean = std::get_if<bool>(&value.storage)) {
        output += *boolean ? "true" : "false";
    } else if (const auto* integer = std::get_if<std::int64_t>(&value.storage)) {
        output += std::to_string(*integer);
    } else if (const auto* string = std::get_if<std::string>(&value.storage)) {
        append_json_string(output, *string);
    } else if (const auto* array = std::get_if<JsonValue::Array>(&value.storage)) {
        output.push_back('[');
        for (std::size_t index = 0U; index < array->size(); ++index) {
            if (index != 0U) output.push_back(',');
            append_canonical_json(output, (*array)[index]);
        }
        output.push_back(']');
    } else {
        const auto& object = std::get<JsonValue::Object>(value.storage);
        output.push_back('{');
        bool first = true;
        for (const auto& [key, child] : object) {
            if (!first) output.push_back(',');
            first = false;
            append_json_string(output, key);
            output.push_back(':');
            append_canonical_json(output, child);
        }
        output.push_back('}');
    }
}

using detail::sha256;

const JsonValue::Object& require_object(const JsonValue& value, std::string_view path) {
    const auto* object = std::get_if<JsonValue::Object>(&value.storage);
    if (object == nullptr) fail("manifest_field_invalid", std::string(path) + " must be an object");
    return *object;
}

const JsonValue::Array& require_array(const JsonValue& value, std::string_view path) {
    const auto* array = std::get_if<JsonValue::Array>(&value.storage);
    if (array == nullptr) fail("manifest_field_invalid", std::string(path) + " must be an array");
    return *array;
}

const std::string& require_string(const JsonValue& value, std::string_view path) {
    const auto* string = std::get_if<std::string>(&value.storage);
    if (string == nullptr) fail("manifest_field_invalid", std::string(path) + " must be a string");
    return *string;
}

std::int64_t require_integer(const JsonValue& value, std::string_view path) {
    const auto* integer = std::get_if<std::int64_t>(&value.storage);
    if (integer == nullptr) fail("manifest_field_invalid", std::string(path) + " must be an integer");
    return *integer;
}

bool require_boolean(const JsonValue& value, std::string_view path) {
    const auto* boolean = std::get_if<bool>(&value.storage);
    if (boolean == nullptr) fail("manifest_field_invalid", std::string(path) + " must be a boolean");
    return *boolean;
}

const JsonValue& required_field(
    const JsonValue::Object& object,
    std::string_view key,
    std::string_view path) {
    const auto found = object.find(key);
    if (found == object.end()) {
        fail("manifest_field_invalid", std::string(path) + " is missing required field '" + std::string(key) + "'");
    }
    return found->second;
}

const JsonValue* optional_field(const JsonValue::Object& object, std::string_view key) {
    const auto found = object.find(key);
    return found == object.end() ? nullptr : &found->second;
}

void validate_fields(
    const JsonValue::Object& object,
    std::string_view path,
    std::initializer_list<std::string_view> allowed,
    std::initializer_list<std::string_view> required) {
    for (const auto& [key, unused] : object) {
        static_cast<void>(unused);
        if (std::find(allowed.begin(), allowed.end(), key) == allowed.end()) {
            fail("manifest_field_invalid", std::string(path) + " has unexpected field '" + key + "'");
        }
    }
    for (const auto key : required) static_cast<void>(required_field(object, key, path));
}

bool lowercase_id_character(char value) noexcept {
    return (value >= 'a' && value <= 'z') || (value >= '0' && value <= '9') ||
        value == '.' || value == '_' || value == '-';
}

bool valid_pack_id(std::string_view id) noexcept {
    std::string_view suffix;
    if (id.starts_with("retail:")) {
        suffix = id.substr(7U);
    } else if (id.starts_with("mod:")) {
        suffix = id.substr(4U);
    } else {
        return false;
    }
    if (suffix.empty() || !((suffix.front() >= 'a' && suffix.front() <= 'z') ||
        (suffix.front() >= '0' && suffix.front() <= '9'))) {
        return false;
    }
    return std::all_of(suffix.begin(), suffix.end(), lowercase_id_character);
}

bool valid_definition_id(std::string_view id) noexcept {
    if (id.starts_with("retail:")) {
        const auto suffix = id.substr(7U);
        return suffix.size() == 4U && std::all_of(suffix.begin(), suffix.end(), [](char value) {
            return value >= '0' && value <= '9';
        });
    }
    if (!id.starts_with("mod:")) return false;
    const auto remainder = id.substr(4U);
    const auto separator = remainder.find(':');
    if (separator == std::string_view::npos || separator == 0U || separator + 1U >= remainder.size() ||
        remainder.find(':', separator + 1U) != std::string_view::npos) {
        return false;
    }
    return std::all_of(remainder.begin(), remainder.end(), [](char value) {
        return value == ':' || lowercase_id_character(value);
    });
}

bool valid_version(std::string_view version) noexcept {
    std::size_t components = 0U;
    std::size_t component_digits = 0U;
    for (const char value : version) {
        if (value == '.') {
            if (component_digits == 0U || components >= 2U) return false;
            ++components;
            component_digits = 0U;
        } else if (value >= '0' && value <= '9') {
            ++component_digits;
        } else {
            return false;
        }
    }
    return components == 2U && component_digits != 0U;
}

bool valid_sha256(std::string_view hash) noexcept {
    return hash.size() == 64U && std::all_of(hash.begin(), hash.end(), [](char value) {
        return (value >= '0' && value <= '9') || (value >= 'a' && value <= 'f');
    });
}

void validate_definition_reference(std::string_view id, std::string_view path) {
    if (!valid_definition_id(id)) {
        fail("invalid_id", std::string(path) + " has invalid definition id '" + std::string(id) + "'");
    }
}

void validate_owned_definition(
    std::string_view pack_id,
    bool declares_retail_overrides,
    std::string_view id,
    std::string_view path) {
    validate_definition_reference(id, path);
    if (pack_id.starts_with("mod:") && id.starts_with("mod:") && !id.starts_with(std::string(pack_id) + ":")) {
        fail("invalid_id", std::string(path) + " id '" + std::string(id) + "' is outside pack namespace '" + std::string(pack_id) + "'");
    }
    if (pack_id.starts_with("mod:") && id.starts_with("retail:") && !declares_retail_overrides) {
        fail("undeclared_retail_override", std::string(path) + " uses a retail id without declaring retail overrides");
    }
    if (pack_id.starts_with("retail:") && id.starts_with("mod:")) {
        fail("invalid_id", std::string(path) + " id '" + std::string(id) + "' is not a retail definition");
    }
}

std::uint32_t read_schema_version(const JsonValue::Object& object, std::string_view path, bool required) {
    const auto* field = optional_field(object, "schema_version");
    if (field == nullptr) {
        if (required) fail("manifest_field_invalid", std::string(path) + " is missing required field 'schema_version'");
        return kSchemaVersion;
    }
    const auto value = require_integer(*field, std::string(path) + ".schema_version");
    if (value != static_cast<std::int64_t>(kSchemaVersion)) {
        fail("unsupported_schema", std::string(path) + " uses unsupported schema version " + std::to_string(value));
    }
    return static_cast<std::uint32_t>(value);
}

std::int32_t read_nonnegative_int32(const JsonValue& value, std::string_view path, bool positive = false) {
    const auto integer = require_integer(value, path);
    const auto minimum = positive ? 1 : 0;
    if (integer < minimum || integer > std::numeric_limits<std::int32_t>::max()) {
        fail("manifest_field_invalid", std::string(path) + " is outside its allowed integer range");
    }
    return static_cast<std::int32_t>(integer);
}

std::uint32_t read_nonnegative_uint32(const JsonValue& value, std::string_view path) {
    const auto integer = require_integer(value, path);
    if (integer < 0 || static_cast<std::uint64_t>(integer) > std::numeric_limits<std::uint32_t>::max()) {
        fail("manifest_field_invalid", std::string(path) + " is outside its allowed integer range");
    }
    return static_cast<std::uint32_t>(integer);
}

std::size_t read_size(const JsonValue& value, std::string_view path, bool positive) {
    const auto integer = require_integer(value, path);
    const auto minimum = positive ? 1 : 0;
    if (integer < minimum || static_cast<std::uint64_t>(integer) > std::numeric_limits<std::size_t>::max()) {
        fail("manifest_field_invalid", std::string(path) + " is outside its allowed integer range");
    }
    return static_cast<std::size_t>(integer);
}

std::vector<std::string> read_string_array(const JsonValue& value, std::string_view path) {
    const auto& array = require_array(value, path);
    std::vector<std::string> strings;
    strings.reserve(array.size());
    for (std::size_t index = 0U; index < array.size(); ++index) {
        strings.push_back(require_string(array[index], std::string(path) + "[" + std::to_string(index) + "]"));
    }
    return strings;
}

std::vector<std::string> read_id_array(const JsonValue& value, std::string_view path) {
    auto ids = read_string_array(value, path);
    for (std::size_t index = 0U; index < ids.size(); ++index) {
        validate_definition_reference(ids[index], std::string(path) + "[" + std::to_string(index) + "]");
    }
    return ids;
}

GuardianStar parse_guardian(std::string_view value, std::string_view path) {
    if (value == "none") return GuardianStar::None;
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
    fail("manifest_field_invalid", std::string(path) + " has unknown guardian star '" + std::string(value) + "'");
}

CardDefinition parse_card(
    const JsonValue& value,
    std::string_view pack_id,
    bool declares_retail_overrides,
    std::string path) {
    const auto& object = require_object(value, path);
    validate_fields(
        object,
        path,
        {"schema_version", "id", "name", "description", "kind", "attack", "defense", "level", "attribute", "monster_type", "guardian_stars", "tags", "artwork"},
        {"id", "name", "kind", "attack", "defense", "guardian_stars"});
    CardDefinition card;
    card.schema_version = read_schema_version(object, path, false);
    card.id = require_string(required_field(object, "id", path), path + ".id");
    validate_owned_definition(pack_id, declares_retail_overrides, card.id, path + ".id");
    card.name = require_string(required_field(object, "name", path), path + ".name");
    if (card.name.empty()) fail("manifest_field_invalid", path + ".name must not be empty");
    if (const auto* description = optional_field(object, "description")) {
        card.description = require_string(*description, path + ".description");
    }
    const auto& kind = require_string(required_field(object, "kind", path), path + ".kind");
    if (kind == "monster") {
        card.kind = CardKind::Monster;
    } else if (kind == "spell") {
        card.kind = CardKind::Spell;
    } else if (kind == "trap") {
        card.kind = CardKind::Trap;
    } else if (kind == "ritual") {
        card.kind = CardKind::Ritual;
    } else if (kind == "equip" || kind == "terrain") {
        card.kind = CardKind::Spell;
        card.tags.push_back("manifest-kind:" + kind);
    } else {
        fail("manifest_field_invalid", path + ".kind has unsupported value '" + kind + "'");
    }
    card.attack = read_nonnegative_int32(required_field(object, "attack", path), path + ".attack");
    card.defense = read_nonnegative_int32(required_field(object, "defense", path), path + ".defense");
    const auto& guardians = require_array(required_field(object, "guardian_stars", path), path + ".guardian_stars");
    if (guardians.size() != 2U) fail("manifest_field_invalid", path + ".guardian_stars must contain exactly two entries");
    card.guardian_primary = parse_guardian(require_string(guardians[0], path + ".guardian_stars[0]"), path + ".guardian_stars[0]");
    card.guardian_secondary = parse_guardian(require_string(guardians[1], path + ".guardian_stars[1]"), path + ".guardian_stars[1]");
    if (const auto* tags = optional_field(object, "tags")) {
        auto explicit_tags = read_string_array(*tags, path + ".tags");
        card.tags.insert(card.tags.end(), explicit_tags.begin(), explicit_tags.end());
    }
    if (const auto* level = optional_field(object, "level")) {
        card.tags.push_back("level:" + std::to_string(read_nonnegative_uint32(*level, path + ".level")));
    }
    if (const auto* attribute = optional_field(object, "attribute")) {
        card.tags.push_back("attribute:" + require_string(*attribute, path + ".attribute"));
    }
    if (const auto* monster_type = optional_field(object, "monster_type")) {
        card.tags.push_back("monster_type:" + require_string(*monster_type, path + ".monster_type"));
    }
    if (const auto* artwork = optional_field(object, "artwork")) {
        if (!std::holds_alternative<std::nullptr_t>(artwork->storage) &&
            !std::holds_alternative<std::string>(artwork->storage)) {
            fail("manifest_field_invalid", path + ".artwork must be a string or null");
        }
    }
    return card;
}

DuelistDefinition parse_duelist(
    const JsonValue& value,
    std::string_view pack_id,
    bool declares_retail_overrides,
    std::string path) {
    const auto& object = require_object(value, path);
    validate_fields(object, path, {"schema_version", "id", "name", "deck", "ai_level"}, {"id", "name", "deck", "ai_level"});
    DuelistDefinition duelist;
    duelist.schema_version = read_schema_version(object, path, false);
    duelist.id = require_string(required_field(object, "id", path), path + ".id");
    validate_owned_definition(pack_id, declares_retail_overrides, duelist.id, path + ".id");
    duelist.name = require_string(required_field(object, "name", path), path + ".name");
    duelist.deck = read_id_array(required_field(object, "deck", path), path + ".deck");
    duelist.ai_level = read_nonnegative_uint32(required_field(object, "ai_level", path), path + ".ai_level");
    return duelist;
}

FusionRule parse_fusion(
    const JsonValue& value,
    std::string_view pack_id,
    bool declares_retail_overrides,
    std::string path) {
    const auto& object = require_object(value, path);
    validate_fields(
        object,
        path,
        {"schema_version", "id", "left_card_id", "right_card_id", "result_card_id"},
        {"id", "left_card_id", "right_card_id", "result_card_id"});
    FusionRule fusion;
    fusion.schema_version = read_schema_version(object, path, false);
    fusion.id = require_string(required_field(object, "id", path), path + ".id");
    validate_owned_definition(pack_id, declares_retail_overrides, fusion.id, path + ".id");
    fusion.left_card_id = require_string(required_field(object, "left_card_id", path), path + ".left_card_id");
    fusion.right_card_id = require_string(required_field(object, "right_card_id", path), path + ".right_card_id");
    fusion.result_card_id = require_string(required_field(object, "result_card_id", path), path + ".result_card_id");
    validate_definition_reference(fusion.left_card_id, path + ".left_card_id");
    validate_definition_reference(fusion.right_card_id, path + ".right_card_id");
    validate_definition_reference(fusion.result_card_id, path + ".result_card_id");
    return fusion;
}

RulesetDefinition parse_ruleset(
    const JsonValue& value,
    std::string_view pack_id,
    bool declares_retail_overrides,
    std::string path) {
    const auto& object = require_object(value, path);
    validate_fields(
        object,
        path,
        {"schema_version", "id", "name", "starting_life_points", "deck_size", "opening_hand_size", "draw_to_hand_size", "field_slots", "guardian_bonus", "implemented_mechanics", "unimplemented_retail_mechanics"},
        {"id", "name"});
    RulesetDefinition ruleset;
    ruleset.schema_version = read_schema_version(object, path, false);
    ruleset.id = require_string(required_field(object, "id", path), path + ".id");
    validate_owned_definition(pack_id, declares_retail_overrides, ruleset.id, path + ".id");
    ruleset.name = require_string(required_field(object, "name", path), path + ".name");
    if (const auto* field = optional_field(object, "starting_life_points")) ruleset.starting_life_points = read_nonnegative_int32(*field, path + ".starting_life_points", true);
    if (const auto* field = optional_field(object, "deck_size")) ruleset.deck_size = read_size(*field, path + ".deck_size", true);
    if (const auto* field = optional_field(object, "opening_hand_size")) ruleset.opening_hand_size = read_size(*field, path + ".opening_hand_size", false);
    if (const auto* field = optional_field(object, "draw_to_hand_size")) ruleset.draw_to_hand_size = read_size(*field, path + ".draw_to_hand_size", false);
    if (const auto* field = optional_field(object, "field_slots")) ruleset.field_slots = read_size(*field, path + ".field_slots", true);
    if (const auto* field = optional_field(object, "guardian_bonus")) ruleset.guardian_bonus = read_nonnegative_int32(*field, path + ".guardian_bonus");
    if (const auto* field = optional_field(object, "implemented_mechanics")) ruleset.implemented_mechanics = read_string_array(*field, path + ".implemented_mechanics");
    if (const auto* field = optional_field(object, "unimplemented_retail_mechanics")) ruleset.unimplemented_retail_mechanics = read_string_array(*field, path + ".unimplemented_retail_mechanics");
    return ruleset;
}

ModeDefinition parse_mode(
    const JsonValue& value,
    std::string_view pack_id,
    bool declares_retail_overrides,
    std::string path) {
    const auto& object = require_object(value, path);
    validate_fields(
        object,
        path,
        {"schema_version", "id", "name", "ruleset_id", "encounter_ids", "draft_pool", "reward_pool", "draft_pack_count", "draft_pack_size", "draft_picks_per_pack", "reward_choice_count"},
        {"id", "name", "ruleset_id"});
    ModeDefinition mode;
    mode.schema_version = read_schema_version(object, path, false);
    mode.id = require_string(required_field(object, "id", path), path + ".id");
    validate_owned_definition(pack_id, declares_retail_overrides, mode.id, path + ".id");
    mode.name = require_string(required_field(object, "name", path), path + ".name");
    mode.ruleset_id = require_string(required_field(object, "ruleset_id", path), path + ".ruleset_id");
    validate_definition_reference(mode.ruleset_id, path + ".ruleset_id");
    if (const auto* field = optional_field(object, "encounter_ids")) mode.encounter_ids = read_id_array(*field, path + ".encounter_ids");
    if (const auto* field = optional_field(object, "draft_pool")) mode.draft_pool = read_id_array(*field, path + ".draft_pool");
    if (const auto* field = optional_field(object, "reward_pool")) mode.reward_pool = read_id_array(*field, path + ".reward_pool");
    if (const auto* field = optional_field(object, "draft_pack_count")) mode.draft_pack_count = read_size(*field, path + ".draft_pack_count", true);
    if (const auto* field = optional_field(object, "draft_pack_size")) mode.draft_pack_size = read_size(*field, path + ".draft_pack_size", true);
    if (const auto* field = optional_field(object, "draft_picks_per_pack")) mode.draft_picks_per_pack = read_size(*field, path + ".draft_picks_per_pack", true);
    if (const auto* field = optional_field(object, "reward_choice_count")) mode.reward_choice_count = read_size(*field, path + ".reward_choice_count", true);
    return mode;
}

std::string outer_hash(const JsonValue& root) {
    auto object = require_object(root, "manifest");
    object.erase("content_hash");
    std::string canonical;
    append_canonical_json(canonical, JsonValue(std::move(object)));
    return sha256(canonical);
}

ParsedWorkshopManifest parse_manifest(const JsonValue& root) {
    const auto& object = require_object(root, "manifest");
    validate_fields(
        object,
        "manifest",
        {"schema_version", "id", "version", "content_hash", "dependencies", "declares_retail_overrides", "cards", "duelists", "fusions", "rulesets", "modes", "asset_licenses"},
        {"schema_version", "id", "version", "content_hash", "dependencies", "declares_retail_overrides", "cards", "duelists", "fusions", "rulesets", "modes", "asset_licenses"});

    ParsedWorkshopManifest parsed;
    parsed.pack.schema_version = read_schema_version(object, "manifest", true);
    parsed.pack.id = require_string(required_field(object, "id", "manifest"), "manifest.id");
    if (!valid_pack_id(parsed.pack.id)) fail("invalid_id", "Manifest pack id '" + parsed.pack.id + "' is invalid");
    parsed.pack.version = require_string(required_field(object, "version", "manifest"), "manifest.version");
    if (!valid_version(parsed.pack.version)) fail("invalid_version", "Manifest version must use MAJOR.MINOR.PATCH digits");
    const auto& expected_hash = require_string(required_field(object, "content_hash", "manifest"), "manifest.content_hash");
    if (!valid_sha256(expected_hash)) fail("manifest_field_invalid", "manifest.content_hash must be 64 lowercase hexadecimal characters");
    parsed.outer_sha256 = outer_hash(root);
    if (expected_hash != parsed.outer_sha256) {
        fail("manifest_hash_mismatch", "Manifest content_hash does not match its canonical JSON SHA-256");
    }
    parsed.pack.source_manifest_hash = parsed.outer_sha256;
    parsed.pack.retail_base = parsed.pack.id.starts_with("retail:");
    parsed.pack.declares_retail_overrides = require_boolean(
        required_field(object, "declares_retail_overrides", "manifest"),
        "manifest.declares_retail_overrides");

    const auto& dependencies = require_array(required_field(object, "dependencies", "manifest"), "manifest.dependencies");
    std::set<std::string, std::less<>> dependency_ids;
    parsed.dependencies.reserve(dependencies.size());
    for (std::size_t index = 0U; index < dependencies.size(); ++index) {
        const auto path = "manifest.dependencies[" + std::to_string(index) + "]";
        const auto& dependency = require_object(dependencies[index], path);
        validate_fields(dependency, path, {"id", "version", "hash"}, {"id", "version", "hash"});
        WorkshopManifestDependency translated;
        translated.id = require_string(required_field(dependency, "id", path), path + ".id");
        translated.version = require_string(required_field(dependency, "version", path), path + ".version");
        translated.outer_sha256 = require_string(required_field(dependency, "hash", path), path + ".hash");
        if (!valid_pack_id(translated.id)) fail("invalid_id", path + ".id has invalid pack id '" + translated.id + "'");
        if (!valid_version(translated.version)) fail("invalid_version", path + ".version must use MAJOR.MINOR.PATCH digits");
        if (!valid_sha256(translated.outer_sha256)) fail("manifest_field_invalid", path + ".hash must be 64 lowercase hexadecimal characters");
        if (!dependency_ids.insert(translated.id).second) fail("duplicate_dependency", "Manifest repeats dependency '" + translated.id + "'");
        parsed.dependencies.push_back(std::move(translated));
    }

    const auto parse_definitions = [&](std::string_view key, auto parser, auto& destination) {
        const auto& array = require_array(required_field(object, key, "manifest"), "manifest." + std::string(key));
        destination.reserve(array.size());
        for (std::size_t index = 0U; index < array.size(); ++index) {
            destination.push_back(parser(
                array[index],
                parsed.pack.id,
                parsed.pack.declares_retail_overrides,
                "manifest." + std::string(key) + "[" + std::to_string(index) + "]"));
        }
    };
    parse_definitions("cards", parse_card, parsed.pack.cards);
    parse_definitions("duelists", parse_duelist, parsed.pack.duelists);
    parse_definitions("fusions", parse_fusion, parsed.pack.fusions);
    parse_definitions("rulesets", parse_ruleset, parsed.pack.rulesets);
    parse_definitions("modes", parse_mode, parsed.pack.modes);

    const auto& licenses = require_array(required_field(object, "asset_licenses", "manifest"), "manifest.asset_licenses");
    for (std::size_t index = 0U; index < licenses.size(); ++index) {
        const auto path = "manifest.asset_licenses[" + std::to_string(index) + "]";
        const auto& license = require_object(licenses[index], path);
        validate_fields(
            license,
            path,
            {"path", "license", "author", "sha256"},
            {"path", "license", "author", "sha256"});
        static_cast<void>(require_string(required_field(license, "path", path), path + ".path"));
        static_cast<void>(require_string(required_field(license, "license", path), path + ".license"));
        static_cast<void>(require_string(required_field(license, "author", path), path + ".author"));
        const auto& asset_hash = require_string(required_field(license, "sha256", path), path + ".sha256");
        if (!valid_sha256(asset_hash)) {
            fail("manifest_field_invalid", path + ".sha256 must be 64 lowercase hexadecimal characters");
        }
    }
    return parsed;
}

template <typename T>
Result<T> failure_result(const ManifestFailure& error) {
    Result<T> result;
    result.errors.push_back({error.code, error.message});
    return result;
}

}  // namespace

Result<std::string> compute_workshop_manifest_hash(std::string_view json) {
    try {
        const auto root = JsonParser(json).parse_document();
        Result<std::string> result;
        result.value = outer_hash(root);
        return result;
    } catch (const ManifestFailure& error) {
        return failure_result<std::string>(error);
    }
}

Result<ParsedWorkshopManifest> parse_workshop_manifest_json(std::string_view json) {
    try {
        const auto root = JsonParser(json).parse_document();
        Result<ParsedWorkshopManifest> result;
        result.value = parse_manifest(root);
        return result;
    } catch (const ManifestFailure& error) {
        return failure_result<ParsedWorkshopManifest>(error);
    }
}

Result<ContentRegistry> load_workshop_manifests(
    const std::vector<std::string>& manifest_jsons,
    const LoadOptions& options) {
    Result<ContentRegistry> result;
    std::vector<ParsedWorkshopManifest> manifests;
    manifests.reserve(manifest_jsons.size());
    for (std::size_t index = 0U; index < manifest_jsons.size(); ++index) {
        auto parsed = parse_workshop_manifest_json(manifest_jsons[index]);
        if (!parsed) {
            for (auto error : parsed.errors) {
                error.message = "Manifest input " + std::to_string(index) + ": " + error.message;
                result.errors.push_back(std::move(error));
            }
        } else {
            manifests.push_back(std::move(*parsed.value));
        }
    }
    if (!result.errors.empty()) return result;

    std::map<std::string, std::size_t, std::less<>> indexes;
    for (std::size_t index = 0U; index < manifests.size(); ++index) {
        if (!indexes.emplace(manifests[index].pack.id, index).second) {
            result.errors.push_back({"duplicate_pack", "Workshop pack id '" + manifests[index].pack.id + "' is repeated"});
        }
    }
    if (!result.errors.empty()) return result;

    for (const auto& manifest : manifests) {
        for (const auto& dependency : manifest.dependencies) {
            const auto found = indexes.find(dependency.id);
            if (found == indexes.end()) {
                result.errors.push_back({
                    "missing_dependency",
                    "Pack '" + manifest.pack.id + "' requires missing pack '" + dependency.id + "'"});
                continue;
            }
            const auto& actual = manifests[found->second];
            if (dependency.version != actual.pack.version) {
                result.errors.push_back({
                    "dependency_version_mismatch",
                    "Dependency '" + dependency.id + "' has the wrong version for pack '" + manifest.pack.id + "'"});
            }
            if (dependency.outer_sha256 != actual.outer_sha256) {
                result.errors.push_back({
                    "dependency_hash_mismatch",
                    "Dependency '" + dependency.id + "' has the wrong manifest SHA-256 for pack '" + manifest.pack.id + "'"});
            }
        }
    }
    if (!result.errors.empty()) return result;

    std::vector<std::uint8_t> colors(manifests.size(), 0U);
    std::vector<std::size_t> order;
    const auto visit = [&](auto&& self, std::size_t index) -> void {
        if (colors[index] == 2U) return;
        if (colors[index] == 1U) {
            result.errors.push_back({"dependency_cycle", "Dependency cycle includes pack '" + manifests[index].pack.id + "'"});
            return;
        }
        colors[index] = 1U;
        auto dependencies = manifests[index].dependencies;
        std::sort(dependencies.begin(), dependencies.end(), [](const auto& left, const auto& right) {
            return left.id < right.id;
        });
        for (const auto& dependency : dependencies) self(self, indexes.at(dependency.id));
        colors[index] = 2U;
        order.push_back(index);
    };
    std::vector<std::size_t> roots(manifests.size());
    for (std::size_t index = 0U; index < roots.size(); ++index) roots[index] = index;
    std::sort(roots.begin(), roots.end(), [&](std::size_t left, std::size_t right) {
        return manifests[left].pack.id < manifests[right].pack.id;
    });
    for (const auto root : roots) visit(visit, root);
    if (!result.errors.empty()) return result;

    for (const auto index : order) {
        auto& manifest = manifests[index];
        manifest.pack.dependencies.clear();
        manifest.pack.dependencies.reserve(manifest.dependencies.size());
        for (const auto& dependency : manifest.dependencies) {
            const auto& resolved = manifests[indexes.at(dependency.id)].pack;
            manifest.pack.dependencies.push_back({dependency.id, dependency.version, resolved.content_hash});
        }
        manifest.pack.content_hash = compute_pack_hash(manifest.pack);
    }

    std::vector<ContentPack> packs;
    packs.reserve(manifests.size());
    for (auto& manifest : manifests) packs.push_back(std::move(manifest.pack));
    return load_content(std::move(packs), options);
}

}  // namespace fmcore
