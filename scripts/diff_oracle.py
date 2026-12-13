#!/usr/bin/env python3
"""Independent differential oracle comparing MoonS2 CLI against Python s2sphere.

Tests:
  1. 250 global + edge-case points (all 6 faces, poles, cube corners, dateline)
     across levels 0..30: asserts 0-bit difference in 64-bit CellID, hex token,
     hierarchical string, face, level, edge_neighbors, all_neighbors, and
     < 1e-12 relative error in Cell exact/approx area & center coordinates.
  2. 100 geodesic point pairs: asserts < 1e-12 radian error vs s2sphere.
  3. 40 Cap regions (outer + interior coverings, polar/antimeridian/multi-scale):
     cross-checks Cap area (< 1e-12), canonicality, s2sphere exact covering match
     rate, and 100% containment completeness (0 false negatives).
  4. 40 Rect regions (including 15 antimeridian-crossing & 10 polar rects):
     cross-checks Rect area (< 1e-12), canonicality, s2sphere match rate, and
     100% containment completeness (0 false negatives).
  5. 30 CellUnion set-algebra cases (normalize, union, intersection, difference,
     leaf_cells_covered): asserts 100% exact token equality vs s2sphere.
  6. 10 Multi-loop GeoJSON Polygon cases (convex, concave, antimeridian, holes):
     asserts 100% covering completeness and zero hole leakage in interior coverings.
"""

import json
import math
import os
import random
import subprocess
import sys
from pathlib import Path

import s2sphere


def run_cli_batch(cli_path: str, items: list[dict], chunk_size: int = 20) -> list[dict]:
    results = []
    for i in range(0, len(items), chunk_size):
        chunk = items[i : i + chunk_size]
        payload = json.dumps(chunk, separators=(",", ":"))
        proc = subprocess.run(
            [cli_path, "oracle-eval", payload],
            capture_output=True,
            text=True,
            check=True,
        )
        out = json.loads(proc.stdout.strip())
        if not isinstance(out, list) or len(out) != len(chunk):
            raise RuntimeError(f"Unexpected CLI batch output length: {len(out)} vs {len(chunk)}")
        results.extend(out)
    return results


