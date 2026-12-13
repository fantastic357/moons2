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
fn assert_near(actual : Double, expected : Double, tol : Double) -> Unit raise {
  let diff = (actual - expected).abs()
  if diff > tol {
    fail("expected \{expected} +/- \{tol}, got \{actual} (diff=\{diff})")
  }
}

///|
test "Point areas, angles, centroids, and rotation" {
  let px = @s2.Point::from_coords(1.0, 0.0, 0.0)
  let py = @s2.Point::from_coords(0.0, 1.0, 0.0)
  let pz = @s2.Point::from_coords(0.0, 0.0, 1.0)
  // Octant triangle has area pi / 2
  assert_near(@s2.point_area(px, py, pz), @math.PI / 2.0, 1.0e-12)
  assert_near(@s2.signed_area(px, py, pz), @math.PI / 2.0, 1.0e-12)
  assert_near(@s2.signed_area(px, pz, py), -@math.PI / 2.0, 1.0e-12)
  assert_near(@s2.girard_area(px, py, pz), @math.PI / 2.0, 1.0e-12)
  // Interior angle of octant is pi / 2; turn angle along px -> py -> pz is +pi/2
  assert_near(@s2.point_angle(px, py, pz).radians(), @math.PI / 2.0, 1.0e-12)
  assert_near(@s2.turn_angle(px, py, pz).radians(), @math.PI / 2.0, 1.0e-12)
  assert_near(@s2.turn_angle(px, pz, py).radians(), -@math.PI / 2.0, 1.0e-12)
  // Very small skinny triangle tests L'Huilier stability
  let eps = 1.0e-7
  let a = @s2.Point::from_coords(1.0, 0.0, 0.0)
  let b = @s2.Point::from_coords(1.0, eps, 0.0)
  let c = @s2.Point::from_coords(1.0, 0.0, eps)
  assert_near(@s2.point_area(a, b, c), 0.5 * eps * eps, 1.0e-18)
  // Rotation by 90 degrees about Z maps X -> Y
  let rot = @s2.rotate(px, pz, @s1.Angle::from_degrees(90.0))
  assert_true(rot.approx_equal(py, max_error=1.0e-14))
  // OrderedCCW around Z: X -> Y -> -X is CCW
  let neg_x = @s2.Point::from_coords(-1.0, 0.0, 0.0)
  assert_true(@s2.ordered_ccw(px, py, neg_x, pz))
  assert_false(@s2.ordered_ccw(px, neg_x, py, pz))
  // True centroid of octant points along (1, 1, 1)
  let cen = @s2.true_centroid(px, py, pz).normalize()
  let expected_cen = @s2.Point::from_coords(1.0, 1.0, 1.0)
  assert_true(cen.approx_equal(expected_cen, max_error=1.0e-12))
  // Regular points on a 10-degree circle
  let pts = @s2.regular_points(pz, @s1.Angle::from_degrees(10.0), 12)
  assert_eq(pts.length(), 12)
  for p in pts {
    assert_near(p.distance(pz).degrees(), 10.0, 1.0e-12)
  }
}

///|
test "LatLng round-trip, normalization, and Haversine distances" {
  let sf = @s2.LatLng::from_degrees(37.7749, -122.4194)
  assert_true(sf.is_valid())
  let sf_rt = @s2.LatLng::from_point(sf.to_point())
  assert_true(sf.approx_equal(sf_rt, max_error=1.0e-14))
  // Normalization clamps latitude and wraps longitude
  let raw = @s2.LatLng::from_degrees(120.0, 200.0).normalized()
  assert_near(raw.lat.degrees(), 90.0, 1.0e-12)
  assert_near(raw.lng.degrees(), -160.0, 1.0e-12)
  // Quarter meridian distance = pi/2 rad (~10007.56 km)
  let eq = @s2.LatLng::from_degrees(0.0, 0.0)
  let np = @s2.LatLng::from_degrees(90.0, 0.0)
  assert_near(eq.distance(np).radians(), @math.PI / 2.0, 1.0e-14)
  assert_near(eq.distance_km(np), @s2.EARTH_RADIUS_KM * @math.PI / 2.0, 1.0e-6)
  // Antipodal distance = pi rad
  let anti = @s2.LatLng::from_degrees(0.0, 180.0)
  assert_near(eq.distance(anti).radians(), @math.PI, 1.0e-14)
}

