#!/usr/bin/env python3
"""Compare a private native PNG with initial VRAM from a DuckStation GPU dump.

No retail bytes or golden screenshot are distributed. Requires Pillow; zstd is
also required for .zst dumps. This deliberately compares raw 320x240 pixels,
not emulator presentation crops or scaled desktop screenshots.
"""

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import struct
import subprocess
import sys


def original_rgb(path: Path) -> bytes:
    if path.suffix == ".zst":
        decoder = shutil.which("zstd")
        if decoder is None:
            raise ValueError("Install zstd or provide a decompressed .psxgpu dump.")
        data = subprocess.run([decoder, "-d", "-c", str(path)], check=True, capture_output=True).stdout
    else:
        data = path.read_bytes()
    # DuckStation 0.1-12080 writes its legacy 14-byte v1 header. Do not silently
    # misparse differently versioned/standardized GPU-dump containers.
    if data[:14] != b"PSXGPUDUMPv1\x00\x00":
        raise ValueError("Expected the verified DuckStation 14-byte v1 GPU-dump header.")
    position = 14
    display_x = display_y = 0
    vram = None
    display_mode = None
    while position + 4 <= len(data):
        header = struct.unpack_from("<I", data, position)[0]
        count, kind = header & 0xFFFFFF, header >> 24
        end = position + 4 + count * 4
        if end > len(data):
            raise ValueError("Truncated GPU-dump packet.")
        if kind == 5:  # TraceBegin: following commands belong to future frames.
            break
        if kind == 1 and count == 1:
            word = struct.unpack_from("<I", data, position + 4)[0]
            if word >> 24 == 5:
                display_x, display_y = word & 1023, (word >> 10) & 511
            elif word >> 24 == 8:
                display_mode = word & 0xFF
        if kind == 0 and count >= 3:
            command, coordinate, dimensions = struct.unpack_from("<III", data, position + 4)
            width = (((dimensions & 0xFFFF) - 1) & 1023) + 1
            height = (((dimensions >> 16) - 1) & 511) + 1
            if command >> 24 == 0xA0 and coordinate == 0 and (width, height) == (1024, 512):
                if count != 262147:
                    raise ValueError("Unexpected full-VRAM upload length.")
                vram = data[position + 16:end]
        position = end
    if vram is None or display_mode != 1:
        raise ValueError("Expected initial full VRAM and a 320x240 15-bit NTSC display.")
    rgb = bytearray()
    for y in range(240):
        for x in range(320):
            address = (((display_y + y) % 512) * 1024 + (display_x + x) % 1024) * 2
            pixel = struct.unpack_from("<H", vram, address)[0]
            for shift in (0, 5, 10):
                channel = (pixel >> shift) & 31
                rgb.append((channel << 3) | (channel >> 2))
    return bytes(rgb)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dump", required=True, type=Path)
    parser.add_argument("--native", required=True, type=Path)
    parser.add_argument("--reference-output", type=Path)
    arguments = parser.parse_args()
    try:
        from PIL import Image
        reference = original_rgb(arguments.dump)
        if arguments.reference_output:
            Image.frombytes("RGB", (320, 240), reference).save(arguments.reference_output)
        with Image.open(arguments.native) as image:
            if image.size != (320, 240):
                raise ValueError("Native image must be a raw 320x240 framebuffer.")
            if image.convert("RGBA").getchannel("A").getextrema() != (255, 255):
                raise ValueError("Native framebuffer must be fully opaque; alpha is not ignored.")
            native = image.convert("RGB").tobytes()
        deltas = [abs(a - b) for a, b in zip(reference, native)]
        differing_pixels = sum(any(deltas[i:i + 3]) for i in range(0, len(deltas), 3))
        result = {
            "schema": "fm-private-gpu-frame-comparison-v1",
            "match": differing_pixels == 0,
            "dump_file_sha256": hashlib.sha256(arguments.dump.read_bytes()).hexdigest(),
            "different_pixels": differing_pixels,
            "different_channels": sum(value != 0 for value in deltas),
            "mean_absolute_rgb_error": sum(deltas) / len(deltas),
            "maximum_channel_error": max(deltas),
            "reference_pixel_rgb_sha256": hashlib.sha256(reference).hexdigest(),
            "native_pixel_rgb_sha256": hashlib.sha256(native).hexdigest(),
        }
        print(json.dumps(result, indent=2))
        return 0 if result["match"] else 1
    except (ImportError, OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f"FM_GPU_FRAME_COMPARE_FAILED: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