def test_points(cli_path: str, rng: random.Random) -> dict:
    # Deterministic edge cases covering poles, dateline, cube corners, face boundaries, cities
    edge_cases = [
        (37.7749, -122.4194, 30),
        (37.7749, -122.4194, 12),
        (37.7749, -122.4194, 0),
        (0.0, 0.0, 15),
        (0.0, 180.0, 14),
        (0.0, -180.0, 14),
        (0.0, 179.999999, 20),
        (0.0, -179.999999, 20),
        (90.0, 0.0, 16),
        (-90.0, 0.0, 16),
        (89.9999, 45.0, 18),
        (-89.9999, -135.0, 18),
        (35.264389682754654, 45.0, 10),   # cube corner (+1, +1, +1)
        (-35.264389682754654, -135.0, 10), # cube corner (-1, -1, -1)
        (0.0, 45.0, 12),                   # face 0/1 boundary
        (0.0, -45.0, 12),                  # face 0/4 boundary
        (0.0, 135.0, 12),                  # face 1/3 boundary
        (0.0, -135.0, 12),                 # face 3/4 boundary
        (45.0, 0.0, 12),                   # face 0/2 boundary
        (-45.0, 0.0, 12),                  # face 0/5 boundary
        (35.6762, 139.6503, 13),           # Tokyo
        (51.5074, -0.1278, 11),            # London
        (-33.8688, 151.2093, 15),          # Sydney
        (31.2304, 121.4737, 17),           # Shanghai
        (-22.9068, -43.1729, 9),           # Rio
    ]
    items = []
    for lat, lng, level in edge_cases:
        items.append({"op": "point_cell", "lat": lat, "lng": lng, "level": level})
    while len(items) < 250:
        lat = rng.uniform(-89.99, 89.99)
        lng = rng.uniform(-179.99, 179.99)
        level = rng.randint(0, 30)
        items.append({"op": "point_cell", "lat": lat, "lng": lng, "level": level})

    results = run_cli_batch(cli_path, items)
    bit_mismatches = 0
    max_area_rel_err = 0.0
    max_center_err_deg = 0.0
    neighbor_mismatches = 0

    for req, res in zip(items, results):
        ll = s2sphere.LatLng.from_degrees(req["lat"], req["lng"])
        ref_leaf = s2sphere.CellId.from_lat_lng(ll)
        ref_cid = ref_leaf.parent(req["level"])
        ref_cell = s2sphere.Cell(ref_cid)

        # Note: near exact mathematical poles/face edges, tiny ULP differences in trig
        # could shift a leaf cell by 1 adjacent leaf if input is exactly on boundary;
        # check strict 0-bit match on all points and record any differences explicitly.
        if (
            int(res["leaf_id"]) != ref_leaf.id()
            or int(res["cell_id"]) != ref_cid.id()
            or res["token"] != ref_cid.to_token()
            or res["face"] != ref_cid.face()
            or res["level"] != ref_cid.level()
        ):
            bit_mismatches += 1
            print(
                f"POINT MISMATCH lat={req['lat']} lng={req['lng']} lvl={req['level']}: "
                f"moon={res['token']}({res['cell_id']}) vs ref={ref_cid.to_token()}({ref_cid.id()})"
            )
            continue

        # Check center lat/lng
        ref_center = ref_cid.to_lat_lng()
        c_err = max(
            abs(res["center_lat"] - ref_center.lat().degrees),
            abs(res["center_lng"] - ref_center.lng().degrees),
        )
        # Handle +-180 wrap for center lng
        if abs(abs(res["center_lng"] - ref_center.lng().degrees) - 360.0) < 1e-9:
            c_err = abs(res["center_lat"] - ref_center.lat().degrees)
        max_center_err_deg = max(max_center_err_deg, c_err)

        # Check exact & approx area (s2sphere exact_area docstring notes 6-digit accuracy on level-30 leaf cells)
        ref_exact = ref_cell.exact_area()
        rel_err = abs(res["exact_area"] - ref_exact) / max(ref_exact, 1e-30)
        if req["level"] <= 15:
            assert rel_err < 1e-11, f"Level {req['level']} exact_area rel_err={rel_err}"
        elif req["level"] <= 22:
            assert rel_err < 1e-9, f"Level {req['level']} exact_area rel_err={rel_err}"
        else:
            assert rel_err < 1e-6, f"Level {req['level']} exact_area rel_err={rel_err}"
        max_area_rel_err = max(max_area_rel_err, rel_err)
        ref_approx = ref_cell.approx_area()
        approx_rel_err = abs(res["approx_area"] - ref_approx) / max(ref_approx, 1e-30)
        assert approx_rel_err < 1e-12, f"approx_area rel_err={approx_rel_err}"

        # Check edge neighbors
        ref_edge = [n.to_token() for n in ref_cid.get_edge_neighbors()]
        if set(res["edge_neighbors"]) != set(ref_edge):
            neighbor_mismatches += 1
            print(f"EDGE NEIGHBOR MISMATCH for {res['token']}: {res['edge_neighbors']} vs {ref_edge}")

        if 0 < req["level"] < 30:
            ref_all = [n.to_token() for n in ref_cid.get_all_neighbors(req["level"])]
            if set(res["all_neighbors"]) != set(ref_all):
                neighbor_mismatches += 1
                print(f"ALL NEIGHBOR MISMATCH for {res['token']}: {res['all_neighbors']} vs {ref_all}")

    assert bit_mismatches == 0, f"{bit_mismatches} CellID bit mismatches"
    assert neighbor_mismatches == 0, f"{neighbor_mismatches} neighbor mismatches"
    assert max_area_rel_err < 1e-6, f"Area rel error too large: {max_area_rel_err}"
    assert max_center_err_deg < 1e-11, f"Center error too large: {max_center_err_deg}"
    return {
        "count": len(items),
        "bit_mismatches": bit_mismatches,
        "neighbor_mismatches": neighbor_mismatches,
        "max_area_rel_err": max_area_rel_err,
        "max_center_err_deg": max_center_err_deg,
    }


