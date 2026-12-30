# FM Port Native and FM Card Studio, 1.0 test version 1

A native version of the USA PlayStation game for Mac and Windows. You need your
own disc (`SLUS_014.11`) as a BIN/CUE file. No emulator and no BIOS are needed,
and none of the game's data, pictures, music or movies is in this package.

This is the version to try before 1.0. `TESTING_V1.md` lists what to look at and
how to report it. It is in `support/docs`, like all documents named below. On a
Mac that folder is inside the application: right-click it, Show Package
Contents, Contents, Resources, support.

## Start

1. Keep everything in this folder together.
2. **Copy your saves** if you have played before. They are in
   `~/Library/Application Support/Godot/app_userdata/FM Port Native/native-saves`
   on a Mac and in `%APPDATA%\Godot\app_userdata\FM Port Native\native-saves` on
   Windows.
3. Open **FM Port Native**. The apps have no paid developer signature, so the
   system asks the first time. Mac: System Settings, Privacy & Security, Open
   Anyway. Windows: More info, Run anyway.
4. Choose your CUE file once. The app checks it and makes a private copy of the
   data on your computer. The disc file itself is never changed.
5. NEW GAME asks for your name and how many cards each win brings, 1 to 15. This
   cannot be changed later (`SPOILS.md`). LOAD continues where you were.

macOS 13.3 or later, Apple silicon or Intel. Windows 10 or 11, 64-bit.

## New since 0.12.64

- 3D battles take place in the original's seven arenas, depending on the terrain
  of the duel, and begin with the original's flight into the arena.
- They keep the original's pace much more closely, above all counterattacks.
- The lightning of 30 cards, whole-screen flashes and see-through monsters are
  no longer missing.
- F9 or OPTION plays the music remastered. Original is the default.

`VERIFY_V100_RC1.md` lists everything, also what still differs.

## Buttons

| Action | Keyboard | Controller |
| --- | --- | --- |
| Move | arrow keys | directions or left stick |
| Confirm, next page | X or Enter | Cross (A) |
| Back | Z or Esc | Circle (B) |
| Mark cards to combine | Up, Down | Up, Down |
| Look at a card | I | Triangle (Y) |
| 3D battle, on an enemy target | S | Square (X) |
| Attack or defense position | Q, W | L1, R1 |
| End the turn | E or Space | Start |
| All legal moves, ways out of a duel | F1 or Tab | Select |

Confirm on a target shows the short battle with two cards. The mouse works too.
`DUEL_TABLE.md` and `CONTROLLER.md` list everything, `TWO_PLAYER.md` the buttons
of both players in 2P DUEL and TRADE.

| Key | |
| --- | --- |
| F2 | Card Studio, once the campaign has been beaten |
| F3 | Sound on or off |
| F4 | Graphics: Original or Remastered (Smoothed, until you have a texture pack) |
| F5 | Edit the deck, at a story checkpoint |
| F6 | Profile menu: deck, Free Duel, library, password, save |
| F7 | Autosaves, one after every duel |
| F9 | Music: Original or Remastered |

On some Macs hold Fn as well.

## Graphics and music

Original shows the picture of the disc. Remastered needs a texture pack that you
make from your own disc with `scripts/build_hd_pack.sh` from the source on GitHub.
It is private and so not in this package. If you have one, run the script once
more with `FM_HD_UPDATE=1`: the new arenas and some lightning are not in older
packs and are shown from the original until then.

Remastered music is worked out on your computer from your disc. The first time a
song is needed you may hear the original for a few seconds.

## Card Studio

Card Studio makes your own cards, fusions, decks and opponents. It stays locked
until the campaign has been beaten on this computer. Its campaigns and saves are
separate from the original game. `CARD_STUDIO.md` explains it. The sample pack
Asterion Wayfinder contains nothing from the game and is under CC BY 4.0.

## Saves and older versions

Saves of 0.12.58 and later work here, and those made here work in 0.12.64. A duel
begun in 0.12.62 or later and saved in the middle needs 0.12.62 or later.
Do not go back to versions before 0.12.58 with them.

## Limits

- As far as we know nobody has played the Windows version on a real Windows
  computer yet. It was built and checked on a Mac.
- Controllers were tested with simulated button presses.
- It is close to the original, not proven identical everywhere. Random sparks and
  smoke differ, and some 3D attacks end up to half a second early or late.

`NATIVE_V012.md` keeps the notes of all earlier versions, and `licenses` the
licenses of Godot and the other parts. This is an unofficial fan project, not made
or endorsed by Konami.
