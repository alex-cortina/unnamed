"""Apply the reviewed Blender waist patch to the exact runtime GLB buffers only."""
import hashlib
import json
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent
source = ROOT / "runtime-original.glb"
patch = np.load(ROOT / "geometry-patch.npz")
data = source.read_bytes()
json_length = struct.unpack_from("<I", data, 12)[0]
doc = json.loads(data[20:20 + json_length])
binary_offset = 28 + json_length
out = bytearray(data)


def accessor(index):
    a = doc["accessors"][index]
    view = doc["bufferViews"][a["bufferView"]]
    dtype = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "<u1"}[a["componentType"]]
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    assert "byteStride" not in view
    offset = binary_offset + view.get("byteOffset", 0) + a.get("byteOffset", 0)
    array = np.frombuffer(data, dtype=dtype, count=a["count"] * width, offset=offset).reshape(-1, width)
    return array, offset


primitive = doc["meshes"][0]["primitives"][0]
attributes = primitive["attributes"]
position, position_offset = accessor(attributes["POSITION"])
normal, normal_offset = accessor(attributes["NORMAL"])
uv, _ = accessor(attributes["TEXCOORD_0"])
triangles, _ = accessor(primitive["indices"])
triangles = triangles.reshape(-1, 3)


def to_gltf(values):
    return values[:, [0, 2, 1]] * np.array([1, 1, -1])


assert len(position) == len(patch["xyz"])
assert np.max(np.linalg.norm(position - to_gltf(patch["xyz"]), axis=1)) < 0.000004
assert np.max(np.abs(uv - (patch["uv"] * [1, -1] + [0, 1]))) < 0.000001
delta = to_gltf(patch["out"] - patch["xyz"])
moved = np.linalg.norm(delta, axis=1) > 0.0000001
changed_ids = np.nonzero(moved)[0]
assert len(changed_ids) > 0
positions_out = position.copy()
positions_out[moved] = (position[moved] + delta[moved]).astype("<f4")
# This local edit must leave the global bounds unchanged, preserving the JSON too.
assert np.array_equal(positions_out.min(axis=0), position.min(axis=0))
assert np.array_equal(positions_out.max(axis=0), position.max(axis=0))

# Rotate the authored normals by the local geometric normal change. Replacing
# them with Blender's raw vertex normals would discard custom smoothing at the
# GLB's split seams. Adjacent unmoved vertices need updating when a face moved.
affected_faces = moved[triangles].any(axis=1)
normal_ids = np.unique(triangles[affected_faces])


def geometric_normals(points):
    faces = np.cross(points[triangles[:, 1]] - points[triangles[:, 0]],
                     points[triangles[:, 2]] - points[triangles[:, 0]])
    result = np.zeros_like(points, dtype=np.float64)
    for corner in range(3):
        np.add.at(result, triangles[:, corner], faces)
    lengths = np.linalg.norm(result, axis=1)
    valid = lengths > 1e-12
    result[valid] /= lengths[valid, None]
    return result, valid


old_geometric, old_valid = geometric_normals(position)
new_geometric, new_valid = geometric_normals(positions_out)
normals_out = normal.copy()
for index in normal_ids:
    if not old_valid[index] or not new_valid[index]:
        continue
    previous, current = old_geometric[index], new_geometric[index]
    axis = np.cross(previous, current)
    cosine = np.clip(np.dot(previous, current), -1.0, 1.0)
    authored = normal[index].astype(np.float64)
    if cosine > -0.999999:
        transformed = authored + np.cross(axis, authored) + np.cross(axis, np.cross(axis, authored)) / (1.0 + cosine)
    else:
        axis = np.cross(previous, [1.0, 0.0, 0.0])
        if np.linalg.norm(axis) < 1e-6:
            axis = np.cross(previous, [0.0, 1.0, 0.0])
        axis /= np.linalg.norm(axis)
        transformed = 2.0 * axis * np.dot(axis, authored) - authored
    normals_out[index] = transformed / np.linalg.norm(transformed)
assert np.isfinite(positions_out).all() and np.isfinite(normals_out).all()
assert np.max(np.abs(np.linalg.norm(normals_out[normal_ids], axis=1) - 1.0)) < 0.00001
for index in changed_ids:
    start = position_offset + int(index) * 12
    out[start:start + 12] = positions_out[index].tobytes()
for index in normal_ids:
    start = normal_offset + int(index) * 12
    out[start:start + 12] = normals_out[index].tobytes()

before = np.frombuffer(data, dtype=np.uint8)
after = np.frombuffer(out, dtype=np.uint8)
changed_bytes = np.nonzero(before != after)[0]
allowed = np.zeros(len(data), dtype=bool)
for offset, ids in [(position_offset, changed_ids), (normal_offset, normal_ids)]:
    for index in ids:
        start = offset + int(index) * 12
        allowed[start:start + 12] = True
assert allowed[changed_bytes].all()
assert out[:binary_offset] == data[:binary_offset]
destination = ROOT / "geometry-candidate.glb"
destination.write_bytes(out)
report = {
    "source": str(source),
    "candidate": str(destination),
    "source_sha256": hashlib.sha256(data).hexdigest(),
    "candidate_sha256": hashlib.sha256(out).hexdigest(),
    "position_vertices_changed": len(changed_ids),
    "normal_vertices_updated": len(normal_ids),
    "max_vertex_displacement_m": float(np.linalg.norm(delta[moved], axis=1).max()),
    "changed_rest_bounds_gltf_min": position[moved].min(axis=0).tolist(),
    "changed_rest_bounds_gltf_max": position[moved].max(axis=0).tolist(),
    "changed_byte_count": len(changed_bytes),
    "only_position_and_local_normal_bytes_changed": True,
    "json_rig_animation_textures_uvs_weights_indices_byte_identical": True,
    "file_size_unchanged": len(out) == len(data),
    "tangents_present": "TANGENT" in attributes,
    "normal_method": "Rotate existing authored normals by the local area-weighted geometric normal change; retain source custom smoothing.",
}
(ROOT / "binary-patch-report.json").write_text(json.dumps(report, indent=2) + "\n")
print(json.dumps(report, indent=2))
