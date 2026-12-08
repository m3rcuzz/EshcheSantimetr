"""Rebuild the original seamless floorboard texture using Python's standard library."""

import math
import struct
import zlib
from pathlib import Path

SIZE = 512
BOARD_WIDTH = 64
GRAINS = [0.964, 0.929, 0.980, 0.941, 0.957, 0.914, 0.974, 0.951]
TAU = math.tau


def pixel(x, y):
    board, u = divmod(x, BOARD_WIDTH)
    groove = min(u, BOARD_WIDTH - 1 - u)
    grain = math.sin(u * 0.81 + math.sin(y * TAU / SIZE * 2.0 + board) * 0.60)
    grain += 0.55 * math.sin(u * 1.64 + math.cos(y * TAU / SIZE + board) * 0.48)
    seam_phase = (y + 61 * board) % SIZE
    seam = min(seam_phase, SIZE - seam_phase)
    edge_shade = 0.12 if groove == 0 else 0.034 if groove == 1 else 0.0
    end_shade = 0.088 if seam == 0 else 0.026 if seam == 1 else 0.0
    shade = GRAINS[board] + grain * 0.014 - edge_shade - end_shade
    return tuple(round(min(max(channel * shade, 0), 255)) for channel in (255, 246, 235))


def chunk(name, data):
    checksum = zlib.crc32(name + data)
    return struct.pack(">I", len(data)) + name + data + struct.pack(">I", checksum)


def write_boards(path):
    rows = bytearray()
    for y in range(SIZE):
        rows.append(0)
        for x in range(SIZE):
            rows.extend(pixel(x, y))
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(rows, 9))
        + chunk(b"IEND", b"")
    )


if __name__ == "__main__":
    write_boards(Path(__file__).resolve().parents[2] / "materials" / "boards.png")
