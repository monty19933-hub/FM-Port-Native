# 0.8.0 development build • 2026-12-13

Apple Silicon Mac, Godot 4.6.3, OpenGL on Metal. No physical Windows run.
The source BIN and CUE SHA-256 values after the tests matched the initial
ones (see UI_FIDELITY_V07.md). No source disc, private image, pack-duel save,
emulator, or BIOS was included in the two distributions.

- Full scripts/verify.sh with FM_CUE and FM_CACHE: 7/7 CTest tests including
  supported-disc passed. The cache checks, native lifecycle, provisional
  two-duel campaign and Godot tests including workshop_smoke.gd passed.
- All ten raw frame comparisons passed against the private GPU captures;
  see CARD_STUDIO.md for scope. Not a claim of complete visual or game parity.
- All 39 pack Free Duel opponents returned a five-card player hand and two
  40-card decks with the requested custom card in the unshuffled player deck.
  This is a startup check, not a campaign or full-match acceptance run.
- Launched both distribution binaries on the Mac without a source helper
  override. Visually checked the game title and Card Studio startup screens.
  The packaged native self-test completed the AI duel, reward, replay,
  save/reload and two-duel provisional campaign. Final duel state hash:
  fnv1a64:149881539279295e.
- Packaged helper: opponent 01, decimal seed 305419896, fuse:0:1:jupiter.
  Retail 0548 + 0123 matched imported 0228 with three cards left in hand.
  Reload retained 0228 / Jupiter and verified the replay.
- Both app bundles passed strict ad-hoc signature verification. Both package
  directory audits and both ZIP integrity checks passed. Windows players and
  helpers were checked as x64 PE binaries. Native Windows input, rendering,
  save paths, and performance still require testing on a Windows machine.

## ZIP SHA-256

- macOS Universal: 081aa6bf4dcd1447c3823625c77e844c39b6bc527923438c411fd7a9d29150a7
- Windows x64: 13c93522f562f43c467e3b2ea73523a359146a91e3f08acef45e05fd97a32e9a