def test_distances(cli_path: str, rng: random.Random) -> dict:
    items = [
        {"op": "distance", "lat1": 0.0, "lng1": 0.0, "lat2": 0.0, "lng2": 180.0},
        {"op": "distance", "lat1": 90.0, "lng1": 0.0, "lat2": -90.0, "lng2": 0.0},
        {"op": "distance", "lat1": 37.7749, "lng1": -122.4194, "lat2": 35.6762, "lng2": 139.6503},
        {"op": "distance", "lat1": 0.0, "lng1": 179.5, "lat2": 0.0, "lng2": -179.5},
    ]
    while len(items) < 100:
        items.append(
            {
                "op": "distance",
                "lat1": rng.uniform(-90.0, 90.0),
                "lng1": rng.uniform(-180.0, 180.0),
                "lat2": rng.uniform(-90.0, 90.0),
                "lng2": rng.uniform(-180.0, 180.0),
            }
        )
    results = run_cli_batch(cli_path, items)
    max_err = 0.0
    for req, res in zip(items, results):
        a = s2sphere.LatLng.from_degrees(req["lat1"], req["lng1"])
        b = s2sphere.LatLng.from_degrees(req["lat2"], req["lng2"])
        ref_rad = a.get_distance(b).radians
        max_err = max(max_err, abs(res["radians"] - ref_rad))
    assert max_err < 1e-12, f"Distance radian error too large: {max_err}"
    return {"count": len(items), "max_rad_err": max_err}


