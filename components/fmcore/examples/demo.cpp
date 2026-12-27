#include "fmcore/fmcore.hpp"

#include <iostream>
#include <vector>

int main() {
    auto loaded = fmcore::load_content({fmcore::make_original_sample_pack()});
    if (!loaded) {
        for (const auto& error : loaded.errors) {
            std::cerr << error.code << ": " << error.message << '\n';
        }
        return 1;
    }

    auto draft = fmcore::create_draft_gauntlet(
        *loaded.value,
        "mod:fmcore-sample:draft-gauntlet",
        0x55555555U);
    if (!draft) {
        std::cerr << draft.errors.front().message << '\n';
        return 1;
    }

    while (draft.value->stage == fmcore::DraftStage::Drafting) {
        const auto status = fmcore::choose_draft_cards(*loaded.value, *draft.value, {0, 1, 2, 3});
        if (!status) {
            std::cerr << status.errors.front().message << '\n';
            return 1;
        }
    }

    const auto match_config = fmcore::draft_match_config(*loaded.value, *draft.value);
    if (!match_config) {
        std::cerr << match_config.errors.front().message << '\n';
        return 1;
    }
    const auto match = fmcore::create_match(*loaded.value, *match_config.value);
    if (!match) {
        std::cerr << match.errors.front().message << '\n';
        return 1;
    }

    std::cout << "Drafted " << draft.value->deck.size() << " cards. Initial match state: "
              << match.value->state_hash() << '\n';
    return 0;
}
