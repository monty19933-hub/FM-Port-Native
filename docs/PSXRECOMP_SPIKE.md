# PSXRecomp adoption spike

Status: **failed the adoption gate; do not use as the shipping backend**.

The spike was run on 2026-07-17 on Apple Silicon (Apple M5 Max), macOS 26.5.1,
Apple Clang 21, CMake/Ninja, and SDL 2.32.10. The upstream framework was cloned
recursively at commit `678c71f498ac19fa7bff1409dc73ead7982039fd` into the
private Git-ignored research cache.

The C++20 recompiler suite built successfully. A user-supplied SCPH-1001 BIOS
was accepted and locally translated into 4,439 dispatch entries. The BIOS-only
runtime then failed to compile on the target Mac:

```text
runtime/src/main.cpp:1136:16: error: declaration of 'g_audio_host_rate'
has a different language linkage
runtime/src/main.cpp:587:5: note: previous definition is here
```

The spike therefore stopped before a game-specific executable could be linked.
There is no upstream Forbidden Memories game project/configuration, and the
required acceptance route—title, complete Free Duel, reward, memory-card
save/reload, FMV, XA, music, and input on macOS and Windows—was not reached.

No generated BIOS C, game C, disc bytes, or overlay captures are stored in this
repository. They remain under `.cache/research/`, which is Git-ignored.

Per the project's predeclared rule, Enhanced Original uses the unmodified
RetroArch/Beetle PSX HW fallback. PSXRecomp can be reconsidered only from a
fresh pinned upstream revision and must pass the complete route on both release
platforms; a framework build or title screen alone is insufficient.

