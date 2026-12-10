"""Small indexed loft modeller for the Scavenge field assets. Run the authors with Python and NumPy."""

import itertools
import json
import math
import struct
from collections import defaultdict
from pathlib import Path

import numpy as np

DEST = Path(__file__).resolve().parents[2] / "assets/art/scavenge/field"
TAU = math.tau
UP = (0, 1, 0)
RIGHT = (1, 0, 0)


def unit(v):
    v = np.asarray(v, dtype=float)
    return v / max(np.linalg.norm(v), 1e-12)


def rgb(value):
    v = np.array(list(bytes.fromhex(value)), dtype=float) / 255
    return np.where(v < 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def oval(sides):
    return [(math.cos(i * TAU / sides), math.sin(i * TAU / sides)) for i in range(sides)]


CHINE = [
    (1, 0.35),
    (0.76, 0.84),
    (0.40, 1),
    (-0.40, 1),
    (-0.76, 0.84),
    (-1, 0.35),
    (-0.96, -0.36),
    (-0.61, -0.9),
    (0, -1),
    (0.61, -0.9),
    (0.96, -0.36),
]
BEVEL = [(1, 0.76), (0.76, 1), (-0.76, 1), (-1, 0.76), (-1, -0.76), (-0.76, -1), (0.76, -1), (1, -0.76)]


class Model:
    def __init__(self):
        self.joints = {"Body": np.zeros(3)}
        self.parts = defaultdict(lambda: defaultdict(list))
        self.group = "Body"

    def joint(self, name, pivot):
        self.group = name
        self.joints[name] = np.array(pivot, dtype=float)

    def surface(self, points, triangles, color, finish="matte", flat=False):
        points = np.array(points, dtype=float)
        faces = np.asarray(triangles, dtype=int)
        face_normals = np.cross(
            points[faces[:, 1]] - points[faces[:, 0]], points[faces[:, 2]] - points[faces[:, 0]]
        )
        if flat:
            points = points[faces.ravel()]
            normals = np.repeat(face_normals, 3, axis=0)
            faces = np.arange(len(points)).reshape(-1, 3)
        else:
            normals = np.zeros_like(points)
            for col in faces.T:
                np.add.at(normals, col, face_normals)
        normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)
        # Integer pigments select a species palette in the wildlife shader.
        pigment = np.ones(3) if isinstance(color, int) else rgb(color)
        rgba = np.tile(np.r_[pigment, 1.0], (len(points), 1))
        uv = np.zeros((len(points), 2))
        uv[:, 0] = (color + 0.5) / 16 if isinstance(color, int) else 0
        self.parts[self.group][finish].append(
            (points - self.joints[self.group], normals, rgba, uv, faces.ravel())
        )

    def loft(self, rings, color, finish="matte", flat=False, bands=None):
        rings = np.array(rings)
        n = len(rings[0])
        # Keep smooth continuous normals over adjacent rings sharing a pigment.
        for shade, spans in itertools.groupby(range(len(rings) - 1), lambda i: bands[i] if bands else color):
            spans = list(spans)
            section = rings[spans[0] : spans[-1] + 2]
            tris = []
            for r in range(len(section) - 1):
                for j in range(n):
                    a, b = r * n + j, r * n + (j + 1) % n
                    tris.extend(((a, b, b + n), (a, b + n, a + n)))
            self.surface(section.reshape(-1, 3), tris, shade, finish, flat)
        for ring, reverse, shade in [
            (rings[0], True, bands[0] if bands else color),
            (rings[-1], False, bands[-1] if bands else color),
        ]:
            order = list(reversed(range(n))) if reverse else list(range(n))
            self.surface(ring, [(order[0], order[i], order[i + 1]) for i in range(1, n - 1)], shade, finish)

    def sweep(
        self, sections, color, *, guide=RIGHT, sides=12, profile=None, finish="matte", bands=None, flat=False
    ):
        # Sections are (x, y, z, half width, half depth); sections follow the spine.
        path = np.asarray([s[:3] for s in sections], dtype=float)
        shape = profile if profile is not None else oval(sides)
        rings = []
        for i, (p, section) in enumerate(zip(path, sections)):
            tangent = unit(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)])
            ref = np.asarray(guide)
            if abs(np.dot(ref, tangent)) > 0.96:
                ref = np.asarray(UP if abs(tangent[1]) < 0.9 else (0, 0, 1))
            u = unit(ref - tangent * np.dot(tangent, ref))
            v = np.cross(tangent, u)
            rings.append([p + u * a * section[3] + v * b * section[4] for a, b in shape])
        self.loft(rings, color, finish, flat, bands)

    def bar(self, a, b, radius, color, *, sides=10, finish="matte"):
        self.sweep([(*a, radius, radius), (*b, radius, radius)], color, sides=sides, finish=finish)

    def orb(self, center, radii, color, *, sides=16, rings=10, finish="matte"):
        x, y, z = center
        rx, ry, rz = radii
        sections = []
        for i in range(rings + 1):
            angle = -0.498 * math.pi + 0.996 * math.pi * i / rings
            sections.append((x, y + math.sin(angle) * ry, z, rx * math.cos(angle), rz * math.cos(angle)))
        self.sweep(sections, color, sides=sides, finish=finish)

    def hull(self, sections, color, **kwargs):
        self.sweep(sections, color, profile=CHINE, flat=True, **kwargs)

    def save(self, name, *, texture=None, textured_finishes=(), joint_parents=None):
        DEST.mkdir(parents=True, exist_ok=True)
        blob = bytearray()
        doc = {
            "asset": {"version": "2.0", "generator": "Chemicality field sculpt"},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [{"name": name, "children": []}],
            "meshes": [],
            "accessors": [],
            "bufferViews": [],
            "materials": [],
        }
        finishes = {}
        if texture:
            doc["images"] = [{"uri": texture}]
            doc["textures"] = [{"source": 0}]

        def accessor(data, fmt, typ, component, bounds=False, normalized=False):
            arr = np.ascontiguousarray(data, dtype=fmt)
            blob.extend(b"\0" * ((-len(blob)) % 4))
            view = {"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes}
            doc["bufferViews"].append(view)
            blob.extend(arr.tobytes())
            acc = {
                "bufferView": len(doc["bufferViews"]) - 1,
                "componentType": component,
                "count": len(arr),
                "type": typ,
            }
            if bounds:
                acc.update(min=arr.min(axis=0).tolist(), max=arr.max(axis=0).tolist())
            if normalized:
                acc["normalized"] = True
            doc["accessors"].append(acc)
            return len(doc["accessors"]) - 1

        for joint, surfaces in self.parts.items():
            primitives = []
            for finish, pieces in surfaces.items():
                if finish not in finishes:
                    finishes[finish] = len(finishes)
                    mat = {
                        "name": finish,
                        "pbrMetallicRoughness": {
                            "metallicFactor": 0.40 if finish == "alloy" else 0.04,
                            "roughnessFactor": {"alloy": 0.42, "lens": 0.16, "signal": 0.28}.get(finish, 0.72),
                        },
                    }
                    if finish == "signal":
                        mat["extensions"] = {"KHR_materials_unlit": {}}
                        doc["extensionsUsed"] = ["KHR_materials_unlit"]
                    if finish in textured_finishes:
                        mat["pbrMetallicRoughness"]["baseColorTexture"] = {"index": 0}
                    doc["materials"].append(mat)
                positions, normals, colors, uvs, indices = zip(*pieces)
                offsets = np.cumsum([0] + [len(p) for p in positions[:-1]])
                idx = np.concatenate([index + offset for index, offset in zip(indices, offsets)])
                attrs = {
                    "POSITION": accessor(np.concatenate(positions), "<f4", "VEC3", 5126, True),
                    "NORMAL": accessor(np.concatenate(normals), "<f4", "VEC3", 5126),
                    "COLOR_0": accessor(
                        np.rint(np.concatenate(colors) * 255), "u1", "VEC4", 5121, normalized=True
                    ),
                }
                if any(np.any(uv) for uv in uvs):
                    attrs["TEXCOORD_0"] = accessor(np.concatenate(uvs), "<f4", "VEC2", 5126)
                primitives.append(
                    {
                        "attributes": attrs,
                        "indices": accessor(
                            idx,
                            "<u2" if idx.max() < 65536 else "<u4",
                            "SCALAR",
                            5123 if idx.max() < 65536 else 5125,
                        ),
                        "material": finishes[finish],
                    }
                )
            doc["nodes"][0]["children"].append(len(doc["nodes"]))
            doc["nodes"].append(
                {"name": joint, "mesh": len(doc["meshes"]), "translation": self.joints[joint].tolist()}
            )
            doc["meshes"].append({"name": joint, "primitives": primitives})
        if joint_parents:
            nodes = doc["nodes"]
            by_name = {node["name"]: i for i, node in enumerate(nodes)}
            for child, parent in joint_parents.items():
                child_id = by_name[child]
                nodes[0]["children"].remove(child_id)
                nodes[by_name[parent]].setdefault("children", []).append(child_id)
                nodes[child_id]["translation"] = (self.joints[child] - self.joints[parent]).tolist()
        blob.extend(b"\0" * ((-len(blob)) % 4))
        doc["buffers"] = [{"byteLength": len(blob)}]
        header = json.dumps(doc, separators=(",", ":")).encode()
        header += b" " * ((-len(header)) % 4)
        raw = (
            struct.pack("<4sII", b"glTF", 2, 28 + len(header) + len(blob))
            + struct.pack("<I4s", len(header), b"JSON")
            + header
        )
        (DEST / (name + ".glb")).write_bytes(raw + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