///|
test "stuv projections and Metric level selection" {
  let samples : Array[Double] = [0.0, 0.1, 0.25, 0.5, 0.75, 0.9, 1.0]
  for s in samples {
    let u = @s2.st_to_uv(s)
    let s2_val = @s2.uv_to_st(u)
    assert_near(s2_val, s, 1.0e-14)
  }
  for face in 0..<6 {
    let u = 0.35
    let v = -0.42
    let p = @s2.Point::from_vec(@s2.face_uv_to_xyz(face, u, v)).normalize()
    let (f2, u2, v2) = @s2.xyz_to_face_uv(p.vec)
    assert_eq(f2, face)
    assert_near(u2, u, 1.0e-14)
    assert_near(v2, v, 1.0e-14)
  }
  // Metric monotonicity and level inversion
  for lvl in 0..<@s2.MAX_LEVEL {
    assert_true(
      @s2.avg_area_metric.value(lvl) > @s2.avg_area_metric.value(lvl + 1),
    )
    assert_true(
      @s2.avg_edge_metric.value(lvl) > @s2.avg_edge_metric.value(lvl + 1),
    )
  }
  let v12 = @s2.avg_edge_metric.value(12)
  assert_eq(@s2.avg_edge_metric.closest_level(v12), 12)
  assert_eq(@s2.avg_edge_metric.min_level(v12), 12)
  assert_eq(@s2.avg_edge_metric.max_level(v12), 12)
}

///|
test "CellID golden tokens, hierarchy, Hilbert traversal, and neighbors" {
  // Golden reference verified against s2sphere / Google S2:
  // San Francisco (37.7749, -122.4194) -> 8085809e8e8d8c61 / 9260949627242122337
  let sf = @s2.LatLng::from_degrees(37.7749, -122.4194)
  let sf_id = @s2.CellID::from_lat_lng(sf)
  assert_true(sf_id.is_valid())
  assert_true(sf_id.is_leaf())
  assert_eq(sf_id.level(), 30)
  assert_eq(sf_id.to_token(), "8085809e8e8d8c61")
  assert_eq(sf_id.raw(), 9260949627242122337UL)
  assert_eq(@s2.CellID::from_token("8085809e8e8d8c61"), sf_id)
  assert_eq(@s2.CellID::from_token("X"), @s2.CellID(0UL))
  assert_eq(@s2.CellID(0UL).to_token(), "X")
  assert_false(@s2.CellID(0UL).is_valid())
  // String format round-trip across levels
  for lvl in 0..<=@s2.MAX_LEVEL {
    let cid = sf_id.parent(lvl)
    assert_eq(cid.level(), lvl)
    assert_true(cid.contains(sf_id))
    let s = cid.to_string()
    assert_eq(@s2.CellID::from_string(s), cid)
    let tok = cid.to_token()
    assert_eq(@s2.CellID::from_token(tok), cid)
  }
  // Face cells and wrap-around navigation
  let f0 = @s2.CellID::from_face(0)
  let f5 = @s2.CellID::from_face(5)
  assert_true(f0.is_face())
  assert_eq(f0.prev_wrap(), f5)
  assert_eq(f5.next_wrap(), f0)
  assert_eq(f0.advance_wrap(6L), f0)
  assert_eq(f0.advance_wrap(-1L), f5)
  // Children cover parent range contiguously
  let p10 = sf_id.parent(10)
  let kids = p10.children()
  assert_eq(kids[0].range_min(), p10.range_min())
  assert_eq(kids[3].range_max(), p10.range_max())
  assert_eq(kids[0].next(), kids[1])
  assert_eq(kids[1].next(), kids[2])
  assert_eq(kids[2].next(), kids[3])
  assert_eq(kids[0].common_ancestor_level(kids[3]), Some(10))
  assert_eq(f0.common_ancestor_level(f5), None)
  // Edge neighbors are symmetric and at same level
  let nbrs = p10.edge_neighbors()
  assert_eq(nbrs.length(), 4)
  for nb in nbrs {
    assert_eq(nb.level(), 10)
    assert_true(nb != p10)
    let back = nb.edge_neighbors()
    let mut found = false
    for b in back {
      if b == p10 {
        found = true
      }
    }
    assert_true(found)
  }
  // Cube corner vertex has exactly 3 vertex neighbors; interior vertex has 4
  let corner = @s2.CellID::from_point(@s2.Point::from_coords(1.0, 1.0, 1.0))
  let corner_nbrs = corner.vertex_neighbors(10)
  assert_eq(corner_nbrs.length(), 3)
  let interior = @s2.CellID::from_point(@s2.Point::from_coords(1.0, 0.0, 0.0))
  let int_nbrs = interior.vertex_neighbors(10)
  assert_eq(int_nbrs.length(), 4)
  // All neighbors at same level: interior cell has 8 neighbors
  let all_nbrs = p10.all_neighbors(10)
  assert_eq(all_nbrs.length(), 8)
}

