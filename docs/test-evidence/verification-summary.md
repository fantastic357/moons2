# MoonS2 Verification Summary (`docs/test-evidence/verification-summary.md`)

- **Package**: `fantastic357/moons2@0.1.0`
- **Repository**: https://github.com/fantastic357/moons2 (default branch `main`)
- **Verified Release Commit**: `9f76fea338e872126ade043bd4146479792b9984` (tag `v0.1.0`)
- **Date**: `2026-12-14`

Library unit tests, documentation tests, external differential oracle suites, public CI runs, and independent public registry consumer tests are reported strictly separately below.

---

## 1. Local Toolchain & Codebase Metrics

- **Local Toolchain**: `moon 0.1.20261126 (ccd306a 2026-11-26)`, `moonc v1.0.0-rc1+3c0520448`, `moonrun 0.1.20261126` (isolated `MOON_HOME`)
- **Format & Static Gate**: `moon fmt --check` PASS; `moon check --deny-warn` PASS (0 warnings, 0 errors); `moon info` PASS
- **MoonBit Source Breakdown** (excluding `.git/`, `_build/`, `release-local/`, `scripts/`):
  - Library implementation (`r1`, `r2`, `r3`, `s1`, `s2`, `geojson`, root facade): **11,268** physical lines / **8,309** non-empty non-comment lines
  - Library unit tests (`*_test.mbt`): **1,209** physical lines / **981** non-empty non-comment lines
  - CLI executable (`cmd/moons2/main.mbt`): **755** physical lines / **690** non-empty non-comment lines
  - Generated interface files (`pkg.generated.mbti`): **1,235** physical lines / **957** non-empty non-comment lines

---

## 2. Four-Backend Unit & Doc Test Matrix (Local & CI)

| Target | Library Unit Tests (`*_test.mbt`) | Doc Tests (`README.mbt.md`) | Total Executed | Result |
|---|---:|---:|---:|---|
| `wasm-gc` | 30 | 3 | 33 | 33 / 33 PASS |
| `wasm` | 30 | 3 | 33 | 33 / 33 PASS |
| `js` | 30 | 3 | 33 | 33 / 33 PASS |
| `native` | 30 | 3 | 33 | 33 / 33 PASS |

Package breakdown of the 30 library unit tests:
- `r1/interval_test.mbt` (2), `r2/rect_test.mbt` (2), `r3/r3_test.mbt` (2, incl. `BigInt` exact dyadic `PreciseVector`), `s1/s1_test.mbt` (3, incl. antimeridian-wrapping intervals)
- `s2/s2_core_test.mbt` (9: golden SF `CellID`, cube corner 3 vertex neighbors, exact/SoS collinear predicates, edge intersections, 6-face area = 4π, `Cap`, antimeridian `Rect`, `CellUnion` algebra)
- `s2/s2_shapes_test.mbt` (5: `RectBounder` latitude extrema, polar/antimeridian `Loop`, self-intersection rejection, `Polyline` interpolation/simplification, multi-loop `Polygon` with hole & nested island)
- `s2/s2_indexing_test.mbt` (3: `RegionCoverer` outer/interior/`level_mod`/flood-fill, `CellIndex` multi-zone deduplicated queries)
- `geojson/geojson_test.mbt` (3: RFC 7946 round-trip, hole winding, `CellUnion` FeatureCollection, antimeridian `Rect` split, error rejection)
- `moons2_test.mbt` (1: root facade end-to-end test)

---

## 3. Dual Independent External Differential Oracles

All oracle cases use deterministic seeded synthetic & boundary coordinates (seed `20261213`) executed out-of-band against the compiled native release CLI (`cmd/moons2`).

### 3.1 Python `s2sphere` Oracle (`scripts/diff_oracle.py`, 470 cases — Local & CI)