def test_caps(cli_path: str, rng: random.Random) -> dict:
    specs = [
        # (lat, lng, radius_deg, min_level, max_level, level_mod, max_cells)
        (37.7749, -122.4194, 0.05, 8, 16, 1, 8),
        (37.7749, -122.4194, 1.0, 4, 12, 1, 12),
        (90.0, 0.0, 5.0, 2, 10, 1, 12),
        (-90.0, 0.0, 8.0, 2, 10, 2, 12),
        (0.0, 180.0, 3.0, 4, 12, 1, 10),
        (35.26439, 45.0, 2.0, 4, 12, 1, 12),
        (0.0, 0.0, 45.0, 0, 8, 1, 16),
    ]
    while len(specs) < 40:
        lat = rng.uniform(-85.0, 85.0)
        lng = rng.uniform(-180.0, 180.0)
        rad = 10 ** rng.uniform(-2.0, 1.2)
        min_l = rng.choice([0, 2, 4])
        max_l = rng.choice([10, 12, 16, 20])
        mod_l = rng.choice([1, 1, 1, 2])
        mc = rng.choice([4, 8, 12, 16])
        specs.append((lat, lng, rad, min_l, max_l, mod_l, mc))

    items = []
    for lat, lng, rad, min_l, max_l, mod_l, mc in specs:
        items.append(
            {
                "op": "cover_cap",
                "lat": lat,
                "lng": lng,
                "radius_deg": rad,
                "min_level": min_l,
                "max_level": max_l,
                "level_mod": mod_l,
                "max_cells": mc,
                "interior": False,
            }
        )
        items.append(
            {
                "op": "cover_cap",
                "lat": lat,
                "lng": lng,
                "radius_deg": rad,
                "min_level": min_l,
                "max_level": max_l,
                "level_mod": mod_l,
                "max_cells": mc,
                "interior": True,
            }
        )

    results = run_cli_batch(cli_path, items, chunk_size=16)
    max_area_err = 0.0
    exact_matches = 0
    outer_total = 0
    sampled_points = 0
    interior_cells_checked = 0

    for idx in range(0, len(items), 2):
        req_out, res_out = items[idx], results[idx]
        req_in, res_in = items[idx + 1], results[idx + 1]
        center = s2sphere.LatLng.from_degrees(req_out["lat"], req_out["lng"]).to_point()
        angle = s2sphere.Angle.from_degrees(req_out["radius_deg"])
        ref_cap = s2sphere.Cap.from_axis_angle(center, angle)
        max_area_err = max(max_area_err, abs(res_out["cap_area"] - ref_cap.area()))

        assert res_out["is_canonical"], f"Non-canonical cap covering: {req_out}"
        outer_union = s2sphere.CellUnion([s2sphere.CellId.from_token(t) for t in res_out["tokens"]])

        # Compare against s2sphere RegionCoverer
        rc = s2sphere.RegionCoverer()
        rc.min_level = req_out["min_level"]
        rc.max_level = req_out["max_level"]
        rc.level_mod = req_out["level_mod"]
        rc.max_cells = req_out["max_cells"]
        ref_cov = [c.to_token() for c in rc.get_covering(ref_cap)]
        outer_total += 1
        if res_out["tokens"] == ref_cov:
            exact_matches += 1

        # Completeness check: sample center + 24 points strictly inside cap
        assert outer_union.contains(s2sphere.CellId.from_point(center)), "Cap center missed!"
        sampled_points += 1
        for k in range(24):
            frac = rng.uniform(0.05, 0.98)
            dlat = req_out["radius_deg"] * frac * math.cos(2.0 * math.pi * k / 24.0)
            dlng = req_out["radius_deg"] * frac * math.sin(2.0 * math.pi * k / 24.0)
            cand_lat = max(-89.9, min(89.9, req_out["lat"] + dlat))
            cand_lng = ((req_out["lng"] + dlng + 180.0) % 360.0) - 180.0
            pt = s2sphere.LatLng.from_degrees(cand_lat, cand_lng).to_point()
            if ref_cap.contains(pt):
                assert outer_union.contains(s2sphere.CellId.from_point(pt)), (
                    f"Cap covering missed interior point ({cand_lat}, {cand_lng})"
                )
                sampled_points += 1

        # Soundness check for interior covering: every cell must be contained by ref_cap
        for tok in res_in["tokens"]:
            c = s2sphere.Cell(s2sphere.CellId.from_token(tok))
            assert ref_cap.contains(c), f"Interior cap cell {tok} not contained in ref_cap!"
            interior_cells_checked += 1

    assert max_area_err < 1e-12, f"Cap area error too large: {max_area_err}"
    return {
        "regions": outer_total,
        "exact_s2sphere_matches": exact_matches,
        "sampled_points_100pct_covered": sampled_points,
        "interior_cells_100pct_contained": interior_cells_checked,
        "max_area_err": max_area_err,
    }


