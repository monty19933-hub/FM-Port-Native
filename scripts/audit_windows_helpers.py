#!/usr/bin/env python3
"""Check packaged helper architecture and imports without executing Windows code."""

import hashlib
import json
import struct
import sys
from pathlib import Path


def inspect_helper(path: Path) -> dict:
    data = path.read_bytes()

    def unpack(fmt: str, offset: int):
        size = struct.calcsize(fmt)
        if offset < 0 or offset + size > len(data):
            raise ValueError("truncated PE structure")
        return struct.unpack_from(fmt, data, offset)

    if data[:2] != b"MZ":
        raise ValueError("not a Windows executable")
    pe, = unpack("<I", 0x3C)
    if data[pe:pe + 4] != b"PE\0\0":
        raise ValueError("missing PE signature")
    machine, section_count = unpack("<HH", pe + 4)
    optional_size, characteristics = unpack("<HH", pe + 20)
    optional = pe + 24
    magic, = unpack("<H", optional)
    if machine != 0x8664 or magic != 0x20B or characteristics & 0x2000:
        raise ValueError("helper must be a PE32+ x86-64 executable")
    if optional_size < 128:
        raise ValueError("PE optional header has no import directory")

    sections = []
    for index in range(section_count):
        offset = optional + optional_size + index * 40
        virtual_size, virtual_address, raw_size, raw_offset = unpack("<IIII", offset + 8)
        sections.append((virtual_address, virtual_size, raw_offset, raw_size))

    def file_offset(rva: int) -> int:
        for virtual, virtual_size, raw, raw_size in sections:
            if virtual <= rva < virtual + max(virtual_size, raw_size):
                relative = rva - virtual
                if relative >= raw_size or raw + relative >= len(data):
                    raise ValueError("import points outside file-backed section")
                return raw + relative
        raise ValueError("import RVA is not mapped")

    import_rva, import_size = unpack("<II", optional + 120)
    if not import_rva or import_size < 20:
        raise ValueError("helper has no Windows import table")
    imports = []
    for index in range(import_size // 20):
        entry = unpack("<IIIII", file_offset(import_rva + index * 20))
        if entry == (0, 0, 0, 0, 0):
            break
        start = file_offset(entry[3])
        end = data.find(b"\0", start, min(start + 256, len(data)))
        if end < 0:
            raise ValueError("unterminated import name")
        imports.append(data[start:end].decode("ascii").lower())
    else:
        raise ValueError("unterminated PE import table")

    # These helpers do not need third-party DLLs. Reject compiler runtimes that
    # would otherwise work only on the developer's Windows machine.
    system_dlls = {"kernel32.dll", "msvcrt.dll", "ucrtbase.dll", "advapi32.dll",
                   "user32.dll", "shell32.dll", "bcrypt.dll", "ntdll.dll"}
    unexpected = [name for name in imports if name not in system_dlls
                  and not name.startswith(("api-ms-win-", "ext-ms-win-"))]
    if unexpected:
        raise ValueError("unbundled non-system DLL imports: " + ", ".join(unexpected))
    return {"path": str(path), "architecture": "x86_64", "format": "PE32+",
            "imports": sorted(set(imports)), "sha256": hashlib.sha256(data).hexdigest()}


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: audit_windows_helpers.py <helper.exe> [... ]", file=sys.stderr)
        return 2
    try:
        helpers = [inspect_helper(Path(value)) for value in sys.argv[1:]]
    except (OSError, ValueError, struct.error) as error:
        print("Windows helper audit failed: " + str(error), file=sys.stderr)
        return 1
    print(json.dumps({"schema": "fm.windows-helper-audit.v1", "ok": True,
                      "runtime_tested": False, "helpers": helpers}, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
