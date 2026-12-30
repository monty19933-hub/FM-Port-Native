# Trying the 1.0 test version

The game is complete: the campaign from NEW GAME to the credits, Free Duel,
2P DUEL, TRADE, password, library and Card Studio. Version 1.0 follows when
people have tried the four things below, because a computer cannot check them
alone. You need your own USA disc (`SLUS_014.11`) as BIN/CUE.

## Before you start

Copy your saves. The test version uses the same folder as earlier versions:

| Computer | Folder |
| --- | --- |
| Mac | `~/Library/Application Support/Godot/app_userdata/FM Port Native/native-saves` |
| Windows | `%APPDATA%\Godot\app_userdata\FM Port Native\native-saves` |

Saves of 0.12.58 and later work here, and those made here work in 0.12.64.

## What to try

**1. Windows.** Nobody has played the game on Windows yet as far as we know.

- [ ] The game opens after More info, Run anyway.
- [ ] The CUE file is accepted, and the import finishes.
- [ ] The opening movie plays with sound.
- [ ] A new game, one duel and one 3D battle (S on the target) run smoothly.
- [ ] After closing and opening the game, LOAD continues at the same place.

**2. A real controller.** It was only tested with simulated buttons.

- [ ] Cross or A confirms, Circle or B goes back, in every menu.
- [ ] A whole duel can be played without the keyboard. The
      [buttons](DUEL_TABLE.md) are where they should be.
- [ ] With two controllers, 2P DUEL knows which player is which.

**3. The music.** OPTION, or F9 at any time, switches between Original and
Remastered. Remastered was measured, not judged by ear.

- [ ] It sounds better than Original, or at least not worse.
- [ ] No clicks, no gap where a song starts again.
- [ ] No song or instrument is too loud, too quiet or missing.

**4. A good stretch of the campaign.** An automatic player has finished it, but it
does not notice what only looks or feels wrong.

- [ ] The story makes sense from scene to scene, and nobody gets stuck.
- [ ] The computer plays the way you remember it.
- [ ] Nothing flickers, and no picture is broken, in Original or Remastered.

## Reporting

Open an issue at
<https://github.com/monty19933-hub/FM-Port-Native/issues> with the version
(1.0 test version 1), your system, what you did and what you saw. A photo or
screenshot of the fault helps. Please do not upload the disc, the imported data
or other files of the game.

If the game closes by itself, the newest file in the folder `logs`, beside
`native-saves`, says why. It can contain the name of your user account, so look
through it before you post it.

## Not a fault

[These differences](VERIFY_V100_RC1.md#known-differences) from the original are
known. A 3D battle opens without the original's black loading seconds, and sparks
and smoke fly differently each time in the original too.
