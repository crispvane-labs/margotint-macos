#!/usr/bin/env python3
"""Generate a deterministic, pure-monochrome, zero-EXIF macOS AppIcon.icns."""

import math
import os
import struct
import subprocess
import sys
import tempfile
import zlib


def write_png(path: str, width: int, height: int, rgba_bytes: bytes) -> None:
    """Write a minimal RGBA PNG containing only IHDR, IDAT, and IEND (zero EXIF/text metadata)."""
    def chunk(chunk_type: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)  # filter type None
        raw_rows.extend(rgba_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(bytes(raw_rows), level=9))
        + chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(png)


def sdf_rounded_box(px: float, py: float, bx: float, by: float, r: float) -> float:
    qx = abs(px) - bx + r
    qy = abs(py) - by + r
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r


def render_icon(size: int) -> bytes:
    """Render a crisp monochrome MargoTint caption-box icon at `size x size`."""
    buf = bytearray(size * size * 4)
    half = size / 2.0
    scale = size / 1024.0

    # Outer macOS rounded-square tile (84% inset for macOS icon grid)
    tile_half = 420.0 * scale
    tile_radius = 96.0 * scale
    border_width = max(1.5, 22.0 * scale)

    # Inner caption box outline (rounded rectangle representing MargoTint's resizable caption box)
    box_cy = 70.0 * scale
    box_hx = 290.0 * scale
    box_hy = 185.0 * scale
    box_r = 44.0 * scale
    box_stroke = max(1.5, 28.0 * scale)

    # Two bold caption text bars inside the caption box
    bar1_cy = box_cy - 48.0 * scale
    bar1_hx = 185.0 * scale
    bar1_hy = 26.0 * scale
    bar1_r = 16.0 * scale

    bar2_cy = box_cy + 48.0 * scale
    bar2_hx = 128.0 * scale
    bar2_hy = 26.0 * scale
    bar2_r = 16.0 * scale

    # Top-left accent outline dot (representing caption corner handle)
    handle_cx = -box_hx
    handle_cy = box_cy - box_hy
    handle_r = max(2.0, 34.0 * scale)

    for y in range(size):
        py = (y + 0.5) - half
        row_offset = y * size * 4
        for x in range(size):
            px = (x + 0.5) - half
            d_tile = sdf_rounded_box(px, py, tile_half, tile_half, tile_radius)

            # Anti-aliased tile alpha
            tile_alpha = max(0.0, min(1.0, 0.5 - d_tile))
            if tile_alpha <= 0.0:
                continue

            # White outer border on pure black background
            d_border = abs(d_tile + border_width * 0.5) - border_width * 0.5
            white_cov = max(0.0, min(1.0, 0.5 - d_border))

            # Inner caption box stroke
            d_box = sdf_rounded_box(px, py - box_cy, box_hx, box_hy, box_r)
            d_box_stroke = abs(d_box) - box_stroke * 0.5
            white_cov = max(white_cov, max(0.0, min(1.0, 0.5 - d_box_stroke)))

            # Caption bars
            d_b1 = sdf_rounded_box(px, py - bar1_cy, bar1_hx, bar1_hy, bar1_r)
            d_b2 = sdf_rounded_box(px, py - bar2_cy, bar2_hx, bar2_hy, bar2_r)
            white_cov = max(white_cov, max(0.0, min(1.0, 0.5 - d_b1)))
            white_cov = max(white_cov, max(0.0, min(1.0, 0.5 - d_b2)))

            # Corner handle accent circle
            d_handle = math.hypot(px - handle_cx, py - handle_cy) - handle_r
            white_cov = max(white_cov, max(0.0, min(1.0, 0.5 - d_handle)))

            lum = int(round(255.0 * white_cov))
            alpha = int(round(255.0 * tile_alpha))
            idx = row_offset + x * 4
            buf[idx] = lum
            buf[idx + 1] = lum
            buf[idx + 2] = lum
            buf[idx + 3] = alpha

    return bytes(buf)


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: generate_icon.py <output.icns>", file=sys.stderr)
        return 1

    output_icns = os.path.abspath(sys.argv[1])
    os.makedirs(os.path.dirname(output_icns), exist_ok=True)

    iconset_specs = [
        (16, 1),
        (16, 2),
        (32, 1),
        (32, 2),
        (128, 1),
        (128, 2),
        (256, 1),
        (256, 2),
        (512, 1),
        (512, 2),
    ]

    with tempfile.TemporaryDirectory() as tmpdir:
        iconset_dir = os.path.join(tmpdir, "AppIcon.iconset")
        os.makedirs(iconset_dir, exist_ok=True)
        cache: dict[int, bytes] = {}
        for base_px, scale_factor in iconset_specs:
            px = base_px * scale_factor
            suffix = "" if scale_factor == 1 else f"{chr(64)}{scale_factor}x"
            filename = f"icon_{base_px}x{base_px}{suffix}.png"
            if px not in cache:
                cache[px] = render_icon(px)
            write_png(os.path.join(iconset_dir, filename), px, px, cache[px])

        subprocess.run(
            ["/usr/bin/iconutil", "-c", "icns", iconset_dir, "-o", output_icns],
            check=True,
        )

    print(f"Generated {output_icns}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
