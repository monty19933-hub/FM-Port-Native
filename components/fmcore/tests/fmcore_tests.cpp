#include "fmcore/fmcore.hpp"

#include <algorithm>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <string>
#include <vector>

namespace {

int failures = 0;

void check(bool condition, const char* expression, const char* file, int line) {
    if (condition) return;
    ++failures;
    std::cerr << file << ':' << line << ": CHECK failed: " << expression << '\n';
}

#define CHECK(expression) check(static_cast<bool>(expression), #expression, __FILE__, __LINE__)

bool has_error(const std::vector<fmcore::Error>& errors, std::string_view code) {
    return std::any_of(errors.begin(), errors.end(), [&](const auto& error) { return error.code == code; });
}

fmcore::CardDefinition make_card(
    std::string id,
    std::string name,
    int attack,
    fmcore::GuardianStar guardian) {
    fmcore::CardDefinition card;
    card.id = std::move(id);
    card.name = std::move(name);
    card.attack = attack;
    card.defense = attack;
    card.guardian_primary = guardian;
    return card;
}

std::string sign_manifest(std::string manifest) {
    const auto hash = fmcore::compute_workshop_manifest_hash(manifest);
    CHECK(hash);
    if (!hash) return manifest;
    constexpr std::string_view placeholder = "\"content_hash\":\"\"";
    const auto position = manifest.find(placeholder);
    CHECK(position != std::string::npos);
    if (position == std::string::npos) return manifest;
    manifest.replace(
        position,
        placeholder.size(),
        "\"content_hash\":\"" + *hash.value + "\"");
    return manifest;
}

std::string workshop_card(std::string_view id, std::string_view name = "Asterion Wayfinder") {
    return "{\"id\":\"" + std::string(id) + "\",\"name\":\"" + std::string(name) +
        "\",\"kind\":\"monster\",\"attack\":1450,\"defense\":1200,\"level\":4,"
        "\"attribute\":\"starlight\",\"monster_type\":\"navigator\","
        "\"guardian_stars\":[\"sun\",\"moon\"],\"artwork\":null}";
}

std::string minimal_manifest(
    std::string_view pack_id,
    std::string_view card_id,
    std::string dependencies = "[]",
    std::string cards = {},
    std::string asset_licenses = "[]") {
    if (cards.empty()) cards = "[" + workshop_card(card_id) + "]";
    return sign_manifest(
        "{\"schema_version\":1,\"id\":\"" + std::string(pack_id) +
        "\",\"version\":\"1.0.0\",\"content_hash\":\"\",\"dependencies\":" + dependencies +
        ",\"declares_retail_overrides\":false,\"cards\":" + cards +
        ",\"duelists\":[],\"fusions\":[],\"rulesets\":[],\"modes\":[],\"asset_licenses\":" +
        asset_licenses + "}" );
}

void test_namespaced_ids_and_rng() {
    CHECK(fmcore::is_namespaced_id("retail:0001"));
    CHECK(fmcore::is_namespaced_id("mod:my-pack:card-723"));
    CHECK(!fmcore::is_namespaced_id("0001"));
    CHECK(!fmcore::is_namespaced_id("mod::card"));
    CHECK(!fmcore::is_namespaced_id("mod:bad card"));
    CHECK(fmcore::is_retail_id("retail:0001"));
    CHECK(!fmcore::is_retail_id("mod:retail:0001"));

    fmcore::PsxRng rng;
    const std::vector<std::uint16_t> expected = {27155, 4859, 20868, 23650, 5236, 9770, 13723, 2003};
    for (const auto value : expected) CHECK(rng.rand15() == value);
    CHECK(rng.calls() == expected.size());

    std::vector<int> deck(40);
    for (int i = 0; i < 40; ++i) deck[static_cast<std::size_t>(i)] = i;
    fmcore::PsxRng shuffle_rng;
    shuffle_rng.shuffle_fm_40(deck);
    const std::vector<int> expected_deck = {
        6, 1, 7, 10, 34, 16, 31, 2, 21, 32, 11, 17, 4, 18, 8, 28, 0, 23, 36, 15,
        26, 9, 27, 30, 29, 14, 25, 3, 37, 20, 35, 22, 39, 38, 19, 24, 13, 12, 5, 33
    };
    CHECK(deck == expected_deck);
    CHECK(shuffle_rng.calls() == 320);
    CHECK(shuffle_rng.state() == 0x09de8615U);
}

void test_content_dependencies_conflicts_and_overrides() {
    fmcore::ContentPack retail;
    retail.id = "retail:test-base";
    retail.version = "1";
    retail.retail_base = true;
    retail.cards.push_back(make_card("retail:0001", "Retail Placeholder", 1000, fmcore::GuardianStar::Sun));
    retail.content_hash = fmcore::compute_pack_hash(retail);

    fmcore::ContentPack addon;
    addon.id = "mod:test-addon";
    addon.version = "1";
    addon.dependencies.push_back({retail.id, retail.version, retail.content_hash});
    addon.cards.push_back(make_card("mod:test-addon:new-card", "New Card", 1100, fmcore::GuardianStar::Moon));
    addon.content_hash = fmcore::compute_pack_hash(addon);

    const auto loaded_reverse = fmcore::load_content({addon, retail});
    const auto loaded_forward = fmcore::load_content({retail, addon});
    CHECK(loaded_reverse);
    CHECK(loaded_forward);
    if (loaded_reverse) {
        CHECK(loaded_reverse.value->pack_locks().size() == 2);
        CHECK(loaded_reverse.value->pack_locks()[0].id == retail.id);
        CHECK(loaded_reverse.value->pack_locks()[1].id == addon.id);
        CHECK(loaded_reverse.value->card("mod:test-addon:new-card") != nullptr);
    }
    if (loaded_reverse && loaded_forward) {
        CHECK(loaded_reverse.value->pack_locks() == loaded_forward.value->pack_locks());
        CHECK(loaded_reverse.value->content_hash() == loaded_forward.value->content_hash());
    }

    auto missing_dependency = addon;
    missing_dependency.dependencies[0].id = "retail:missing";
    missing_dependency.content_hash = fmcore::compute_pack_hash(missing_dependency);
    const auto missing = fmcore::load_content({missing_dependency});
    CHECK(!missing);
    CHECK(has_error(missing.errors, "missing_dependency"));

    auto duplicate = addon;
    duplicate.dependencies.clear();
    duplicate.cards.push_back(duplicate.cards.front());
    duplicate.content_hash = fmcore::compute_pack_hash(duplicate);
    const auto duplicate_result = fmcore::load_content({duplicate});
    CHECK(!duplicate_result);
    CHECK(has_error(duplicate_result.errors, "duplicate_id"));

    auto cross_kind = addon;
    cross_kind.dependencies.clear();
    fmcore::RulesetDefinition colliding_rules;
    colliding_rules.id = cross_kind.cards.front().id;
    colliding_rules.name = "Colliding rules";
    cross_kind.rulesets.push_back(colliding_rules);
    cross_kind.content_hash = fmcore::compute_pack_hash(cross_kind);
    const auto cross_kind_result = fmcore::load_content({cross_kind});
    CHECK(!cross_kind_result);
    CHECK(has_error(cross_kind_result.errors, "duplicate_id"));

    fmcore::ContentPack override_pack;
    override_pack.id = "mod:test-override";
    override_pack.version = "1";
    override_pack.dependencies.push_back({retail.id, retail.version, retail.content_hash});
    override_pack.cards.push_back(make_card("retail:0001", "Opt-in Override", 1200, fmcore::GuardianStar::Moon));
    override_pack.declares_retail_overrides = true;
    override_pack.content_hash = fmcore::compute_pack_hash(override_pack);

    const auto disabled = fmcore::load_content({retail, override_pack});
    CHECK(!disabled);
    CHECK(has_error(disabled.errors, "retail_override_disabled"));

    const auto enabled = fmcore::load_content({retail, override_pack}, {.allow_retail_overrides = true});
    CHECK(enabled);
    if (enabled) CHECK(enabled.value->card("retail:0001")->name == "Opt-in Override");

    auto undeclared = override_pack;
    undeclared.declares_retail_overrides = false;
    undeclared.content_hash = fmcore::compute_pack_hash(undeclared);
    const auto undeclared_result = fmcore::load_content({retail, undeclared}, {.allow_retail_overrides = true});
    CHECK(!undeclared_result);
    CHECK(has_error(undeclared_result.errors, "undeclared_retail_override"));
}

void test_workshop_manifest_adapter() {
    const auto known_hash = fmcore::compute_workshop_manifest_hash(
        "{\"content_hash\":\"ignored\",\"b\":2,\"a\":1}");
    CHECK(known_hash);
    if (known_hash) {
        CHECK(*known_hash.value == "43258cff783fe7036d8a43033f830adfc60ec037382473548ac742b888292777");
    }

    const auto sample = minimal_manifest(
        "mod:fmport.sample",
        "mod:fmport.sample:asterion-wayfinder");
    const auto parsed = fmcore::parse_workshop_manifest_json(sample);
    CHECK(parsed);
    if (parsed) {
        CHECK(parsed.value->pack.id == "mod:fmport.sample");
        CHECK(parsed.value->pack.cards.size() == 1);
        CHECK(parsed.value->outer_sha256.size() == 64);
        CHECK(parsed.value->pack.source_manifest_hash == parsed.value->outer_sha256);
        const auto& card = parsed.value->pack.cards.front();
        CHECK(card.id == "mod:fmport.sample:asterion-wayfinder");
        CHECK(card.guardian_primary == fmcore::GuardianStar::Sun);
        CHECK(card.guardian_secondary == fmcore::GuardianStar::Moon);
        CHECK(std::find(card.tags.begin(), card.tags.end(), "level:4") != card.tags.end());
        CHECK(std::find(card.tags.begin(), card.tags.end(), "attribute:starlight") != card.tags.end());
        CHECK(std::find(card.tags.begin(), card.tags.end(), "monster_type:navigator") != card.tags.end());
    }
    const auto loaded_sample = fmcore::load_workshop_manifests({sample});
    CHECK(loaded_sample);
    if (loaded_sample) {
        CHECK(loaded_sample.value->pack_locks().size() == 1);
        CHECK(loaded_sample.value->pack_locks().front().content_hash.starts_with("fnv1a64:"));
        CHECK(loaded_sample.value->card("mod:fmport.sample:asterion-wayfinder") != nullptr);
    }

    auto tampered = sample;
    const auto attack = tampered.find("\"attack\":1450");
    CHECK(attack != std::string::npos);
    if (attack != std::string::npos) tampered.replace(attack, 13U, "\"attack\":1451");
    const auto rejected_tamper = fmcore::parse_workshop_manifest_json(tampered);
    CHECK(!rejected_tamper);
    CHECK(has_error(rejected_tamper.errors, "manifest_hash_mismatch"));

    const auto duplicate_card = workshop_card("mod:duplicate:card");
    const auto duplicate = minimal_manifest(
        "mod:duplicate",
        "mod:duplicate:card",
        "[]",
        "[" + duplicate_card + "," + duplicate_card + "]");
    const auto rejected_duplicate = fmcore::load_workshop_manifests({duplicate});
    CHECK(!rejected_duplicate);
    CHECK(has_error(rejected_duplicate.errors, "duplicate_id"));

    const auto invalid_id = minimal_manifest("mod:invalid", "mod:invalid:Uppercase");
    const auto rejected_id = fmcore::parse_workshop_manifest_json(invalid_id);
    CHECK(!rejected_id);
    CHECK(has_error(rejected_id.errors, "invalid_id"));

    const auto asset_license_a =
        "[{\"path\":\"art/asterion.png\",\"license\":\"CC0-1.0\",\"author\":\"Fixture Author\","
        "\"sha256\":\"" + std::string(64U, '1') + "\"}]";
    const auto asset_license_b =
        "[{\"path\":\"art/asterion.png\",\"license\":\"CC0-1.0\",\"author\":\"Fixture Author\","
        "\"sha256\":\"" + std::string(64U, '2') + "\"}]";
    const auto asset_pack_a = minimal_manifest(
        "mod:assets",
        "mod:assets:asterion-wayfinder",
        "[]",
        {},
        asset_license_a);
    const auto asset_pack_b = minimal_manifest(
        "mod:assets",
        "mod:assets:asterion-wayfinder",
        "[]",
        {},
        asset_license_b);
    const auto parsed_asset = fmcore::parse_workshop_manifest_json(asset_pack_a);
    CHECK(parsed_asset);
    const auto loaded_asset_a = fmcore::load_workshop_manifests({asset_pack_a});
    const auto loaded_asset_b = fmcore::load_workshop_manifests({asset_pack_b});
    CHECK(loaded_asset_a);
    CHECK(loaded_asset_b);
    if (loaded_asset_a && loaded_asset_b) {
        CHECK(loaded_asset_a.value->pack_locks().front().content_hash !=
            loaded_asset_b.value->pack_locks().front().content_hash);
    }

    const auto missing_asset_hash = minimal_manifest(
        "mod:missing-asset-hash",
        "mod:missing-asset-hash:card",
        "[]",
        {},
        "[{\"path\":\"art/card.png\",\"license\":\"CC0-1.0\",\"author\":\"Fixture Author\"}]");
    const auto rejected_missing_asset_hash = fmcore::parse_workshop_manifest_json(missing_asset_hash);
    CHECK(!rejected_missing_asset_hash);
    CHECK(has_error(rejected_missing_asset_hash.errors, "manifest_field_invalid"));

    const auto invalid_asset_hash = minimal_manifest(
        "mod:invalid-asset-hash",
        "mod:invalid-asset-hash:card",
        "[]",
        {},
        "[{\"path\":\"art/card.png\",\"license\":\"CC0-1.0\",\"author\":\"Fixture Author\","
        "\"sha256\":\"" + std::string(64U, 'A') + "\"}]");
    const auto rejected_invalid_asset_hash = fmcore::parse_workshop_manifest_json(invalid_asset_hash);
    CHECK(!rejected_invalid_asset_hash);
    CHECK(has_error(rejected_invalid_asset_hash.errors, "manifest_field_invalid"));

    const auto complete = sign_manifest(
        "{\"schema_version\":1,\"id\":\"mod:fixture\",\"version\":\"1.2.3\",\"content_hash\":\"\","
        "\"dependencies\":[],\"declares_retail_overrides\":false,\"cards\":["
        "{\"id\":\"mod:fixture:c1\",\"name\":\"One\",\"kind\":\"monster\",\"attack\":1000,\"defense\":1000,\"guardian_stars\":[\"sol\",\"luna\"]},"
        "{\"id\":\"mod:fixture:c2\",\"name\":\"Two\",\"kind\":\"spell\",\"attack\":0,\"defense\":0,\"guardian_stars\":[\"none\",\"none\"]},"
        "{\"id\":\"mod:fixture:c3\",\"name\":\"Three\",\"kind\":\"trap\",\"attack\":0,\"defense\":0,\"guardian_stars\":[\"none\",\"none\"]},"
        "{\"id\":\"mod:fixture:c4\",\"name\":\"Four\",\"kind\":\"ritual\",\"attack\":0,\"defense\":0,\"guardian_stars\":[\"none\",\"none\"]},"
        "{\"id\":\"mod:fixture:c5\",\"name\":\"Five\",\"kind\":\"equip\",\"attack\":0,\"defense\":0,\"guardian_stars\":[\"none\",\"none\"]}],"
        "\"duelists\":[{\"id\":\"mod:fixture:duelist\",\"name\":\"Fixture Duelist\",\"deck\":[\"mod:fixture:c1\",\"mod:fixture:c2\",\"mod:fixture:c3\",\"mod:fixture:c4\"],\"ai_level\":2}],"
        "\"fusions\":[{\"id\":\"mod:fixture:fusion\",\"left_card_id\":\"mod:fixture:c1\",\"right_card_id\":\"mod:fixture:c2\",\"result_card_id\":\"mod:fixture:c5\"}],"
        "\"rulesets\":[{\"id\":\"mod:fixture:rules\",\"name\":\"Fixture Rules\",\"starting_life_points\":8000,\"deck_size\":4,\"opening_hand_size\":4,\"draw_to_hand_size\":4,\"field_slots\":5,\"guardian_bonus\":500,\"implemented_mechanics\":[\"guardians\"],\"unimplemented_retail_mechanics\":[]}],"
        "\"modes\":[{\"id\":\"mod:fixture:mode\",\"name\":\"Fixture Mode\",\"ruleset_id\":\"mod:fixture:rules\",\"encounter_ids\":[\"mod:fixture:duelist\"],\"draft_pool\":[\"mod:fixture:c1\",\"mod:fixture:c2\",\"mod:fixture:c3\",\"mod:fixture:c4\",\"mod:fixture:c5\"],\"reward_pool\":[\"mod:fixture:c5\"],\"draft_pack_count\":1,\"draft_pack_size\":5,\"draft_picks_per_pack\":4,\"reward_choice_count\":1}],"
        "\"asset_licenses\":[{\"path\":\"art/c1.png\",\"license\":\"CC0-1.0\",\"author\":\"Fixture Author\",\"sha256\":\"1111111111111111111111111111111111111111111111111111111111111111\"}]}" );
    const auto loaded_complete = fmcore::load_workshop_manifests({complete});
    CHECK(loaded_complete);
    if (loaded_complete) {
        CHECK(loaded_complete.value->duelist("mod:fixture:duelist") != nullptr);
        CHECK(loaded_complete.value->fusion("mod:fixture:fusion") != nullptr);
        CHECK(loaded_complete.value->ruleset("mod:fixture:rules") != nullptr);
        CHECK(loaded_complete.value->mode("mod:fixture:mode") != nullptr);
        const auto* equip = loaded_complete.value->card("mod:fixture:c5");
        CHECK(equip != nullptr);
        if (equip != nullptr) {
            CHECK(std::find(equip->tags.begin(), equip->tags.end(), "manifest-kind:equip") != equip->tags.end());
        }
    }

    const auto base = minimal_manifest("mod:base", "mod:base:card");
    const auto parsed_base = fmcore::parse_workshop_manifest_json(base);
    CHECK(parsed_base);
    if (parsed_base) {
        const auto dependencies = "[{\"id\":\"mod:base\",\"version\":\"1.0.0\",\"hash\":\"" +
            parsed_base.value->outer_sha256 + "\"}]";
        const auto addon = minimal_manifest("mod:addon", "mod:addon:card", dependencies);
        const auto loaded_dependencies = fmcore::load_workshop_manifests({addon, base});
        CHECK(loaded_dependencies);
        if (loaded_dependencies) {
            CHECK(loaded_dependencies.value->pack_locks().size() == 2);
            CHECK(loaded_dependencies.value->pack_locks()[0].id == "mod:base");
            CHECK(loaded_dependencies.value->pack_locks()[1].id == "mod:addon");
            CHECK(loaded_dependencies.value->pack_locks()[0].content_hash.starts_with("fnv1a64:"));
            CHECK(loaded_dependencies.value->pack_locks()[1].content_hash.starts_with("fnv1a64:"));
        }
        const auto bad_dependencies =
            "[{\"id\":\"mod:base\",\"version\":\"1.0.0\",\"hash\":\"" + std::string(64U, '0') + "\"}]";
        const auto bad_addon = minimal_manifest("mod:addon", "mod:addon:card", bad_dependencies);
        const auto rejected_dependency = fmcore::load_workshop_manifests({base, bad_addon});
        CHECK(!rejected_dependency);
        CHECK(has_error(rejected_dependency.errors, "dependency_hash_mismatch"));
    }
}

fmcore::ContentRegistry make_battle_registry() {
    fmcore::ContentPack pack;
    pack.id = "mod:battle-test";
    pack.version = "1";
    pack.cards.push_back(make_card("mod:battle-test:sun", "Sun Attacker", 1000, fmcore::GuardianStar::Sun));
    pack.cards.push_back(make_card("mod:battle-test:moon", "Moon Defender", 1200, fmcore::GuardianStar::Moon));
    fmcore::RulesetDefinition rules;
    rules.id = "mod:battle-test:rules";
    rules.name = "Battle Test";
    pack.rulesets.push_back(rules);
    pack.content_hash = fmcore::compute_pack_hash(pack);
    auto loaded = fmcore::load_content({pack});
    CHECK(loaded);
    return std::move(*loaded.value);
}

fmcore::MatchConfig make_battle_config() {
    fmcore::MatchConfig config;
    config.ruleset_id = "mod:battle-test:rules";
    config.seed = 0x55555555U;
    config.starting_decks[0].assign(40, "mod:battle-test:sun");
    config.starting_decks[1].assign(40, "mod:battle-test:moon");
    return config;
}

void test_two_card_fusion() {
    using namespace fmcore;
    ContentPack pack;
    pack.id = "mod:battle-test";
    pack.version = "1";
    auto config = make_battle_config();
    const auto a = config.starting_decks[0][0];
    const auto b = config.starting_decks[1][0];
    const std::string c = "mod:battle-test:result";
    pack.cards = {make_card(a, "A", 500, GuardianStar::Moon), make_card(b, "B", 600, GuardianStar::Sun),
                  make_card(c, "C", 1500, GuardianStar::Mars)};
    pack.cards.back().guardian_secondary = GuardianStar::Venus;
    RulesetDefinition rules;
    rules.id = config.ruleset_id;
    rules.name = "Fusion";
    pack.rulesets.push_back(rules);
    pack.fusions.push_back({kSchemaVersion, "mod:battle-test:recipe", b, a, c});
    auto content = load_content({pack});
    CHECK(content);
    if (!content) return;
    CHECK(content.value->fusion_result(a, b) == content.value->card(c));
    pack.fusions.push_back({kSchemaVersion, "mod:battle-test:duplicate", a, b, c});
    CHECK(!load_content({pack}));
    std::vector<int> order;
    for (int i = 0; i < 40; ++i) order.push_back(i);
    PsxRng(config.seed).shuffle_fm_40(order);
    config.starting_decks[0][static_cast<std::size_t>(order[1])] = b;
    auto match = create_match(*content.value, config);
    CHECK(match);
    if (!match) return;
    auto& game = *match.value;
    auto tape = begin_replay(*content.value, game);
    const auto hash = game.state_hash();
    CHECK(!apply_action(game, {ActionType::Fuse, 0, 0, 0, GuardianStar::Mars}).accepted);
    CHECK(!apply_action(game, {ActionType::Fuse, 0, 0, 1, GuardianStar::Sun}).accepted);
    CHECK(game.state_hash() == hash);
    const Action fuse{ActionType::Fuse, 0, 0, 1, GuardianStar::Venus};
    CHECK(apply_and_record(game, fuse, tape).accepted);
    const auto& player = game.state().players[0];
    CHECK(player.hand.size() == 3);
    CHECK(player.field.size() == 1 && player.field[0].card_id == c && player.field[0].guardian == GuardianStar::Venus);
    CHECK(!apply_action(game, {ActionType::Play, 0, 0, -1, GuardianStar::Moon}).accepted);
    const auto decoded = deserialize_replay(serialize_replay(tape));
    CHECK(decoded && verify_replay(*content.value, *decoded.value).valid);
}

void test_match_guardians_determinism_and_replay() {
    const auto content = make_battle_registry();
    const auto config = make_battle_config();
    auto first = fmcore::create_match(content, config);
    auto second = fmcore::create_match(content, config);
    CHECK(first);
    CHECK(second);
    if (!first || !second) return;
    CHECK(first.value->state_hash() == second.value->state_hash());
    CHECK(first.value->state().rng_calls == 640);

    auto replay = fmcore::begin_replay(content, *first.value);
    const std::vector<fmcore::Action> sequence = {
        {fmcore::ActionType::Play, 0, 0, -1, fmcore::GuardianStar::Sun},
        {fmcore::ActionType::EndTurn, 0, -1, -1, fmcore::GuardianStar::None},
        {fmcore::ActionType::Play, 1, 0, -1, fmcore::GuardianStar::Moon},
        {fmcore::ActionType::EndTurn, 1, -1, -1, fmcore::GuardianStar::None},
        {fmcore::ActionType::Attack, 0, 0, 0, fmcore::GuardianStar::None},
    };
    for (const auto& action : sequence) {
        const auto result = fmcore::apply_and_record(*first.value, action, replay);
        CHECK(result.accepted);
        const auto mirror = fmcore::apply_action(*second.value, action);
        CHECK(mirror.accepted);
        CHECK(result.state_hash == mirror.state_hash);
    }
    CHECK(first.value->state().players[1].life_points == 7700);
    CHECK(first.value->state().players[1].field.empty());
    CHECK(fmcore::guardian_advantage(fmcore::GuardianStar::Sun, fmcore::GuardianStar::Moon));
    CHECK(!fmcore::guardian_advantage(fmcore::GuardianStar::Moon, fmcore::GuardianStar::Sun));

    const auto encoded = fmcore::serialize_replay(replay);
    const auto decoded = fmcore::deserialize_replay(encoded);
    CHECK(decoded);
    if (!decoded) return;
    CHECK(*decoded.value == replay);
    const auto verified = fmcore::verify_replay(content, *decoded.value);
    CHECK(verified.valid);
    CHECK(verified.verified_actions == sequence.size());
    CHECK(verified.final_state == first.value->state());

    auto tampered = *decoded.value;
    tampered.checkpoints.back().state_hash = "fnv1a64:0000000000000000";
    const auto rejected = fmcore::verify_replay(content, tampered);
    CHECK(!rejected.valid);
    CHECK(has_error(rejected.errors, "checkpoint_mismatch"));

    const auto illegal = fmcore::apply_action(*first.value, {fmcore::ActionType::Play, 1, 0, -1, fmcore::GuardianStar::Moon});
    CHECK(!illegal.accepted);
}

void test_original_sample_draft_save_reload_and_pack_locks() {
    const auto sample = fmcore::make_original_sample_pack();
    const auto loaded = fmcore::load_content({sample});
    CHECK(loaded);
    if (!loaded) return;
    const auto& content = *loaded.value;
    constexpr std::string_view mode_id = "mod:fmcore-sample:draft-gauntlet";
    constexpr std::string_view featured = "mod:fmcore-sample:asterion-wayfinder";
    auto created = fmcore::create_draft_gauntlet(content, mode_id, 0x10203040U);
    CHECK(created);
    if (!created) return;
    auto draft = std::move(*created.value);

    while (draft.stage == fmcore::DraftStage::Drafting) {
        CHECK(draft.current_offer.size() == 5);
        const auto featured_it = std::find(draft.current_offer.begin(), draft.current_offer.end(), featured);
        CHECK(featured_it != draft.current_offer.end());
        std::vector<std::size_t> picks;
        picks.push_back(static_cast<std::size_t>(std::distance(draft.current_offer.begin(), featured_it)));
        for (std::size_t i = 0; i < draft.current_offer.size() && picks.size() < 4; ++i) {
            if (std::find(picks.begin(), picks.end(), i) == picks.end()) picks.push_back(i);
        }
        CHECK(fmcore::choose_draft_cards(content, draft, picks));
    }
    CHECK(draft.stage == fmcore::DraftStage::ReadyForEncounter);
    CHECK(draft.deck.size() == 40);
    CHECK(std::count(draft.deck.begin(), draft.deck.end(), featured) == 10);

    auto save = fmcore::save_draft("sample-profile", content, draft);
    const auto save_bytes = fmcore::serialize_save(save);
    const auto decoded_save = fmcore::deserialize_save(save_bytes);
    CHECK(decoded_save);
    if (!decoded_save) return;
    CHECK(*decoded_save.value == save);
    auto resumed = fmcore::resume_draft(content, *decoded_save.value);
    CHECK(resumed);
    if (!resumed) return;
    draft = std::move(*resumed.value);

    bool featured_was_played = false;
    for (std::size_t encounter = 0; encounter < 5; ++encounter) {
        const auto config = fmcore::draft_match_config(content, draft);
        CHECK(config);
        if (!config) return;
        auto match = fmcore::create_match(content, *config.value);
        CHECK(match);
        if (!match) return;

        if (!featured_was_played) {
            const auto& hand = match.value->state().players[0].hand;
            const auto found = std::find(hand.begin(), hand.end(), featured);
            if (found != hand.end()) {
                const auto index = static_cast<std::int32_t>(std::distance(hand.begin(), found));
                const auto played = match.value->apply_action({
                    fmcore::ActionType::Play, 0, index, -1, fmcore::GuardianStar::Sun
                });
                CHECK(played.accepted);
                CHECK(!played.events.empty());
                if (played.accepted) {
                    CHECK(played.events.front().card_id == featured);
                    featured_was_played = true;
                }
            }
        }

        CHECK(fmcore::finish_draft_encounter(content, draft, true));
        if (encounter < 4) {
            CHECK(draft.stage == fmcore::DraftStage::AwaitingReward);
            CHECK(draft.reward_offer.size() == 3);
            CHECK(fmcore::choose_draft_reward(content, draft, 0, draft.deck.size() - 1));
            CHECK(draft.stage == fmcore::DraftStage::ReadyForEncounter);
        }
        const auto checkpoint_save = fmcore::save_draft("sample-profile", content, draft);
        const auto checkpoint_wire = fmcore::serialize_save(checkpoint_save);
        const auto checkpoint_decoded = fmcore::deserialize_save(checkpoint_wire);
        CHECK(checkpoint_decoded);
        if (!checkpoint_decoded) return;
        const auto checkpoint_resumed = fmcore::resume_draft(content, *checkpoint_decoded.value);
        CHECK(checkpoint_resumed);
        if (!checkpoint_resumed) return;
        draft = *checkpoint_resumed.value;
    }
    CHECK(featured_was_played);
    CHECK(draft.stage == fmcore::DraftStage::Complete);
    CHECK(draft.encounter_index == 5);
    CHECK(draft.deck.size() == 40);

    auto changed_sample = sample;
    changed_sample.cards.front().attack += 1;
    changed_sample.content_hash = fmcore::compute_pack_hash(changed_sample);
    const auto changed_content = fmcore::load_content({changed_sample});
    CHECK(changed_content);
    if (changed_content) {
        const auto blocked = fmcore::resume_draft(*changed_content.value, save);
        CHECK(!blocked);
        CHECK(has_error(blocked.errors, "changed_pack"));
    }

    const auto empty_content = fmcore::load_content({});
    CHECK(empty_content);
    if (empty_content) {
        const auto blocked = fmcore::resume_draft(*empty_content.value, save);
        CHECK(!blocked);
        CHECK(has_error(blocked.errors, "missing_pack"));
    }

    CHECK(!fmcore::deserialize_save("not a save"));
    CHECK(!fmcore::deserialize_replay("not a replay"));
}

std::string fixture_retail_id(std::size_t number) {
    std::ostringstream out;
    out << "retail:" << std::setfill('0') << std::setw(4) << number;
    return out.str();
}

void write_test_file(const std::filesystem::path& path, std::string_view bytes) {
    std::filesystem::create_directories(path.parent_path());
    std::ofstream output(path, std::ios::binary | std::ios::trunc);
    CHECK(output.good());
    output << bytes;
    CHECK(output.good());
}

std::string weight_array(std::size_t selected) {
    std::ostringstream out;
    out << '[';
    for (std::size_t index = 0; index < 40U; ++index) {
        if (index != 0U) out << ',';
        out << (index == selected ? 2048 : 0);
    }
    out << ']';
    return out.str();
}

std::filesystem::path make_native_retail_fixture() {
    const auto root = std::filesystem::temp_directory_path() / "fmcore-native-retail-fixture-v1";
    std::error_code ignored;
    std::filesystem::remove_all(root, ignored);
    std::ostringstream json;
    json << "{\"schema\":\"fm.native-content.v1\",\"contract_version\":1,\"cache_version\":1,"
         << "\"profile\":\"test-profile\",\"source\":{\"disc_id\":\"TEST\","
         << "\"bin_sha256\":\"" << std::string(64U, 'a') << "\"},"
         << "\"normalized_payload_sha256\":\"" << std::string(64U, 'b') << "\","
         << "\"content\":{\"cards\":[";
    for (std::size_t index = 1U; index <= 40U; ++index) {
        if (index != 1U) json << ',';
        json << "{\"id\":\"" << fixture_retail_id(index) << "\",\"retail_id\":" << index
             << ",\"name\":\"Fixture Card " << index << "\",\"description\":\"Native fixture\","
             << "\"attack\":" << (index == 40U ? 4000 : static_cast<int>(index * 10U))
             << ",\"defense\":" << (index == 40U ? 4000 : static_cast<int>(index * 10U))
             << ",\"guardian_star_1\":{\"id\":8,\"name\":\"sun\"},"
             << "\"guardian_star_2\":{\"id\":9,\"name\":\"moon\"},"
             << "\"type\":{\"id\":0,\"name\":\"dragon\"},\"level\":4,"
             << "\"attribute\":{\"id\":0,\"name\":\"light\"},\"starchip_cost\":1,"
             << "\"password\":\"00000000\",\"images\":{\"thumbnail\":\"images/thumbnails/"
             << index << ".png\",\"full\":\"images/full/" << index << ".png\"}}";
    }
    const auto opponent_weights = weight_array(0U);
    const auto player_weights = weight_array(39U);
    const auto reward_weights = weight_array(4U);
    json << "],\"duelists\":["
         << "{\"id\":\"retail:duelist:01\",\"retail_id\":1,\"name\":\"Fixture Opponent\","
         << "\"deck_weights\":" << opponent_weights << ",\"drop_pools\":{\"sa_pow\":" << reward_weights
         << ",\"bcd_pow\":" << reward_weights << ",\"sa_tec\":" << reward_weights << "}},"
         << "{\"id\":\"retail:duelist:02\",\"retail_id\":2,\"name\":\"Fixture Player Pool\","
         << "\"deck_weights\":" << player_weights << ",\"drop_pools\":{\"sa_pow\":" << reward_weights
         << ",\"bcd_pow\":" << reward_weights << ",\"sa_tec\":" << reward_weights << "}}"
         << "],\"fusion_rules\":[],\"equipment_rules\":[]}}";
    write_test_file(root / "catalog" / "native_content.json", json.str());
    return root;
}

void test_native_retail_cache_free_duel_lifecycle() {
    const auto fixture = make_native_retail_fixture();
    const auto strict = fmcore::load_retail_cache(fixture.string());
    CHECK(!strict);
    CHECK(has_error(strict.errors, "unsupported_disc"));

    const fmcore::RetailCacheLoadOptions options{
        .require_supported_disc = false,
        .require_exact_retail_counts = false,
    };
    const auto loaded = fmcore::load_retail_cache(fixture.string(), options);
    CHECK(loaded);
    if (!loaded) return;
    const auto& cache = *loaded.value;
    CHECK(cache.used_normalized_contract());
    CHECK(cache.cards().size() == 40U);
    CHECK(cache.opponents().size() == 2U);
    CHECK(cache.payload_sha256() == std::string(64U, 'b'));
    CHECK(cache.card("retail:0040") != nullptr);
    CHECK(cache.opponent("retail:duelist:01") != nullptr);

    const auto first_deck = fmcore::generate_retail_weighted_deck(cache, "retail:duelist:02", 1234U);
    const auto second_deck = fmcore::generate_retail_weighted_deck(cache, "retail:duelist:02", 1234U);
    CHECK(first_deck);
    CHECK(second_deck);
    if (first_deck && second_deck) {
        CHECK(*first_deck.value == *second_deck.value);
        CHECK(first_deck.value->size() == 40U);
        CHECK(std::all_of(first_deck.value->begin(), first_deck.value->end(), [](const auto& id) {
            return id == "retail:0040";
        }));
    }

    auto created = fmcore::create_retail_free_duel(
        cache,
        "retail:duelist:01",
        0x12345678U,
        "retail:duelist:02");
    CHECK(created);
    if (!created) return;
    auto session = std::move(*created.value);
    CHECK(session.match);
    CHECK(session.match->state().players[0].hand.size() == 5U);
    CHECK(session.replay.checkpoints.size() == 1U);
    const auto initial_hash = session.match->state_hash();

    const auto legal = fmcore::retail_player_legal_actions(session);
    CHECK(!legal.empty());
    const auto play = std::find_if(legal.begin(), legal.end(), [](const auto& action) {
        return action.type == fmcore::ActionType::Play;
    });
    CHECK(play != legal.end());
    if (play != legal.end()) {
        const auto action_id = fmcore::retail_action_id(*play);
        const auto parsed = fmcore::parse_retail_action_id(session, action_id);
        CHECK(parsed);
        if (parsed) CHECK(*parsed.value == *play);
    }
    CHECK(!fmcore::parse_retail_action_id(session, "attack:99:-1"));

    const auto played = fmcore::autoplay_retail_free_duel(cache, session, 256U);
    CHECK(played);
    CHECK(session.result);
    if (!played || !session.result) return;
    CHECK(session.result->winner == 0);
    CHECK(session.result->rank == "S-POW");
    CHECK(session.result->reward_card_id == "retail:0005");
    CHECK(session.result->reward_name == "Fixture Card 5");
    CHECK(session.match->state_hash() != initial_hash);
    CHECK(session.replay.actions.size() + 1U == session.replay.checkpoints.size());
    const auto replay_check = fmcore::verify_retail_free_duel_replay(cache, session);
    CHECK(replay_check.valid);

    const auto wire = fmcore::serialize_retail_free_duel(session);
    const auto restored = fmcore::deserialize_retail_free_duel(cache, wire);
    CHECK(restored);
    if (restored) {
        CHECK(restored.value->result == session.result);
        CHECK(restored.value->match);
        CHECK(restored.value->match->state_hash() == session.match->state_hash());
        CHECK(restored.value->replay == session.replay);
    }

    auto changed_cache_wire = wire;
    std::string encoded_payload;
    for (std::size_t index = 0; index < 64U; ++index) encoded_payload += "62";
    const auto payload_position = changed_cache_wire.find(encoded_payload);
    CHECK(payload_position != std::string::npos);
    if (payload_position != std::string::npos) changed_cache_wire[payload_position + 1U] = '3';
    const auto blocked = fmcore::deserialize_retail_free_duel(cache, changed_cache_wire);
    CHECK(!blocked);
    CHECK(has_error(blocked.errors, "invalid_free_duel_save"));

    auto truncated = wire.substr(0U, wire.size() / 2U);
    CHECK(!fmcore::deserialize_retail_free_duel(cache, truncated));

    const auto campaign_definition = fmcore::make_provisional_native_campaign(cache);
    CHECK(campaign_definition.id == "native:provisional-trial");
    CHECK(campaign_definition.source_status == fmcore::CampaignSourceStatus::Provisional);
    CHECK(campaign_definition.edge_evidence.size() == 4U);
    CHECK(fmcore::validate_campaign_definition(cache, campaign_definition));
    const auto campaign_hash = fmcore::compute_campaign_hash(campaign_definition);
    CHECK(campaign_hash.starts_with("fnv1a64:"));
    CHECK(campaign_hash == fmcore::compute_campaign_hash(campaign_definition));
    auto missing_edge_definition = campaign_definition;
    missing_edge_definition.edge_evidence.pop_back();
    const auto missing_edge_validation = fmcore::validate_campaign_definition(cache, missing_edge_definition);
    CHECK(!missing_edge_validation);
    CHECK(has_error(missing_edge_validation.errors, "missing_campaign_edge_evidence"));
    auto promoted_edge_definition = campaign_definition;
    promoted_edge_definition.edge_evidence.front().source_status = fmcore::CampaignSourceStatus::Traced;
    CHECK(fmcore::compute_campaign_hash(promoted_edge_definition) != campaign_hash);

    auto campaign_created = fmcore::create_campaign(
        cache,
        campaign_definition,
        "Fixture Campaign",
        0x0badc0deU);
    CHECK(campaign_created);
    if (!campaign_created) return;
    auto campaign = std::move(*campaign_created.value);
    CHECK(campaign.phase == fmcore::CampaignPhase::Story);
    CHECK(campaign.starting_deck.size() == 40U);
    CHECK(campaign.starting_deck_source_status == "provisional");
    CHECK(campaign.seed_provenance.find("not asserted") != std::string::npos);
    auto campaign_choices = fmcore::available_campaign_choices(cache, campaign_definition, campaign);
    CHECK(campaign_choices.size() == 1U);
    CHECK(campaign_choices.front().unlocked);
    CHECK(campaign_choices.front().kind == fmcore::CampaignNodeKind::Duel);
    CHECK(!campaign_choices.front().edge_id.empty());
    CHECK(campaign_choices.front().source_status == fmcore::CampaignSourceStatus::Provisional);
    CHECK(!campaign_choices.front().provenance.empty());
    auto broken_campaign = campaign;
    broken_campaign.starting_deck.front() = "retail:missing";
    const auto broken_campaign_before = fmcore::serialize_campaign(broken_campaign);
    const auto rejected_transition = fmcore::choose_campaign_choice(
        cache,
        campaign_definition,
        broken_campaign,
        campaign_choices.front().id);
    CHECK(!rejected_transition);
    CHECK(fmcore::serialize_campaign(broken_campaign) == broken_campaign_before);
    const auto entered_duel = fmcore::choose_campaign_choice(
        cache,
        campaign_definition,
        campaign,
        campaign_choices.front().id);
    CHECK(entered_duel);
    if (entered_duel) {
        CHECK(entered_duel.value->edge_id == campaign_choices.front().edge_id);
        CHECK(entered_duel.value->source_status == fmcore::CampaignSourceStatus::Provisional);
        CHECK(!entered_duel.value->provenance.empty());
    }
    CHECK(campaign.phase == fmcore::CampaignPhase::Duel);
    CHECK(campaign.active_duel);
    auto promoted_campaign_created = fmcore::create_campaign(
        cache,
        promoted_edge_definition,
        "Fixture Campaign",
        0x0badc0deU);
    CHECK(promoted_campaign_created);
    if (promoted_campaign_created) {
        auto promoted_campaign = std::move(*promoted_campaign_created.value);
        const auto promoted_choices = fmcore::available_campaign_choices(
            cache,
            promoted_edge_definition,
            promoted_campaign);
        CHECK(promoted_choices.size() == 1U);
        if (!promoted_choices.empty()) {
            const auto promoted_transition = fmcore::choose_campaign_choice(
                cache,
                promoted_edge_definition,
                promoted_campaign,
                promoted_choices.front().id);
            CHECK(promoted_transition);
            CHECK(promoted_choices.front().source_status == fmcore::CampaignSourceStatus::Traced);
            if (campaign.active_duel && promoted_campaign.active_duel) {
                CHECK(promoted_campaign.active_duel->seed == campaign.active_duel->seed);
                CHECK(promoted_campaign.active_duel->replay.starting_decks ==
                      campaign.active_duel->replay.starting_decks);
            }
        }
    }
    if (campaign.active_duel) {
        CHECK(campaign.active_duel->replay.starting_decks[0] == campaign.starting_deck);
        const auto campaign_legal = fmcore::retail_player_legal_actions(*campaign.active_duel);
        CHECK(!campaign_legal.empty());
        if (!campaign_legal.empty()) {
            const auto campaign_action = fmcore::apply_campaign_action(
                cache,
                campaign_definition,
                campaign,
                fmcore::retail_action_id(campaign_legal.front()));
            CHECK(campaign_action.accepted);
        }
    }
    const auto mid_campaign_wire = fmcore::serialize_campaign(campaign);
    const auto mid_campaign_reload = fmcore::deserialize_campaign(cache, campaign_definition, mid_campaign_wire);
    CHECK(mid_campaign_reload);
    if (!mid_campaign_reload) return;
    campaign = *mid_campaign_reload.value;
    std::optional<fmcore::CampaignTransition> duel_resolution;
    for (std::size_t step = 0; step < 256U && campaign.phase == fmcore::CampaignPhase::Duel; ++step) {
        const auto action = fmcore::choose_retail_deterministic_action(cache, *campaign.active_duel, 0U);
        auto campaign_action = fmcore::apply_campaign_action(
            cache,
            campaign_definition,
            campaign,
            fmcore::retail_action_id(action));
        CHECK(campaign_action.accepted);
        if (!campaign_action.accepted) break;
        if (campaign_action.transition) duel_resolution = std::move(campaign_action.transition);
    }
    CHECK(campaign.phase == fmcore::CampaignPhase::Reward);
    CHECK(duel_resolution);
    if (duel_resolution) {
        CHECK(duel_resolution->edge_id == "system:campaign-duel-resolution-v1");
        CHECK(duel_resolution->source_status == fmcore::CampaignSourceStatus::Provisional);
        CHECK(!duel_resolution->provenance.empty());
    }
    auto failed_campaign = campaign;
    failed_campaign.phase = fmcore::CampaignPhase::Failed;
    const auto retry_choices = fmcore::available_campaign_choices(cache, campaign_definition, failed_campaign);
    CHECK(retry_choices.size() == 1U);
    if (!retry_choices.empty()) {
        CHECK(retry_choices.front().edge_id == "system:campaign-retry-v1");
        CHECK(retry_choices.front().source_status == fmcore::CampaignSourceStatus::Provisional);
        CHECK(!retry_choices.front().provenance.empty());
    }
    const auto campaign_played = fmcore::autoplay_campaign(cache, campaign_definition, campaign, 1024U);
    CHECK(campaign_played);
    CHECK(campaign.phase == fmcore::CampaignPhase::Complete);
    CHECK(campaign.completed_duels == 2U);
    CHECK(campaign.rewards.size() == 2U);
    CHECK(campaign.completed_node_ids.size() == 5U);
    CHECK(!campaign.active_duel);
    const auto complete_campaign_wire = fmcore::serialize_campaign(campaign);
    const auto complete_campaign_reload = fmcore::deserialize_campaign(
        cache,
        campaign_definition,
        complete_campaign_wire);
    CHECK(complete_campaign_reload);
    if (complete_campaign_reload) {
        CHECK(complete_campaign_reload.value->phase == fmcore::CampaignPhase::Complete);
        CHECK(complete_campaign_reload.value->completed_duels == 2U);
        CHECK(complete_campaign_reload.value->rewards == campaign.rewards);
        CHECK(fmcore::serialize_campaign(*complete_campaign_reload.value) == complete_campaign_wire);
    }

    auto changed_campaign_definition = campaign_definition;
    changed_campaign_definition.nodes.front().title += " changed";
    const auto changed_definition_load = fmcore::deserialize_campaign(
        cache,
        changed_campaign_definition,
        complete_campaign_wire);
    CHECK(!changed_definition_load);
    CHECK(has_error(changed_definition_load.errors, "invalid_campaign_save"));

    fmcore::CampaignCreateOptions imported_options;
    imported_options.profile_name = "Imported Deck Fixture";
    imported_options.seed = 7U;
    imported_options.new_game_deck.assign(40U, "retail:0040");
    imported_options.new_game_deck_source_status = "importer-provided";
    imported_options.new_game_deck_provenance = "Synthetic test for the future importer New Game deck contract.";
    const auto imported_campaign = fmcore::create_campaign(
        cache,
        campaign_definition,
        std::move(imported_options));
    CHECK(imported_campaign);
    if (imported_campaign) {
        CHECK(imported_campaign.value->starting_deck_source_status == "importer-provided");
        CHECK(imported_campaign.value->starting_deck.front() == "retail:0040");
    }

    std::error_code ignored;
    std::filesystem::remove_all(fixture, ignored);
}

}  // namespace

int main() {
    test_namespaced_ids_and_rng();
    test_content_dependencies_conflicts_and_overrides();
    test_workshop_manifest_adapter();
    test_match_guardians_determinism_and_replay();
    test_two_card_fusion();
    test_original_sample_draft_save_reload_and_pack_locks();
    test_native_retail_cache_free_duel_lifecycle();
    if (failures != 0) {
        std::cerr << failures << " test assertion(s) failed\n";
        return EXIT_FAILURE;
    }
    std::cout << "fmcore: all deterministic foundation tests passed\n";
    return EXIT_SUCCESS;
}
