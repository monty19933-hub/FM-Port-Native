# Asset and release policy

This is an engineering boundary, not legal advice.

- Do not commit or distribute a PS1 BIOS, BIN/CUE, extracted asset cache,
  original card art, music, FMV, dialogue dump, prepatched image, or generated
  translation of retail code.
- The importer reads a user-selected supported disc and writes to a private
  cache. It never modifies the source image.
- Public sample cards, icons, music and visual elements must be newly authored
  or carry a compatible redistribution license recorded in the pack manifest.
- Imported retail content uses `retail:*` IDs only in the user's local cache.
- Public mods contain authored configuration/assets or legal binary deltas,
  never a prepatched disc or copied retail file.
- DuckStation, PCSX-Redux, and RetroArch/Beetle are optional developer oracles,
  not application backends and not native-package dependencies.
- PSXRecomp research and game-specific generated code are not release artifacts
  in this repository.
- Storefront, monetization, or a standalone asset-complete release requires a
  separate IP and dependency-license review.
