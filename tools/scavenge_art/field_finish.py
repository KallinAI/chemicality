"""Bake short-range ambient occlusion into the pigments of an articulated field sculpt."""
import numpy as np
from scipy.ndimage import maximum_filter


def shade_recesses(model):
    # Work in the assembled rest pose so feathers, lids and throat folds cast
    # soft contact shadows onto neighboring pieces without a runtime AO pass.
    sections = [(points + model.joints[joint], normals, colors, indices.reshape(-1, 3))
                for joint, finishes in model.parts.items() for pieces in finishes.values()
                for points, normals, colors, _, indices in pieces]
    points = np.concatenate([p for p, _, _, _ in sections])
    normals = np.concatenate([n for _, n, _, _ in sections])
    spacing = .014
    origin = points.min(axis=0) - .24
    shape = np.ceil((points.max(axis=0) + .24 - origin) / spacing).astype(int) + 1
    occupied = np.zeros(shape, dtype=bool)
    for p, _, _, indices in sections:
        triangles = (p[indices] - origin) / spacing
        lengths = np.linalg.norm(triangles - np.roll(triangles, 1, axis=1), axis=2)
        divisions = np.maximum(1, np.ceil(lengths.max(axis=1)).astype(int))
        for n in np.unique(divisions):
            a, b, c = triangles[divisions == n].transpose(1, 0, 2)
            for i in range(n + 1):
                v = np.arange(n + 1 - i) / n
                samples = (a + (b-a)*i/n)[:, None] + (c-a)[:, None] * v[:, None]
                occupied[tuple(np.rint(samples).astype(int).reshape(-1, 3).T)] = True
    occupied = maximum_filter(occupied, size=2)
    base = (points + normals * .027 - origin) / spacing
    ambient = np.zeros(len(points))
    weights = np.zeros(len(points))
    for i in range(40):
        h = 2 * (i+.5)/40 - 1
        angle = i * 2.399963
        ray = np.array([np.sqrt(1-h*h)*np.cos(angle), h, np.sqrt(1-h*h)*np.sin(angle)])
        weight = np.maximum(0, normals @ ray)
        visibility = np.ones(len(points))
        for d in (.018,.036,.058,.085,.12,.16,.205):
            cell = np.rint(base + ray*d/spacing).astype(int)
            blocked = occupied[tuple(cell.T)]
            visibility[blocked] = np.minimum(visibility[blocked], .22 + .71*d/.205)
        ambient += visibility * weight
        weights += weight
    factor = np.clip(ambient / np.maximum(weights, 1e-6), .38, 1)
    offset = 0
    for p, _, colors, _ in sections:
        colors[:, :3] *= factor[offset:offset+len(p), None] ** 1.65
        offset += len(p)


def save_field_sculpt(model, name, *, joint_parents=None, signal=.84):
    """Encode the field shader finishes and bake the assembled rest-pose shadows."""
    finish_u = {"matte": .125, "alloy": .36, "lens": .50, "signal": .875}
    for finishes in model.parts.values():
        for finish, pieces in finishes.items():
            for _, _, _, uv, _ in pieces:
                uv[:, 0] = finish_u[finish]
                if finish == "signal":
                    uv[:, 1] = np.maximum(uv[:, 1], signal)
    shade_recesses(model)
    model.save("wild-" + name, joint_parents=joint_parents)
