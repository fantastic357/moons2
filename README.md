# MoonS2

**`MoonS2`** (`fantastic357/moons2`) is a pure MoonBit port of **Google's S2 spherical geometry and 64-bit Hilbert-curve spatial indexing library** (ported from Google's Go [`golang/geo`](https://github.com/golang/geo), pinned commit `b8a198b3c3177c46fe561c0de25393107c3e0124`, `Apache-2.0`), extended with **RFC 7946 GeoJSON interoperability**, a **root facade**, and a **CLI tool**.

- **Zero External Dependencies, All Four Backends**: Uses only `moonbitlang/core` with zero FFI. Compiles and passes tests identically on `wasm-gc`, `wasm`, `js`, and `native`.
- **Spherical Geometry on the Unit Sphere S²**:
  - `r1`, `r2`, `r3` (including `BigInt`-backed exact dyadic `PreciseVector`), and `s1` (`Angle`, `ChordAngle`, antimeridian-wrapping `Interval`).
  - `s2`: `Point`, `LatLng`, quadratic cube-face projections (`stuv`), cell `Metric` tables, 64-bit Hilbert `CellID` (levels 0–30, tokens, string repr, edge/vertex/all neighbors), exact-fallback + Simulation-of-Simplicity `predicates`, `EdgeCrosser` & arc distances/clipping, `Cell`, `Cap`, antimeridian-safe `Rect`, `CellUnion` set algebra, `Loop`, `Polyline`, hierarchical multi-loop `Polygon` (shells, holes, nested islands), priority-queue `RegionCoverer` (outer/interior/flood-fill), and sorted `CellIndex`.
- **RFC 7946 GeoJSON Interop (`geojson`)**: Parses `Point`, `LineString`, `Polygon` (with holes), `MultiPolygon`, `Feature`, and `FeatureCollection` into S2 objects with structured `GeoJsonError`, and exports S2 cells, coverings, caps, rectangles (with antimeridian splitting), and polygons back to GeoJSON.
- **Explicit Scope Exclusions**: General snap-rounding boolean mesh construction (`S2Builder`) and the full `S2ShapeIndex` iterator suite are intentionally excluded from `0.1.0` and documented in `project-proposal.md`.

---

## Package Layout

| Package | Targets | Origin & Responsibility |
|---|---|---|
| `fantastic357/moons2` | All targets | Original MoonS2 root facade: ergonomic constructors & re-exports |
| `fantastic357/moons2/r1` | All targets | Ported from `golang/geo/r1`: 1D closed interval algebra |
| `fantastic357/moons2/r2` | All targets | Ported from `golang/geo/r2`: 2D point and axis-aligned rectangle |
| `fantastic357/moons2/r3` | All targets | Ported from `golang/geo/r3`: 3D vectors and `BigInt` exact dyadic `PreciseVector` |
| `fantastic357/moons2/s1` | All targets | Ported from `golang/geo/s1`: `Angle`, `ChordAngle`, circular `Interval` |
| `fantastic357/moons2/s2` | All targets | Ported from `golang/geo/s2`: Hilbert `CellID`, predicates, edges, `Cell`, `Cap`, `Rect`, `CellUnion`, `Loop`, `Polyline`, `Polygon`, `Region`, `RegionCoverer`, `CellIndex` |
| `fantastic357/moons2/geojson` | All targets | Original MoonS2 RFC 7946 GeoJSON bidirectional parser and serializer |
| `fantastic357/moons2/cmd/moons2` | Executable (Native verified) | Original MoonS2 CLI (`cell`, `token`, `neighbors`, `distance`, `cover`, `contains`, `geojson`, `demo`, `bench`) |

---

## Installation

```bash
moon add fantastic357/moons2
```

---

## Quick Start

### 1. LBS Radius Search with 64-bit Hilbert `CellID` & `RegionCoverer`

```mbt check
///|
test "readme: san francisco 5km radius search and geojson export" {
  // Encode San Francisco (37.7749, -122.4194) to a level-30 leaf CellID
  let sf_id = @moons2.cell_id_from_degrees(37.7749, -122.4194)
  assert_eq(sf_id.to_token(), "8085809e8e8d8c61")
  assert_eq(@moons2.cell_id_from_token("8085809e8e8d8c61"), sf_id)

  // Cover a 5 km spherical cap with at most 12 S2 cells (levels 10..15)
  let cap = @moons2.cap_from_degrees_km(37.7749, -122.4194, 5.0)
  let covering = @moons2.cover_region(
    cap,
    min_level=10,
    max_level=15,
    max_cells=12,
  )
  assert_true(covering.length() > 0 && covering.length() <= 12)
  assert_true(covering.contains_cell_id(sf_id))

  // Export the covering as an RFC 7946 GeoJSON FeatureCollection
  let fc = @moons2.cell_union_to_geojson(covering)
  assert_true(fc.contains("\"FeatureCollection\""))
}
```

### 2. Antimeridian (±180° Dateline) Maritime Geofence

```mbt check
///|
test "readme: antimeridian crossing rectangle covering" {
  // Rectangle spanning from 177E eastward across +-180 to 178W
  let pacific = @moons2.rect_from_degrees(-18.5, 177.0, -16.0, -178.0)
  assert_true(pacific.lng.is_inverted())

  let cov = @moons2.cover_region(
    pacific,
    min_level=6,
    max_level=10,
    max_cells=12,
  )
  assert_true(cov.contains_point(@moons2.point_from_degrees(-17.7, 179.9)))
  assert_true(cov.contains_point(@moons2.point_from_degrees(-17.7, -179.5)))
  assert_false(cov.contains_point(@moons2.point_from_degrees(0.0, 0.0)))
}
```

### 3. GeoJSON Multi-Ring Polygon (With Hole) & `CellIndex` Retrieval

```mbt check
///|
test "readme: geojson polygon with hole and cell index lookup" {
  let zone_geojson = "{\"type\":\"Polygon\",\"coordinates\":[[[120,30],[122,30],[122,32],[120,32],[120,30]],[[120.7,30.7],[120.7,31.3],[121.3,31.3],[121.3,30.7],[120.7,30.7]]]}"
  let poly = @moons2.parse_geojson_polygon(zone_geojson)
  assert_eq(poly.num_loops(), 2)
  assert_false(poly.loop_at(0).is_hole())
  assert_true(poly.loop_at(1).is_hole())

  // Exact point-in-polygon respects the interior hole
  let on_ring = @moons2.point_from_degrees(30.2, 120.2)
  let in_hole = @moons2.point_from_degrees(31.0, 121.0)
  assert_true(poly.contains_point(on_ring))
  assert_false(poly.contains_point(in_hole))

  // Index the polygon covering inside CellIndex for O(log N + K) candidate lookup
  let cov = @moons2.cover_region(poly, min_level=6, max_level=12, max_cells=16)
  let index = @moons2.CellIndex::new()
  index.add_cell_union(cov, 101)
  index.build()
  assert_eq(index.intersecting_labels_for_point(on_ring), [101])
}
```

---

## CLI Usage

```bash
# Run the 3 built-in spherical indexing scenarios
moon run --target native cmd/moons2 -- demo

# Compute level-12 CellID & geometry metadata
moon run --target native cmd/moons2 -- cell 37.7749 -122.4194 12

# Decode an S2 token
moon run --target native cmd/moons2 -- token 8085809e8e8d8c61

# List edge and all neighbors
moon run --target native cmd/moons2 -- neighbors 8085809c 13

# Great-circle distance (San Francisco -> Tokyo)
moon run --target native cmd/moons2 -- distance 37.7749 -122.4194 35.6762 139.6503

# Export S2 cell tokens as GeoJSON FeatureCollection
moon run --target native cmd/moons2 -- geojson "8085809c,80858094"

# Run deterministic benchmark
moon run --target native cmd/moons2 -- bench 1000
```

---

## Verification & Differential Testing

- **Cross-Backend Unit & Doc Tests**: Executed across `wasm-gc`, `wasm`, `js`, and `native` (`moon check --deny-warn`, `moon fmt --check`, `moon test`).
- **Independent External Oracles**:
  - `scripts/diff_oracle.py` cross-checks `MoonS2` against Python `s2sphere` across 250 global/polar/cube-corner/antimeridian points (0-bit `CellID` and neighbor mismatches), 100 geodesic distances (max error `4.44e-16` rad), 40 `Cap` and 40 `Rect` outer/interior coverings (2,000 sampled interior points 100% covered, 880 interior cells 100% contained), 30 `CellUnion` set-algebra cases (0 mismatches), and 10 multi-loop GeoJSON polygons.
  - `scripts/diff_oracle_go/` cross-checks `MoonS2` against official Go `github.com/golang/geo/s2` (pinned commit `b8a198b3c3177c46fe561c0de25393107c3e0124`) in GitHub Actions CI.

---

## License & Upstream Attribution

`MoonS2` is licensed under the **Apache License, Version 2.0** (see [`LICENSE`](LICENSE)).

Core packages `r1`, `r2`, `r3`, `s1`, and `s2` are cross-language MoonBit ports derived from Google's Go S2 Geometry Library ([`golang/geo`](https://github.com/golang/geo), commit `b8a198b3c3177c46fe561c0de25393107c3e0124`, Apache-2.0). Full upstream copyright statements, modification notices, and verbatim license texts are preserved in [`NOTICE`](NOTICE), [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md), and [`LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt`](LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt). The `geojson` package, root facade (`moons2.mbt`), and `cmd/moons2` CLI are original MoonS2 additions.
