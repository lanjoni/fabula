#!/usr/bin/env python3
"""Generate the port demos' unit-cube GLB assets (Phase 4 item 6).

The shadowmap/shadow-boxes Janet ports need lit mesh geometry that games
can only load through fbl.render/load-gltf, so each original raylib
GenMeshCube becomes one unit-cube GLB; scripts size/tint via entity
:scale and the baseColorFactor material. Rerun to reproduce byte-exact
outputs; the committed GLBs are the source of truth."""
import struct
import json
import math
import os

# positions (24 verts: 4 per face) + matching normals
def cube_geometry():
    faces = [
        # (normal, corner1, corner2, corner3, corner4) CCW seen from outside
        ((0, 0, 1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)),
        ((0, 0, -1), (1, -1, -1), (-1, -1, -1), (-1, 1, -1), (1, 1, -1)),
        ((1, 0, 0), (1, -1, 1), (1, -1, -1), (1, 1, -1), (1, 1, 1)),
        ((-1, 0, 0), (-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)),
        ((0, 1, 0), (-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1)),
        ((0, -1, 0), (-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)),
    ]
    pos, nrm, idx = [], [], []
    for normal, *corners in faces:
        base = len(pos)
        for c in corners:
            pos.append(c)
            nrm.append(normal)
        idx += [base, base + 1, base + 2, base, base + 2, base + 3]
    return pos, nrm, idx


def glb(path, color):
    # A raylib GenMeshCube(w, h, d) is centered on the origin with half
    # extents w/2, h/2, d/2: positions carry the half-extent, indices
    # match the winding raylib uploads for DrawMesh.
    hw, hh, hd = 0.5, 0.5, 0.5
    pos, nrm, idx = cube_geometry()
    pos = [(x * hw, y * hh, z * hd) for x, y, z in pos]

    xs = [p[0] for p in pos]
    ys = [p[1] for p in pos]
    zs = [p[2] for p in pos]
    mn = [min(xs), min(ys), min(zs)]
    mx = [max(xs), max(ys), max(zs)]

    bin_data = b""
    views = []
    for raw, target in (
        (struct.pack("<%dH" % len(idx), *idx), 34963),
        (struct.pack("<%df" % (len(pos) * 3), *sum(([c for c in p] for p in pos), [])), 34962),
        (struct.pack("<%df" % (len(nrm) * 3), *sum(([c for c in n] for n in nrm), [])), 34962),
    ):
        if len(bin_data) % 4:
            bin_data += b"\x00" * (4 - len(bin_data) % 4)
        views.append({"buffer": 0, "byteOffset": len(bin_data), "byteLength": len(raw), "target": target})
        bin_data += raw

    doc = {
        "asset": {"version": "2.0", "generator": "fabula tools/gen-cube-glbs.py"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 1, "NORMAL": 2}, "indices": 0, "material": 0}]}],
        "materials": [
            {
                "name": os.path.basename(path).rsplit(".", 1)[0],
                "pbrMetallicRoughness": {
                    "baseColorFactor": list(color) + [1.0],
                    "metallicFactor": 0.0,
                    "roughnessFactor": 1.0,
                },
            }
        ],
        "accessors": [
            {"bufferView": 0, "componentType": 5123, "count": len(idx), "type": "SCALAR"},
            {"bufferView": 1, "componentType": 5126, "count": len(pos), "type": "VEC3", "min": mn, "max": mx},
            {"bufferView": 2, "componentType": 5126, "count": len(nrm), "type": "VEC3"},
        ],
        "bufferViews": views,
        "buffers": [{"byteLength": len(bin_data)}],
    }

    json_chunk = json.dumps(doc, separators=(",", ":")),  # noqa: E999
    js, = (json.dumps(doc, separators=(",", ":")).encode("ascii"),)
    if len(js) % 4:
        js += b" " * (4 - len(js) % 4)
    if len(bin_data) % 4:
        bin_data += b"\x00" * (4 - len(bin_data) % 4)
    total = 12 + 8 + len(js) + 8 + len(bin_data)
    out = struct.pack("<III", 0x46546C67, 2, total)
    # Chunk header is (length, type): the spec's 0x53N4F534A "JSON" id
    # comes second.
    out += struct.pack("<II", len(js), 0x4E4F534A) + js
    out += struct.pack("<II", len(bin_data), 0x004E4942) + bin_data
    with open(path, "wb") as f:
        f.write(out)
    print(f"{path}: {total} bytes, {len(pos)} verts, {len(idx)} indices")


if __name__ == "__main__":
    root = os.path.join(os.path.dirname(__file__), "..")
    assets = {
        # shadowmap: platform (raylib BLUE tint) + cube (WHITE)
        "cube-blue.glb": (0.0, 121 / 255, 241 / 255),
        "cube-white.glb": (1, 1, 1),
        # shadow-boxes: ground (bright fill so the pool reads, engine
        # shader multiplies albedo) + boxes (warm white)
        "cube-ground.glb": (236 / 255, 238 / 255, 242 / 255),
        "cube-box.glb": (246 / 255, 232 / 255, 214 / 255),
    }
    for name, color in assets.items():
        glb(os.path.join(root, "assets", "examples", name), color)
