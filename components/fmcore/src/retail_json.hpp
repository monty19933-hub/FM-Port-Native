#pragma once

#include "fmcore/fmcore.hpp"

#include <string>
#include <string_view>
#include <vector>

namespace fmcore::detail {

struct ParsedRetailData {
    std::string profile;
    std::string source_bin_sha256;
    std::string payload_sha256;
    bool normalized = false;
    std::vector<RetailCardInfo> cards;
    std::vector<RetailDuelistInfo> opponents;
    std::vector<FusionRule> fusions;
};

[[nodiscard]] Result<ParsedRetailData> parse_normalized_retail_json(std::string_view json);
[[nodiscard]] Result<ParsedRetailData> parse_legacy_retail_json(
    std::string_view summary_json,
    std::string_view cards_json,
    std::string_view duelists_json,
    std::string_view fusions_json);

}  // namespace fmcore::detail
