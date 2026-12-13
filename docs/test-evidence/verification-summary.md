# MoonS2 Verification Summary (`docs/test-evidence/verification-summary.md`)

This document records the measured verification evidence for `MoonS2` (`fantastic357/moons2@0.1.0`), keeping library unit tests, documentation tests, external differential oracle tests, public CI runs, and independent Mooncakes registry consumer tests strictly separated.

---

## 1. Local Toolchain & Format / Static Gate

- **Toolchain**: `moon 0.1.20261126 (ccd306a 2026-11-26)`, `moonc v1.0.0-rc1+3c0520448`, `moonrun 0.1.20261126` (isolated `MOON_HOME`)
- **`moon fmt --check`**: PASS
- **`moon check --deny-warn`**: PASS (0 errors, 0 warnings across all 8 packages)
- **`moon info`**: PASS (all `.mbti` interface files generated and checked into VCS)

---

## 2. Four-Backend Unit & Doc Test Matrix (Local)

Counts are reported strictly separated by category:

| Target | Library Unit Tests (`*_test.mbt`) | Doc Tests (`README.mbt.md`) | Total Executed | Result |
|---|---:|---:|---:|---|
| `wasm-gc` | 30 | 3 | 33 | 33 / 33 PASS |
| `wasm` | 30 | 3 | 33 | 33 / 33 PASS |
| `js` | 30 | 3 | 33 | 33 / 33 PASS |
| `native` | 30 | 3 | 33 | 33 / 33 PASS |

Package breakdown of the 30 library unit tests:
- `r1/interval_test.mbt`: 2 tests
- `r2/rect_test.mbt`: 2 tests
- `r3/r3_test.mbt`: 2 tests (including `BigInt` dyadic `PreciseVector` exact orientation)
- `s1/s1_test.mbt`: 3 tests (including antimeridian-wrapping circular intervals)
- `s2/s2_core_test.mbt`: 9 tests (golden SF `CellID`, cube corner 3 vertex neighbors, exact/SoS collinear predicates, edge intersections, 6-face area = 4π, `Cap`, antimeridian `Rect`, `CellUnion` algebra)
- `s2/s2_shapes_test.mbt`: 5 tests (`RectBounder` latitude extrema, polar/antimeridian `Loop`, self-intersection rejection, `Polyline` interpolation/simplification, multi-loop `Polygon` with hole & nested island)
- `s2/s2_indexing_test.mbt`: 3 tests (`RegionCoverer` outer/interior/`level_mod`/flood-fill, `CellIndex` multi-zone deduplicated queries)
- `geojson/geojson_test.mbt`: 3 tests (RFC 7946 round-trip, hole winding, `CellUnion` FeatureCollection, antimeridian `Rect` split, error rejection)
- `moons2_test.mbt`: 1 end-to-end root facade test

---

## 3. Independent External Differential Oracle (`scripts/diff_oracle.py` vs Python `s2sphere`)

All oracle test inputs are deterministic seeded synthetic & boundary coordinates (seed `20261213`) executed out-of-band against the compiled native release CLI (`cmd/moons2`) and cross-checked against independent Python `s2sphere`:

| Oracle Category | Cases | Measured Outcome |
|---|---:|---|
| Global + boundary `CellID` & `Cell` (6 faces, poles, cube corners, ±180°, levels 0–30) | 250 | **0 / 250** 64-bit `CellID`/token/face/level mismatches; **0 / 250** `edge_neighbors` & `all_neighbors` mismatches; max center error `2.84e-14` deg; `approx_area` rel error `< 1e-12`; `exact_area` rel error `<= 2.36e-8` (bounded by `s2sphere`'s documented 6-digit level-30 precision) |
| Geodesic `LatLng::distance` pairs | 100 | Max error `4.44e-16` rad (2 ULP) |
| `Cap` outer & interior coverings | 40 | `Cap::area` max error `0.0`; **1,000 / 1,000** sampled interior points covered (100% completeness); **400 / 400** interior cells strictly contained; 30 / 40 identical token lists with `s2sphere` (remaining 10 reflect valid heap tie-break orderings) |
| `Rect` outer & interior coverings (incl. 15 antimeridian + 10 polar) | 40 | `Rect::area` max error `0.0`; **1,000 / 1,000** sampled interior points covered (100% completeness); **480 / 480** interior cells strictly contained; 26 / 40 identical token lists with `s2sphere` |
| `CellUnion` set algebra (`normalize`, `union`, `intersection`, `difference`, `leaf_cells_covered`) | 30 | **0 / 30** mismatches (100% exact token-by-token match) |
| Multi-loop GeoJSON `Polygon` containment & coverings (holes, concave, polar, antimeridian) | 10 | **0 / 10** mismatches; 100% outer covering completeness; 0 hole leaks in interior coverings |

---

## 4. Native CLI & Local Package Archive Verification

- **CLI (`cmd/moons2`)**: Verified `demo`, `bench 200`, `cell`, `token`, `neighbors`, `distance`, `geojson`, and `oracle-eval` on compiled native release binary.
- **Package Archive (`fantastic357-moons2-0.1.0.zip`)**:
  - Verified `LICENSE`, `LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt`, `NOTICE`, `THIRD_PARTY_NOTICES.md`, `README.mbt.md`, `README.md`, `moon.mod`, and all packages present.
  - Verified zero private files (`release-local/`, `.github/`, `scripts/`, `submission-proposal.md`, credentials) in archive.
  - Extracted archive to clean directory and verified `moon check --deny-warn` + `moon test --target wasm-gc` PASS.

---

## 5. Public CI, Go `golang/geo` Oracle, & Mooncakes Registry Consumer

*(To be updated with live run URLs, commit SHA, Go `golang/geo/s2` oracle results, and public registry consumer verification immediately after publishing.)*
