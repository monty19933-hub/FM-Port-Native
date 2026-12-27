# Third-party notices

FM Port itself is MIT-licensed. The project does not copy or redistribute a
PlayStation BIOS, game image, extracted retail assets, or translated retail
code.

## RetroArch

RetroArch is an independent frontend licensed under GPL-3.0. An optional
developer-oracle script can launch a separately installed, unmodified RetroArch
executable; the native player does not call or bundle it. This repository does
not copy RetroArch code or binaries.

- Project and source: <https://github.com/libretro/RetroArch>
- License: <https://github.com/libretro/RetroArch/blob/master/COPYING>

## Beetle PSX HW

Beetle PSX HW is an independent libretro core licensed under GPL-2.0. The
optional developer-oracle install script downloads an official build directly
into a private, Git-ignored runtime directory and records the URL and SHA-256.
It is not part of the native player package.

- Project and corresponding source: <https://github.com/libretro/beetle-psx-libretro>
- License: <https://github.com/libretro/beetle-psx-libretro/blob/master/COPYING>
- Core documentation: <https://docs.libretro.com/library/beetle_psx_hw/>

The native package audit rejects RetroArch and Beetle runtime files. Any future
separate oracle bundle would need their complete license text and an effective
corresponding source offer for the exact distributed revisions.

## Godot Engine

Godot Engine is MIT-licensed. Project files in `app/` are designed for Godot
4.6.3. Exported binaries must retain the Godot copyright notice.

- Project and source: <https://github.com/godotengine/godot>
- License: <https://github.com/godotengine/godot/blob/master/LICENSE.txt>

## Windows native toolchain runtimes

The Windows `fm-import.exe` and `fmcore-bridge.exe` cross-builds statically link
GCC's runtime libraries under GPL-3.0 with the GCC Runtime Library Exception
3.1, plus the MinGW-w64 runtime and winpthreads components under their included
permissive notices. These are standard toolchain runtime components; their
licenses and exceptions are reproduced in the Windows package's
`support/licenses` directory. The compiler itself is not distributed.

- GCC source: <https://gcc.gnu.org/git.html>
- GCC license and exception: `licenses/GCC_COPYING3.txt` and `licenses/GCC_COPYING_RUNTIME.txt`
- MinGW-w64 source: <https://github.com/mingw-w64/mingw-w64/tree/v14.0.0>
- MinGW-w64 and winpthreads notices: `licenses/MINGW_RUNTIME.txt` and `licenses/WINPTHREADS_COPYING.txt`

## Research references

The implementation is informed by public format research and algorithms from
MIT-licensed projects including YGOFM-gamedata, fmlib-cpp, and YGOFM-BGEx.
No embedded retail databases or extracted assets from those repositories are
copied into FM Port.

- <https://github.com/sg4e/YGOFM-gamedata>
- <https://github.com/forbidden-memories-coding/fmlib-cpp>
- <https://github.com/xan1242/YGOFM-BGEx>