///|
test "Predicates: robust_sign exact & SoS fallback, compare_distances" {
  let px = @s2.Point::from_coords(1.0, 0.0, 0.0)
  let py = @s2.Point::from_coords(0.0, 1.0, 0.0)
  let pz = @s2.Point::from_coords(0.0, 0.0, 1.0)
  assert_eq(@s2.robust_sign(px, py, pz), @s2.CounterClockwise)
  assert_eq(@s2.robust_sign(py, pz, px), @s2.CounterClockwise)
  assert_eq(@s2.robust_sign(pz, px, py), @s2.CounterClockwise)
  assert_eq(@s2.robust_sign(px, pz, py), @s2.Clockwise)
  assert_true(@s2.sign(px, py, pz))
  assert_false(@s2.sign(px, pz, py))
  // Exactly collinear distinct points on equator: exact_sign returns Indeterminate,
  // but robust_sign MUST break ties deterministically with antisymmetry & cyclic invariance!
  let e1 = @s2.Point::from_coords(1.0, 0.0, 0.0)
  let e2 = @s2.Point::from_coords(1.0, 1.0, 0.0)
  let e3 = @s2.Point::from_coords(0.0, 1.0, 0.0)
  assert_eq(@s2.triage_sign(e1, e2, e3), @s2.Indeterminate)
  let s123 = @s2.robust_sign(e1, e2, e3)
  assert_true(s123 == @s2.CounterClockwise || s123 == @s2.Clockwise)
  // Cyclic invariance
  assert_eq(@s2.robust_sign(e2, e3, e1), s123)
  assert_eq(@s2.robust_sign(e3, e1, e2), s123)
  // Antisymmetry on swap
  assert_eq(@s2.robust_sign(e1, e3, e2), s123.negate())
  assert_eq(@s2.robust_sign(e2, e1, e3), s123.negate())
  assert_eq(@s2.robust_sign(e3, e2, e1), s123.negate())
  // Compare distances
  let close = @s2.Point::from_coords(1.0, 0.01, 0.0)
  let far = @s2.Point::from_coords(1.0, 0.5, 0.0)
  assert_eq(@s2.compare_distances(px, close, far), -1)
  assert_eq(@s2.compare_distances(px, far, close), 1)
  assert_eq(@s2.compare_distances(px, close, close), 0)
  assert_eq(
    @s2.compare_distance(
      px,
      close,
      @s1.ChordAngle::from_angle(@s1.Angle::from_degrees(5.0)),
    ),
    -1,
  )
}