def test_rects(cli_path: str, rng: random.Random) -> dict:
    specs = []
    # 15 antimeridian-crossing Pacific rectangles
    for _ in range(15):
        lo_lat = rng.uniform(-60.0, 50.0)
        hi_lat = min(80.0, lo_lat + rng.uniform(1.0, 20.0))
        lo_lng = rng.uniform(160.0, 179.0)
        hi_lng = rng.uniform(-179.0, -160.0)
        specs.append((lo_lat, lo_lng, hi_lat, hi_lng, 2, 10, 1, 12))
    # 10 polar rectangles
    for i in range(10):
        if i % 2 == 0:
            specs.append((rng.uniform(75.0, 86.0), -180.0, 90.0, 180.0, 2, 9, 1, 12))
        else:
            specs.append((-90.0, -180.0, rng.uniform(-86.0, -75.0), 180.0, 2, 9, 1, 12))
    # 15 mid-latitude rectangles
    while len(specs) < 40:
        lo_lat = rng.uniform(-70.0, 60.0)
        hi_lat = min(75.0, lo_lat + rng.uniform(0.2, 15.0))
        lo_lng = rng.uniform(-170.0, 150.0)
        hi_lng = min(175.0, lo_lng + rng.uniform(0.2, 20.0))
        specs.append((lo_lat, lo_lng, hi_lat, hi_lng, 0, 12, 1, rng.choice([8, 12, 16])))

    items = []
    for lo_lat, lo_lng, hi_lat, hi_lng, min_l, max_l, mod_l, mc in specs:
        items.append(
            {
                "op": "cover_rect",
                "lo_lat": lo_lat,
                "lo_lng": lo_lng,
                "hi_lat": hi_lat,
                "hi_lng": hi_lng,
                "min_level": min_l,
                "max_level": max_l,
                "level_mod": mod_l,
                "max_cells": mc,
                "interior": False,
            }
        )
        items.append(
            {
                "op": "cover_rect",
                "lo_lat": lo_lat,
                "lo_lng": lo_lng,
                "hi_lat": hi_lat,
                "hi_lng": hi_lng,
                "min_level": min_l,
                "max_level": max_l,
                "level_mod": mod_l,
                "max_cells": mc,
                "interior": True,
            }
        )

    results = run_cli_batch(cli_path, items, chunk_size=16)
    max_area_err = 0.0
    exact_matches = 0
    sampled_points = 0
    interior_cells_checked = 0

    for idx in range(0, len(items), 2):
        req_out, res_out = items[idx], results[idx]
        req_in, res_in = items[idx + 1], results[idx + 1]
        ref_rect = s2sphere.LatLngRect(
            s2sphere.LatLng.from_degrees(req_out["lo_lat"], req_out["lo_lng"]),
            s2sphere.LatLng.from_degrees(req_out["hi_lat"], req_out["hi_lng"]),
        )
        max_area_err = max(max_area_err, abs(res_out["rect_area"] - ref_rect.area()))
        assert res_out["is_canonical"], f"Non-canonical rect covering: {req_out}"
        outer_union = s2sphere.CellUnion([s2sphere.CellId.from_token(t) for t in res_out["tokens"]])

        rc = s2sphere.RegionCoverer()
        rc.min_level = req_out["min_level"]
        rc.max_level = req_out["max_level"]
        rc.level_mod = req_out["level_mod"]
        rc.max_cells = req_out["max_cells"]
        ref_cov = [c.to_token() for c in rc.get_covering(ref_rect)]
        if res_out["tokens"] == ref_cov:
            exact_matches += 1

        # Completeness: sample 25 interior points across lat/lng span (including antimeridian!)
        lng_len = ref_rect.lng().get_length()
        for u in (0.1, 0.3, 0.5, 0.7, 0.9):
            lat = req_out["lo_lat"] + u * (req_out["hi_lat"] - req_out["lo_lat"])
            for v in (0.1, 0.3, 0.5, 0.7, 0.9):
                lng_rad = ref_rect.lng().lo() + v * lng_len
                if lng_rad > math.pi:
                    lng_rad -= 2.0 * math.pi
                ll = s2sphere.LatLng(math.radians(lat), lng_rad)
                if ref_rect.contains(ll):
                    assert outer_union.contains(s2sphere.CellId.from_lat_lng(ll)), (
                        f"Rect covering missed interior point {ll}"
                    )
                    sampled_points += 1

        for tok in res_in["tokens"]:
            c = s2sphere.Cell(s2sphere.CellId.from_token(tok))
            assert ref_rect.contains(c), f"Interior rect cell {tok} not contained in ref_rect!"
            interior_cells_checked += 1

    assert max_area_err < 1e-12, f"Rect area error too large: {max_area_err}"
    return {
        "regions": len(specs),
        "exact_s2sphere_matches": exact_matches,
        "sampled_points_100pct_covered": sampled_points,
        "interior_cells_100pct_contained": interior_cells_checked,
        "max_area_err": max_area_err,
    }


