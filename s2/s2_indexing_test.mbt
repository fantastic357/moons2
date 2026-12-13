// Copyright 2026 fantastic357. All rights reserved.
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

///|
test "RegionCoverer outer and interior coverings for Cap, Rect, and Polygon" {
  // 1. Cap around San Francisco (5 km radius)
  let sf = @s2.LatLng::from_degrees(37.7749, -122.4194).to_point()
  let radius = @s1.Angle::from_radians(5.0 / @s2.EARTH_RADIUS_KM)
  let cap = @s2.Cap::from_center_angle(sf, radius)
  let coverer = @s2.RegionCoverer::new(min_level=8, max_level=16, max_cells=12)
  let outer = coverer.covering(cap)
  assert_true(coverer.is_canonical(outer))
  assert_true(outer.length() > 0 && outer.length() <= 12)
  assert_true(outer.contains_point(sf))
  // Sample points inside the cap (concentric rings) -> 100% must be covered
  for r_step in 1..<=4 {
    let r = @s1.Angle::from_radians(
      radius.radians() * r_step.to_double() * 0.24,
    )
    for pt in @s2.regular_points(sf, r, 16) {
      assert_true(cap.contains_point(pt))
      assert_true(outer.contains_point(pt))
    }
  }
  // Interior covering: every interior cell center and corner must be inside the cap
  let inner = coverer.interior_covering(cap)
  assert_true(inner.length() > 0)
  for cid in inner.ids() {
    let cell = @s2.Cell::from_cell_id(cid)
    assert_true(cap.contains_cell(cell))
    assert_true(outer.contains_cell_id(cid))
  }
  // 2. Antimeridian Rect covering
  let pacific = @s2.Rect::from_degrees(-5.0, 177.0, 5.0, -177.0)
  let rc_pac = @s2.RegionCoverer::new(min_level=4, max_level=10, max_cells=16)
  let pac_cov = rc_pac.covering(pacific)
  assert_true(rc_pac.is_canonical(pac_cov))
  assert_true(
    pac_cov.contains_point(@s2.LatLng::from_degrees(0.0, 179.9).to_point()),
  )
  assert_true(
    pac_cov.contains_point(@s2.LatLng::from_degrees(0.0, -179.9).to_point()),
  )
  assert_true(
    pac_cov.contains_point(@s2.LatLng::from_degrees(4.5, 178.0).to_point()),
  )
  // 3. Polygon with hole: interior covering must NOT intersect the hole!
  let center = @s2.LatLng::from_degrees(10.0, 20.0).to_point()
  let outer_loop = @s2.Loop::regular_loop(
    center,
    @s1.Angle::from_degrees(4.0),
    32,
  )
  let hole_loop = @s2.Loop::regular_loop(
    center,
    @s1.Angle::from_degrees(1.5),
    32,
  )
  let donut = @s2.Polygon::from_loops([outer_loop, hole_loop])
  let rc_donut = @s2.RegionCoverer::new(min_level=4, max_level=12, max_cells=24)
  let donut_cov = rc_donut.covering(donut)
  let donut_inner = rc_donut.interior_covering(donut)
  assert_true(donut_cov.length() > 0)
  assert_true(donut_inner.length() > 0)
  // No interior cell may contain the hole center
  assert_false(donut_inner.contains_point(center))
  // Points on the ring (radius 2.75 deg) must be covered by outer covering
  for pt in @s2.regular_points(center, @s1.Angle::from_degrees(2.75), 24) {
    assert_true(donut.contains_point(pt))
    assert_true(donut_cov.contains_point(pt))
  }
}