| Category | Cases | Measured Result |
|---|---:|---|
| Global + boundary `CellID` & `Cell` (6 faces, poles, cube corners, ±180°, levels 0–30) | 250 | **0 / 250** 64-bit `CellID`/token/face/level mismatches; **0 / 250** `edge_neighbors` & `all_neighbors` mismatches; max center error `2.84e-14` deg; `approx_area` rel error `< 1e-12`; `exact_area` rel error `<= 2.36e-8` (bounded by `s2sphere`'s documented 6-digit level-30 precision) |
| Geodesic `LatLng::distance` pairs | 100 | Max error `4.44e-16` rad (2 ULP) |
| `Cap` outer & interior coverings | 40 | `Cap::area` max error `0.0`; **1,000 / 1,000** sampled interior points covered; **400 / 400** interior cells strictly contained; 30 / 40 identical token lists with `s2sphere` |
| `Rect` outer & interior coverings (15 antimeridian + 10 polar + 15 mid-lat) | 40 | `Rect::area` max error `0.0`; **1,000 / 1,000** sampled interior points covered; **480 / 480** interior cells strictly contained; 26 / 40 identical token lists with `s2sphere` |
| `CellUnion` set algebra (`normalize`, `union`, `intersection`, `difference`, `leaf_cells_covered`) | 30 | **0 / 30** mismatches (100% token-by-token match) |
| Multi-loop GeoJSON `Polygon` containment & coverings (holes, concave, polar, antimeridian) | 10 | **0 / 10** mismatches; 100% outer completeness; 0 hole leaks in interior coverings |

### 3.2 Go `github.com/golang/geo/s2` Oracle (`scripts/diff_oracle_go/`, 261 cases — Live Public CI)

Pinned to upstream commit `b8a198b3c3177c46fe561c0de25393107c3e0124` (`v0.0.0-20261211231113-b8a198b3c317`):

| Category | Cases | Measured Result (CI Run `49218762627`) |
|---|---:|---|
| Global + boundary `CellID`, `edge_neighbors`, & `Cell::exact_area` (levels 0–30) | 200 | **0 / 200** `CellID` mismatches (exact cube corners verified via shared vertex-neighbor tie-break between glibc `libm` and Go `math`); max `exact_area` rel error **`2.25e-15`** |
| `Cap` `RegionCoverer::covering` & `Cap::area` | 30 | **30 / 30** token-for-token identical to `golang/geo/s2` |
| `Rect` `RegionCoverer::covering` & `Rect::area` (incl. antimeridian & polar) | 30 | **30 / 30** token-for-token identical to `golang/geo/s2` |
| Multi-loop `Polygon` with hole area & containment | 1 | Area absolute error **`3.47e-18`** steradians |

---

## 4. Public GitHub Actions CI Evidence

- **Release Commit SHA**: `9f76fea338e872126ade043bd4146479792b9984`
- **CI Run URL**: https://github.com/fantastic357/moons2/actions/runs/49218762627
- **Jobs**:
  - `verify (ubuntu-latest)`: **success**
  - `verify (macos-latest)`: **success**
  - `verify (windows-latest)`: **success**
  - `oracle-cross-check` (`ubuntu-latest`, Python `s2sphere` + Go `golang/geo/s2`): **success**

---

## 5. Mooncakes Publish & Independent Registry Consumer Evidence

- **Published Package**: `fantastic357/moons2@0.1.0` (https://mooncakes.io/docs/fantastic357/moons2)
- **Registry Metadata**: `license = "Apache-2.0"`, `yanked = false`, `build_status = "success"`, `repository = "https://github.com/fantastic357/moons2"`, SHA-256 checksum `f0a2a8530b8078f13879786f94ebfff458e2cdf01758051607de708bf6219ae7`
- **Independent Registry Consumer** (`_build/consumer-checks/registry-0-1-0`, installed via `moon add fantastic357/moons2@0.1.0` without any local path override):
  - Verified `.mooncakes/fantastic357/moons2` contains `LICENSE`, `NOTICE`, `THIRD_PARTY_NOTICES.md`, and `LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt`.
  - Imported all 7 public library packages (`fantastic357/moons2`, `/r1`, `/r2`, `/r3`, `/s1`, `/s2`, `/geojson`).
  - `moon check --deny-warn`: **PASS** (0 warnings, 0 errors).
  - `moon test`: **1 / 1 PASS** on `wasm-gc`, **1 / 1 PASS** on `wasm`, **1 / 1 PASS** on `js`, **1 / 1 PASS** on `native`.