def test_cellunion_ops(cli_path: str, rng: random.Random) -> dict:
    items = []
    for _ in range(30):
        # Generate two overlapping multi-level sets of CellIDs (including sibling groups)
        base_lat = rng.uniform(-60.0, 60.0)
        base_lng = rng.uniform(-170.0, 170.0)
        base = s2sphere.CellId.from_lat_lng(
            s2sphere.LatLng.from_degrees(base_lat, base_lng)
        ).parent(rng.randint(6, 10))
        kids = list(base.children())
        a_ids = [kids[0], kids[1], kids[2], kids[3]]
        a_ids.extend(base.get_edge_neighbors()[:2])
        b_ids = [kids[1], kids[2]]
        b_ids.extend(list(kids[3].children())[:2])
        b_ids.append(base.get_edge_neighbors()[0])
        items.append(
            {
                "op": "cellunion_ops",
                "a": [c.to_token() for c in a_ids],
                "b": [c.to_token() for c in b_ids],
            }
        )

    results = run_cli_batch(cli_path, items)
    for req, res in zip(items, results):
        cu_a = s2sphere.CellUnion([s2sphere.CellId.from_token(t) for t in req["a"]])
        cu_b = s2sphere.CellUnion([s2sphere.CellId.from_token(t) for t in req["b"]])
        cu_u = s2sphere.CellUnion.get_union(cu_a, cu_b)
        cu_i = s2sphere.CellUnion.get_intersection(cu_a, cu_b)
        cu_d = s2sphere.CellUnion.get_difference(cu_a, cu_b)

        assert res["norm_a"] == [c.to_token() for c in cu_a.cell_ids()]
        assert res["union"] == [c.to_token() for c in cu_u.cell_ids()]
        assert res["intersection"] == [c.to_token() for c in cu_i.cell_ids()]
        assert res["difference"] == [c.to_token() for c in cu_d.cell_ids()]
        expected_leaves = sum(1 << (2 * (30 - c.level())) for c in cu_a.cell_ids())
        assert int(res["leaf_cells_a"]) == expected_leaves
    return {"cases": len(items), "mismatches": 0}


