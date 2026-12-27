# Windows x64 native build

The Windows package includes the Godot player and both self-contained x64
helpers in `support/bin`: `fm-import.exe` and `fmcore-bridge.exe`. Extract the
whole ZIP and open `FM Port Native.exe`; keep the `.pck` and `support` directory
beside it. No compiler, emulator, or BIOS is required to play.

## Rebuild on Windows

From an x64 Native Tools prompt with CMake, Ninja, and a C++20 compiler:

```powershell
cmake -S support/source -B support/source/build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build support/source/build --parallel
ctest --test-dir support/source/build --output-on-failure
Copy-Item support/source/build/components/fmimport/fm-import.exe support/bin/
Copy-Item support/source/build/components/fmcore/fmcore-bridge.exe support/bin/
```

The MSVC configuration statically links its runtime. Both command-line tools
accept Windows UTF-16 arguments and convert them to the UTF-8 data contract;
filesystem access uses native wide paths. Saves replace the previous file with
one operating-system operation and retain the previous save on failure.

## Cross-build from macOS or Linux

Install CMake, Ninja, Python 3, and the MinGW-w64 x86-64 C++ cross-compiler
(`brew install mingw-w64` on macOS), then run:

```sh
bash scripts/build_windows_helpers.sh
```

This creates `build-windows-x64/components/fmimport/fm-import.exe` and
`build-windows-x64/components/fmcore/fmcore-bridge.exe`. The package command runs
this build automatically and checks both PE headers for x86-64 architecture and
system-DLL-only imports. GCC runtime and MinGW license notices accompany the
Windows binaries. Packages with missing helpers now fail the package audit.

A physical Windows 10/11 x64 playtest remains required for release: import the
supported disc from a path containing spaces and non-ASCII characters, start
and reload a campaign, play Free Duel, verify controller/keyboard inputs,
resize/fullscreen behavior, and check sound. Successful cross-compilation and
PE validation do not establish those runtime results.