///|
test "RegionCoverer level_mod, canonicalize_covering, and flood fill" {
  let np = @s2.Point::from_coords(0.0, 0.0, 1.0)
  let arctic = @s2.Cap::from_center_angle(np, @s1.Angle::from_degrees(6.0))
  let rc = @s2.RegionCoverer::new(
    min_level=2,
    max_level=10,
    level_mod=2,
    max_cells=12,
  )
  let cov = rc.covering(arctic)
  assert_true(rc.is_canonical(cov))
  for cid in cov.ids() {
    let lvl = cid.level()
    assert_true(lvl >= 2 && lvl <= 10)
    assert_eq((lvl - 2) % 2, 0)
  }
  assert_true(cov.contains_point(np))
  // Canonicalize an overly fine union down to <= 4 cells
  let raw_flood = @s2.simple_region_covering(arctic, np, 6)
  assert_true(raw_flood.length() > 4)
  let flood_union = @s2.CellUnion::from_ids(raw_flood)
  assert_true(flood_union.contains_point(np))
  let rc_small = @s2.RegionCoverer::new(min_level=0, max_level=6, max_cells=4)
  let canon = rc_small.canonicalize_covering(flood_union)
  assert_true(rc_small.is_canonical(canon))
  assert_true(canon.length() <= 4)
  assert_true(canon.contains_point(np))
}

///|
test "CellIndex multi-zone spatial queries match exact brute force" {
  let idx = @s2.CellIndex::new()
  let rc = @s2.RegionCoverer::new(min_level=6, max_level=13, max_cells=16)
  // Build 4 overlapping and disjoint geographic zones:
  // 0: SF Downtown (3 km), 1: SF Bay Area (25 km), 2: Tokyo (10 km), 3: Pacific Dateline Rect
  let sf = @s2.LatLng::from_degrees(37.7749, -122.4194).to_point()
  let oakland = @s2.LatLng::from_degrees(37.8044, -122.2712).to_point()
  let tokyo = @s2.LatLng::from_degrees(35.6762, 139.6503).to_point()
  let fiji = @s2.LatLng::from_degrees(-17.7, 179.9).to_point()
  let london = @s2.LatLng::from_degrees(51.5074, -0.1278).to_point()
  let z0 = rc.covering(
    @s2.Cap::from_center_angle(
      sf,
      @s1.Angle::from_radians(3.0 / @s2.EARTH_RADIUS_KM),
    ),
  )
  let z1 = rc.covering(
    @s2.Cap::from_center_angle(
      sf,
      @s1.Angle::from_radians(25.0 / @s2.EARTH_RADIUS_KM),
    ),
  )
  let z2 = rc.covering(
    @s2.Cap::from_center_angle(
      tokyo,
      @s1.Angle::from_radians(10.0 / @s2.EARTH_RADIUS_KM),
    ),
  )
  let z3 = rc.covering(@s2.Rect::from_degrees(-20.0, 178.0, -15.0, -178.0))
  idx.add_cell_union(z0, 0)
  idx.add_cell_union(z1, 1)
  idx.add_cell_union(z2, 2)
  idx.add_cell_union(z3, 3)
  idx.build()
  assert_eq(
    idx.num_cells(),
    z0.length() + z1.length() + z2.length() + z3.length(),
  )
  // Point queries
  assert_eq(idx.intersecting_labels_for_point(sf), [0, 1])
  assert_eq(idx.intersecting_labels_for_point(oakland), [1])
  assert_eq(idx.intersecting_labels_for_point(tokyo), [2])
  assert_eq(idx.intersecting_labels_for_point(fiji), [3])
  assert_eq(idx.intersecting_labels_for_point(london), [])
  // Multi-region CellUnion query covering SF + Tokyo
  let query_cu = z0.union(z2)
  assert_eq(idx.intersecting_labels(query_cu), [0, 1, 2])
  // Verify visit_intersecting_cells never emits duplicate (CellID, label) pairs
  let visited : Array[(@s2.CellID, Int32)] = []
  idx.visit_intersecting_cells(query_cu, fn(cid, lbl) {
    visited.push((cid, lbl))
    true
  })
  for i in 0..<visited.length() {
    for j in (i + 1)..<visited.length() {
      assert_true(visited[i] != visited[j])
    }
  }
  // Empty index handles queries gracefully
  let empty_idx = @s2.CellIndex::new()
  empty_idx.build()
  assert_eq(empty_idx.intersecting_labels_for_point(sf), [])
}