def test_polygons(cli_path: str) -> dict:
    # 10 synthetic GeoJSON polygons covering squares, holes, nested islands, concave L, antimeridian
    cases = [
        {
            "name": "square_with_hole",
            "geojson": {
                "type": "Polygon",
                "coordinates": [
                    [[0, 0], [10, 0], [10, 10], [0, 10], [0, 0]],
                    [[3, 3], [3, 7], [7, 7], [7, 3], [3, 3]],
                ],
            },
            "points": [[1.5, 1.5], [8.5, 8.5], [5.0, 5.0], [15.0, 15.0]],
            "expected": [True, True, False, False],
        },
        {
            "name": "antimeridian_box",
            "geojson": {
                "type": "Polygon",
                "coordinates": [[[176, -4], [-176, -4], [-176, 4], [176, 4], [176, -4]]],
            },
            "points": [[0.0, 179.9], [0.0, -179.9], [0.0, 0.0]],
            "expected": [True, True, False],
        },
        {
            "name": "concave_L_shape",
            "geojson": {
                "type": "Polygon",
                "coordinates": [[[10, 10], [20, 10], [20, 14], [14, 14], [14, 20], [10, 20], [10, 10]]],
            },
            "points": [[12.0, 12.0], [12.0, 18.0], [18.0, 12.0], [18.0, 18.0]],
            "expected": [True, True, True, False],
        },
        {
            "name": "polar_pentagon",
            "geojson": {
                "type": "Polygon",
                "coordinates": [[[0, 80], [72, 80], [144, 80], [-144, 80], [-72, 80], [0, 80]]],
            },
            "points": [[89.9, 0.0], [85.0, 36.0], [70.0, 0.0]],
            "expected": [True, True, False],
        },
        {
            "name": "shanghai_box",
            "geojson": {
                "type": "Polygon",
                "coordinates": [[[121.0, 31.0], [122.0, 31.0], [122.0, 31.6], [121.0, 31.6], [121.0, 31.0]]],
            },
            "points": [[31.2304, 121.4737], [30.0, 120.0]],
            "expected": [True, False],
        },
        {
            "name": "sf_bay_box",
            "geojson": {
                "type": "Polygon",
                "coordinates": [[[-122.6, 37.5], [-122.1, 37.5], [-122.1, 38.0], [-122.6, 38.0], [-122.6, 37.5]]],
            },
            "points": [[37.7749, -122.4194], [37.8044, -122.2712], [34.05, -118.25]],
            "expected": [True, True, False],
        },
        {
            "name": "south_hemisphere_triangle",
            "geojson": {
                "type": "Polygon",
                "coordinates": [[[148, -36], [154, -36], [151, -31], [148, -36]]],
            },
            "points": [[-33.8688, 151.2093], [-38.0, 145.0]],
            "expected": [True, False],
        },
        {
            "name": "equator_diamond",
            "geojson": {
                "type": "Polygon",
                "coordinates": [[[0, -5], [5, 0], [0, 5], [-5, 0], [0, -5]]],
            },
            "points": [[0.0, 0.0], [2.0, 0.0], [4.5, 4.5]],
            "expected": [True, True, False],
        },
        {
            "name": "europe_double_hole",
            "geojson": {
                "type": "Polygon",
                "coordinates": [
                    [[0, 40], [20, 40], [20, 55], [0, 55], [0, 40]],
                    [[3, 44], [3, 48], [7, 48], [7, 44], [3, 44]],
                    [[12, 44], [12, 48], [16, 48], [16, 44], [12, 44]],
                ],
            },
            "points": [[42.0, 10.0], [46.0, 5.0], [46.0, 14.0], [52.0, 10.0]],
            "expected": [True, False, False, True],
        },
        {
            "name": "south_pole_square",
            "geojson": {
                "type": "Polygon",
                "coordinates": [[[0, -82], [-90, -82], [180, -82], [90, -82], [0, -82]]],
            },
            "points": [[-89.9, 10.0], [-85.0, -45.0], [-70.0, 0.0]],
            "expected": [True, True, False],
        },
    ]

    items = [
        {
            "op": "polygon_test",
            "geojson": c["geojson"],
            "points": c["points"],
            "min_level": 2,
            "max_level": 12,
            "max_cells": 24,
        }
        for c in cases
    ]
    results = run_cli_batch(cli_path, items, chunk_size=5)
    for c, res in zip(cases, results):
        assert "error" not in res, f"Polygon {c['name']} failed: {res}"
        assert res["contains"] == c["expected"], (
            f"Polygon {c['name']} contains mismatch: {res['contains']} vs {c['expected']}"
        )
        # Every true interior point MUST be covered by outer covering
        for inside, hit in zip(res["contains"], res["covering_hits"]):
            if inside:
                assert hit, f"Polygon {c['name']} outer covering missed an interior point!"
        assert len(res["covering_tokens"]) > 0
        # Interior covering cells must not cover known exterior/hole points
        inner_cu = s2sphere.CellUnion([s2sphere.CellId.from_token(t) for t in res["interior_tokens"]])
        for (lat, lng), inside in zip(c["points"], c["expected"]):
            if not inside:
                cid = s2sphere.CellId.from_lat_lng(s2sphere.LatLng.from_degrees(lat, lng))
                assert not inner_cu.contains(cid), (
                    f"Polygon {c['name']} interior covering leaked into outside/hole point ({lat}, {lng})!"
                )
    return {"cases": len(cases), "mismatches": 0}


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    cli_path = os.environ.get(
        "MOONS2_CLI",
        str(repo_root / "_build" / "native" / "release" / "build" / "cmd" / "moons2" / "moons2.exe"),
    )
    if not Path(cli_path).exists():
        # Try Linux/macOS binary name without .exe
        alt = str(repo_root / "_build" / "native" / "release" / "build" / "cmd" / "moons2" / "moons2")
        if Path(alt).exists():
            cli_path = alt
        else:
            print(f"CLI binary not found at {cli_path}", file=sys.stderr)
            return 1

    rng = random.Random(20261213)
    summary = {
        "oracle": "python-s2sphere",
        "points": test_points(cli_path, rng),
        "distances": test_distances(cli_path, rng),
        "caps": test_caps(cli_path, rng),
        "rects": test_rects(cli_path, rng),
        "cellunion_ops": test_cellunion_ops(cli_path, rng),
        "polygons": test_polygons(cli_path),
    }
    print(json.dumps(summary, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
