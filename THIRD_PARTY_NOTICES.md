# Third-Party Notices and License Boundaries

`MoonS2` (`fantastic357/moons2`) is licensed under the **Apache License, Version 2.0** (verbatim text in [`LICENSE`](LICENSE)).

Because `MoonS2` performs a cross-language MoonBit port of core data structures and algorithms from Google's Go S2 Geometry Library (`golang/geo`), this repository preserves all upstream copyright statements, modification notices, warranty disclaimers, and the verbatim Apache-2.0 license text across both the Git repository and the published Mooncakes package archive.

## 1. Upstream Provenance

### Google Go S2 Geometry Library (`golang/geo`)
- **Repository**: https://github.com/golang/geo
- **Pinned Reference Commit**: `b8a198b3c3177c46fe561c0de25393107c3e0124` (2026-12-11)
- **License**: Apache License, Version 2.0
- **Verbatim License Copy**: [`LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt`](LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt)
- **Verbatim Copyright Statements**:
  ```text
  Copyright 2014 Google Inc. All rights reserved.
  Copyright 2015 Google Inc. All rights reserved.
  Copyright 2016 Google Inc. All rights reserved.
  Copyright 2017 Google Inc. All rights reserved.
  Copyright 2018 Google Inc. All rights reserved.
  Copyright 2019 Google Inc. All rights reserved.
  Copyright 2020 Google Inc. All rights reserved.
  Copyright 2023 Google Inc. All rights reserved.
  ```
- **Apache-2.0 Redistribution Conditions & Warranty Disclaimer (Sections 4, 7, 8)**:
  - Verbatim license text is redistributed in `LICENSE` and `LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt`.
  - Modified/ported files carry prominent modification headers referencing the corresponding `golang/geo` source files.
  - All upstream copyright and attribution notices are retained in `NOTICE`, this file, and source headers.
  - Software is provided on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied, including without limitation any warranties or conditions of TITLE, NON-INFRINGEMENT, MERCHANTABILITY, or FITNESS FOR A PARTICULAR PURPOSE.

### Companion Algorithmic Specification Reference (`google/s2geometry`)
- **Repository**: https://github.com/google/s2geometry
- **License**: Apache License, Version 2.0
- **Usage**: Referenced for spherical predicate error bounds, cell metric constants, and conformance edge cases alongside `golang/geo`.

### Independent Verification Oracle (`s2sphere`, test-only, not redistributed)
- **Package**: `s2sphere` (Python pure S2 reference, Apache-2.0, https://github.com/sidewalklabs/s2sphere)
- **Usage**: Executed out-of-band by local differential test script (`scripts/diff_oracle.py`, excluded from Mooncakes package archive) to cross-check `CellID`, `LatLng`, `Cap`, `Rect`, `Cell`, `CellUnion`, and `RegionCoverer`. No `s2sphere` code is copied or redistributed in `MoonS2`.

## 2. File-by-File Ownership and Porting Boundary

### Cross-Language Ported Packages (Derived from `golang/geo`, Apache-2.0)
Each source file below carries a prominent header citing the upstream `golang/geo` copyright notice and MoonBit porting modifications:

| MoonS2 Package / File | Upstream `golang/geo` Counterpart | Notes |
|---|---|---|
| `r1/interval.mbt` | `r1/interval.go` | 1D closed interval algebra |
| `r2/rect.mbt` | `r2/rect.go` | 2D point and axis-aligned rectangle |
| `r3/vector.mbt` | `r3/vector.go` | 3D Euclidean vector operations |
| `r3/precise_vector.mbt` | `r3/precisevector.go` | Exact dyadic `BigInt` vector arithmetic |
| `s1/angle.mbt` | `s1/angle.go` | 1D radian/degree/E5/E6/E7 angle |
| `s1/chordangle.mbt` | `s1/chordangle.go` | Squared chord-length angle & error bounds |
| `s1/interval.mbt` | `s1/interval.go` | Circular interval on `[-π, π]` with inversion |
| `s2/point.mbt` | `s2/point.go`, `s2/point_measures.go`, `s2/centroids.go` | Unit sphere point, Girard/L'Huilier area, turn angle, centroid |
| `s2/latlng.mbt` | `s2/latlng.go` | Geographic latitude/longitude and great-circle distance |
| `s2/stuv.mbt` | `s2/stuv.go` | Cube-face quadratic UV↔ST projections and face axes |
| `s2/metric.mbt` | `s2/metric.go` | Level-dependent area, width, edge, diag, angle-span metrics |
| `s2/cellid.mbt` | `s2/cellid.go` | 64-bit Hilbert-curve `CellID`, lookup tables, tokens, neighbors |
| `s2/cell.mbt` | `s2/cell.go` | Spherical cell geometry, bounds, exact area, distances |
| `s2/cap.mbt` | `s2/cap.go` | Spherical cap region operations |
| `s2/rect.mbt` | `s2/rect.go` | Antimeridian-safe lat-lng bounding rectangle |
| `s2/cellunion.mbt` | `s2/cellunion.go` | Normalized sorted `CellID` set algebra |
| `s2/predicates.mbt` | `s2/predicates.go` | `triage_sign`, exact `BigInt` sign, Simulation of Simplicity |
| `s2/edge.mbt` | `s2/edge_crosser.go`, `s2/edge_crossings.go`, `s2/edge_distances.go`, `s2/edge_clipping.go` | Crossing predicates, intersection, arc distance, face clipping |
| `s2/rect_bounder.mbt` | `s2/rect_bounder.go`, `s2/wedge_relations.go` | Great-circle latitude-extrema bounder, subregion expansion, wedge relations |
| `s2/loop.mbt` | `s2/loop.go` | Spherical simple loop, containment, area, bounds |
| `s2/polyline.mbt` | `s2/polyline.go` | Spherical polyline length, projection, intersection |
| `s2/polygon.mbt` | `s2/polygon.go` | Multi-loop hierarchical polygon (shells + holes) |
| `s2/region.mbt` | `s2/region.go` | `Region` trait abstraction |
| `s2/region_coverer.mbt` | `s2/regioncoverer.go` | Priority-queue outer/interior covering & flood fill |
| `s2/cell_index.mbt` | `s2/cell_index.go` | Sorted `CellID` range index for labeled spatial regions |

### MoonS2 Original Additions (Copyright 2026 fantastic357, Apache-2.0)
| MoonS2 Package / File | Purpose |
|---|---|
| `geojson/geojson.mbt` | RFC 7946 GeoJSON bidirectional parser and serializer for S2 types |
| `moons2.mbt` | Root facade package with re-exports and ergonomic constructors |
| `cmd/moons2/main.mbt` | Native CLI tool (`cell`, `token`, `neighbors`, `distance`, `cover`, `contains`, `geojson`, `demo`, `bench`) |
| `scripts/diff_oracle.py` | Local differential verification harness against `s2sphere` and Go `golang/geo` (excluded from Mooncakes archive) |
| `docs/*`, `README.mbt.md`, `project-proposal.md` | Documentation, verification records, and design specification |