///|
test "Edges: crossings, intersection, distance, projection, and face clipping" {
  // Crossing edges forming an X centered at (1, 0, 0)
  let a = @s2.Point::from_coords(1.0, -0.2, -0.2)
  let b = @s2.Point::from_coords(1.0, 0.2, 0.2)
  let c = @s2.Point::from_coords(1.0, -0.2, 0.2)
  let d = @s2.Point::from_coords(1.0, 0.2, -0.2)
  assert_eq(@s2.crossing_sign(a, b, c, d), @s2.Cross)
  assert_true(@s2.edge_or_vertex_crossing(a, b, c, d))
  let x = @s2.intersection(a, b, c, d)
  assert_true(
    x.approx_equal(@s2.Point::from_coords(1.0, 0.0, 0.0), max_error=1.0e-13),
  )
  // EdgeCrosser matches direct crossing_sign
  let crosser = @s2.EdgeCrosser::new(a, b)
  assert_eq(crosser.crossing_sign(c, d), @s2.Cross)
  let e = @s2.Point::from_coords(1.0, 0.5, 0.5)
  assert_eq(crosser.chain_crossing_sign(e), @s2.DoNotCross)
  // Shared vertex handling
  assert_eq(@s2.crossing_sign(a, b, b, d), @s2.MaybeCross)
  // Distance and projection onto equatorial edge
  let p0 = @s2.LatLng::from_degrees(0.0, 0.0).to_point()
  let p1 = @s2.LatLng::from_degrees(0.0, 10.0).to_point()
  let q = @s2.LatLng::from_degrees(3.0, 5.0).to_point()
  assert_near(@s2.distance_from_segment(q, p0, p1).degrees(), 3.0, 1.0e-11)
  let proj = @s2.project(q, p0, p1)
  assert_true(
    proj.approx_equal(
      @s2.LatLng::from_degrees(0.0, 5.0).to_point(),
      max_error=1.0e-11,
    ),
  )
  // Interpolation midpoint
  let mid = @s2.interpolate(0.5, p0, p1)
  assert_true(
    mid.approx_equal(
      @s2.LatLng::from_degrees(0.0, 5.0).to_point(),
      max_error=1.0e-12,
    ),
  )
  // Face clipping across cube face boundary
  let f0p = @s2.Point::from_coords(1.0, 0.5, 0.0)
  let f1p = @s2.Point::from_coords(0.5, 1.0, 0.0)
  let segs = @s2.face_segments(f0p, f1p)
  assert_eq(segs.length(), 2)
  assert_eq(segs[0].face, 0)
  assert_eq(segs[1].face, 1)
}

///|
test "Cell geometry, exact area partition of S^2, bounds, and distances" {
  // All 6 level-0 face cells partition the sphere: sum of exact areas == 4*pi
  let mut total_area = 0.0
  for face in 0..<6 {
    let cell = @s2.Cell::from_cell_id(@s2.CellID::from_face(face))
    total_area += cell.exact_area()
    assert_true(cell.contains_point(cell.center()))
    assert_near(cell.distance(cell.center()).angle().radians(), 0.0, 1.0e-14)
    let rb = cell.rect_bound()
    let cb = cell.cap_bound()
    assert_true(rb.contains_point(cell.center()))
    assert_true(cb.contains_point(cell.center()))
    for k in 0..<4 {
      assert_true(rb.contains_point(cell.vertex(k)))
      assert_true(cb.contains_point(cell.vertex(k)))
    }
  }
  assert_near(total_area, 4.0 * @math.PI, 1.0e-12)
  // Subdividing a cell preserves exact area
  let sf_cell = @s2.Cell::from_cell_id(
    @s2.CellID::from_lat_lng(@s2.LatLng::from_degrees(37.7749, -122.4194)).parent(
      12,
    ),
  )
  match sf_cell.children() {
    None => fail("level 12 cell must have children")
    Some(kids) => {
      let mut sum = 0.0
      for k in kids {
        sum += k.exact_area()
        assert_true(sf_cell.contains_cell(k))
        assert_true(sf_cell.intersects_cell(k))
      }
      assert_near(sum, sf_cell.exact_area(), 1.0e-15)
    }
  }
}

///|
test "Cap and antimeridian Rect operations" {
  let sf = @s2.LatLng::from_degrees(37.7749, -122.4194).to_point()
  let cap = @s2.Cap::from_center_angle(sf, @s1.Angle::from_degrees(1.0))
  assert_true(cap.is_valid())
  assert_false(cap.is_empty())
  assert_false(cap.is_full())
  assert_true(cap.contains_point(sf))
  assert_near(cap.radius().degrees(), 1.0, 1.0e-12)
  assert_true(
    cap.complement().contains_point(@s2.Point::from_vec(sf.vec.mul(-1.0))),
  )
  // Cap area + complement area == 4*pi
  assert_near(cap.area() + cap.complement().area(), 4.0 * @math.PI, 1.0e-12)
  // Cap intersects leaf cell containing center
  let sf_cell = @s2.Cell::from_point(sf)
  assert_true(cap.contains_cell(sf_cell))
  assert_true(cap.intersects_cell(sf_cell))
  // Antimeridian-crossing rectangle spanning 170E .. -170W
  let pacific = @s2.Rect::from_degrees(-10.0, 170.0, 10.0, -170.0)
  assert_true(pacific.is_valid())
  assert_true(pacific.lng.is_inverted())
  assert_true(pacific.contains_lat_lng(@s2.LatLng::from_degrees(0.0, 179.5)))
  assert_true(pacific.contains_lat_lng(@s2.LatLng::from_degrees(0.0, -179.5)))
  assert_false(pacific.contains_lat_lng(@s2.LatLng::from_degrees(0.0, 0.0)))
  assert_near(pacific.center().lng.degrees().abs(), 180.0, 1.0e-12)
  // Rect-Cell intersection across antimeridian
  let dateline_cell = @s2.Cell::from_cell_id(
    @s2.CellID::from_lat_lng(@s2.LatLng::from_degrees(0.0, 179.9)).parent(8),
  )
  assert_true(pacific.intersects_cell(dateline_cell))
  // Polar closure: touching North Pole expands longitude to full
  let arctic = @s2.Rect::from_degrees(80.0, 10.0, 90.0, 20.0).polar_closure()
  assert_true(arctic.lng.is_full())
}

///|
test "CellUnion normalization, sibling merging, and set algebra" {
  // 4 siblings collapse into their parent
  let p8 = @s2.CellID::from_lat_lng(@s2.LatLng::from_degrees(35.6762, 139.6503)).parent(
    8,
  )
  let kids = p8.children()
  let cu = @s2.CellUnion::from_ids([kids[3], kids[1], kids[0], kids[2]])
  assert_true(cu.is_normalized())
  assert_eq(cu.length(), 1)
  assert_eq(cu.ids()[0], p8)
  // Difference removes one child, leaving 3 children
  let sub = @s2.CellUnion::from_ids([kids[1]])
  let diff = cu.difference(sub)
  assert_eq(diff.length(), 3)
  assert_false(diff.contains_cell_id(kids[1]))
  assert_true(diff.contains_cell_id(kids[0]))
  assert_true(diff.contains_cell_id(kids[2]))
  assert_true(diff.contains_cell_id(kids[3]))
  // Union restores parent!
  let restored = diff.union(sub)
  assert_eq(restored.length(), 1)
  assert_eq(restored.ids()[0], p8)
  // Intersection matches sub
  let inter = cu.intersection(sub)
  assert_eq(inter.length(), 1)
  assert_eq(inter.ids()[0], kids[1])
  // FromRange covers half-open [begin, end): pass range_max().next() for full face 0
  let f0 = @s2.CellID::from_face(0)
  let full_f0 = @s2.CellUnion::from_range(f0.range_min(), f0.range_max().next())
  assert_eq(full_f0.length(), 1)
  assert_eq(full_f0.ids()[0], f0)
  // Omitting the final leaf cell yields 3 * 30 = 90 cells
  let almost_f0 = @s2.CellUnion::from_range(f0.range_min(), f0.range_max())
  assert_eq(almost_f0.length(), 90)
  assert_false(almost_f0.contains_cell_id(f0.range_max()))
  // Leaf cells covered across all 6 faces == 6 * 4^30
  let all_faces = @s2.CellUnion::from_ids([
    @s2.CellID::from_face(0),
    @s2.CellID::from_face(1),
    @s2.CellID::from_face(2),
    @s2.CellID::from_face(3),
    @s2.CellID::from_face(4),
    @s2.CellID::from_face(5),
  ])
  assert_eq(all_faces.leaf_cells_covered(), 6L << 60)
  assert_near(all_faces.exact_area(), 4.0 * @math.PI, 1.0e-12)
}
