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
test "RectBounder captures interior great-circle latitude extrema" {
  // Great circle between (45N, 0E) and (45N, 90E) bulges north of 45N!
  let a = @s2.LatLng::from_degrees(45.0, 0.0).to_point()
  let b = @s2.LatLng::from_degrees(45.0, 90.0).to_point()
  let rb = @s2.RectBounder::new()
  rb.add_point(a)
  rb.add_point(b)
  let bound = rb.rect_bound()
  let mid = @s2.interpolate(0.5, a, b)
  assert_true(bound.contains_point(mid))
  assert_true(bound.lat.hi > @s1.Angle::from_degrees(54.0).radians())
}

///|
test "Loop containment, area, turning angle, polar & antimeridian cases" {
  // Regular loop around San Francisco (radius 1 degree, 64 vertices)
  let sf = @s2.LatLng::from_degrees(37.7749, -122.4194).to_point()
  let loop_sf = @s2.Loop::regular_loop(sf, @s1.Angle::from_degrees(1.0), 64)
  loop_sf.validate()
  assert_false(loop_sf.is_empty())
  assert_false(loop_sf.is_full())
  assert_true(loop_sf.is_normalized())
  assert_true(loop_sf.contains_point(sf))
  let far = @s2.LatLng::from_degrees(37.7749, -120.0).to_point()
  assert_false(loop_sf.contains_point(far))
  // Compare against spherical cap area of radius 1 degree
  let cap = @s2.Cap::from_center_angle(sf, @s1.Angle::from_degrees(1.0))
  assert_true((loop_sf.area() - cap.area()).abs() / cap.area() < 0.01)
  // Inverting complements area and point containment
  let inv = loop_sf.clone()
  inv.invert()
  assert_false(inv.contains_point(sf))
  assert_true(inv.contains_point(far))
  assert_true((loop_sf.area() + inv.area() - 4.0 * @math.PI).abs() < 1.0e-12)
  // Polar loop centered at North Pole
  let north_pole = @s2.Point::from_coords(0.0, 0.0, 1.0)
  let arctic = @s2.Loop::regular_loop(
    north_pole,
    @s1.Angle::from_degrees(10.0),
    32,
  )
  arctic.validate()
  assert_true(arctic.contains_point(north_pole))
  assert_true(arctic.rect_bound().lng.is_full())
  assert_true(arctic.rect_bound().lat.hi >= @math.PI / 2.0 - 1.0e-12)
  // Antimeridian loop crossing +-180 longitude
  let dateline = @s2.Loop::from_lat_lngs([
    @s2.LatLng::from_degrees(-5.0, 175.0),
    @s2.LatLng::from_degrees(-5.0, -175.0),
    @s2.LatLng::from_degrees(5.0, -175.0),
    @s2.LatLng::from_degrees(5.0, 175.0),
  ])
  dateline.validate()
  assert_true(
    dateline.contains_point(@s2.LatLng::from_degrees(0.0, 180.0).to_point()),
  )
  assert_true(
    dateline.contains_point(@s2.LatLng::from_degrees(0.0, -178.0).to_point()),
  )
  assert_false(
    dateline.contains_point(@s2.LatLng::from_degrees(0.0, 0.0).to_point()),
  )
  assert_true(dateline.rect_bound().lng.is_inverted())
  // Distance and cell relations
  assert_eq(loop_sf.distance(sf).radians(), 0.0)
  assert_true(loop_sf.distance(far).degrees() > 0.5)
  let inner_cell = @s2.Cell::from_cell_id(@s2.CellID::from_point(sf).parent(14))
  assert_true(loop_sf.contains_cell(inner_cell))
  assert_true(loop_sf.intersects_cell(inner_cell))
}

///|
test "Loop validation rejects self-intersection and degenerate loops" {
  // Bowtie (figure-8) self-intersecting loop
  let bowtie = @s2.Loop::from_lat_lngs([
    @s2.LatLng::from_degrees(0.0, 0.0),
    @s2.LatLng::from_degrees(10.0, 10.0),
    @s2.LatLng::from_degrees(10.0, 0.0),
    @s2.LatLng::from_degrees(0.0, 10.0),
  ])
  let mut caught_self_intersect = false
  bowtie.validate() catch {
    @s2.SelfIntersecting(_, _) => caught_self_intersect = true
    _ => ()
  }
  assert_true(caught_self_intersect)
  // Duplicate vertex
  let dup = @s2.Loop::from_lat_lngs([
    @s2.LatLng::from_degrees(0.0, 0.0),
    @s2.LatLng::from_degrees(0.0, 0.0),
    @s2.LatLng::from_degrees(1.0, 1.0),
  ])
  let mut caught_deg = false
  dup.validate() catch {
    @s2.DegenerateEdge(_) => caught_deg = true
    _ => ()
  }
  assert_true(caught_deg)
}

///|
test "Polyline length, projection, interpolation, intersection, and simplification" {
  let pl = @s2.Polyline::from_lat_lngs([
    @s2.LatLng::from_degrees(0.0, 0.0),
    @s2.LatLng::from_degrees(0.0, 5.0),
    @s2.LatLng::from_degrees(0.0, 10.0),
  ])
  pl.validate()
  assert_eq(pl.num_vertices(), 3)
  assert_eq(pl.num_edges(), 2)
  assert_true((pl.length().degrees() - 10.0).abs() < 1.0e-12)
  // Interpolate midpoint
  let (mid, next_idx) = pl.interpolate(0.5)
  assert_true(
    mid.approx_equal(
      @s2.LatLng::from_degrees(0.0, 5.0).to_point(),
      max_error=1.0e-12,
    ),
  )
  assert_true((pl.uninterpolate(mid, next_idx) - 0.5).abs() < 1.0e-12)
  // Project off-line point onto polyline
  let q = @s2.LatLng::from_degrees(2.0, 7.0).to_point()
  let (proj, _) = pl.project(q)
  assert_true(
    proj.approx_equal(
      @s2.LatLng::from_degrees(0.0, 7.0).to_point(),
      max_error=1.0e-11,
    ),
  )
  // Simplifying collinear points drops interior vertex
  let sub = pl.subsample_vertices(@s1.Angle::from_degrees(0.01))
  assert_eq(sub, [0, 2])
  // Crossing polyline
  let cross = @s2.Polyline::from_lat_lngs([
    @s2.LatLng::from_degrees(-3.0, 5.0),
    @s2.LatLng::from_degrees(3.0, 5.0),
  ])
  assert_true(pl.intersects(cross))
  // Cell intersection
  let cell = @s2.Cell::from_cell_id(
    @s2.CellID::from_lat_lng(@s2.LatLng::from_degrees(0.0, 5.0)).parent(8),
  )
  assert_true(pl.intersects_cell(cell))
  assert_false(pl.contains_cell(cell))
}

///|
test "Polygon shell, hole, nested island hierarchy and containment" {
  let center = @s2.LatLng::from_degrees(10.0, 20.0).to_point()
  let outer = @s2.Loop::regular_loop(center, @s1.Angle::from_degrees(5.0), 32)
  let hole = @s2.Loop::regular_loop(center, @s1.Angle::from_degrees(2.5), 32)
  let island = @s2.Loop::regular_loop(center, @s1.Angle::from_degrees(0.8), 32)
  // Pass loops in arbitrary order; Polygon::from_loops must infer nesting depth 0 -> 1 -> 2!
  let poly = @s2.Polygon::from_loops([island, outer, hole])
  poly.validate()
  assert_eq(poly.num_loops(), 3)
  assert_eq(poly.loop_at(0).depth(), 0)
  assert_eq(poly.loop_at(1).depth(), 1)
  assert_eq(poly.loop_at(2).depth(), 2)
  assert_false(poly.loop_at(0).is_hole())
  assert_true(poly.loop_at(1).is_hole())
  assert_false(poly.loop_at(2).is_hole())
  assert_eq(poly.parent(0), None)
  assert_eq(poly.parent(1), Some(0))
  assert_eq(poly.parent(2), Some(1))
  assert_eq(poly.last_descendant(0), 2)
  // Point containment: center (inside island) = true, ring in hole (1.5 deg) = false,
  // outer ring (3.5 deg) = true, outside (7 deg) = false
  let p_center = center
  let p_hole = @s2.LatLng::from_degrees(11.5, 20.0).to_point()
  let p_outer = @s2.LatLng::from_degrees(13.5, 20.0).to_point()
  let p_outside = @s2.LatLng::from_degrees(17.0, 20.0).to_point()
  assert_true(poly.contains_point(p_center))
  assert_false(poly.contains_point(p_hole))
  assert_true(poly.contains_point(p_outer))
  assert_false(poly.contains_point(p_outside))
  // Exact area = outer - hole + island
  let expected_area = outer.area() - hole.area() + island.area()
  assert_true((poly.area() - expected_area).abs() < 1.0e-12)
  // Oriented loops (GeoJSON convention: hole is CW) yields identical polygon!
  let cw_hole = hole.clone()
  cw_hole.invert()
  let poly_oriented = @s2.Polygon::from_oriented_loops([outer, cw_hole, island])
  poly_oriented.validate()
  assert_true((poly_oriented.area() - expected_area).abs() < 1.0e-12)
  assert_true(poly_oriented.contains_point(p_center))
  assert_false(poly_oriented.contains_point(p_hole))
  assert_true(poly_oriented.contains_point(p_outer))
  // Cell containment respects holes
  let hole_cell = @s2.Cell::from_cell_id(
    @s2.CellID::from_point(p_hole).parent(14),
  )
  assert_false(poly.contains_cell(hole_cell))
  assert_false(poly.intersects_cell(hole_cell))
  let ring_cell = @s2.Cell::from_cell_id(
    @s2.CellID::from_point(p_outer).parent(14),
  )
  assert_true(poly.contains_cell(ring_cell))
  assert_true(poly.intersects_cell(ring_cell))
  // Polygon containment & intersection
  let small_poly = @s2.Polygon::from_loops([
    @s2.Loop::regular_loop(center, @s1.Angle::from_degrees(0.5), 16),
  ])
  assert_true(poly.contains_polygon(small_poly))
  assert_true(poly.intersects_polygon(small_poly))
  let hole_poly = @s2.Polygon::from_loops([
    @s2.Loop::regular_loop(p_hole, @s1.Angle::from_degrees(0.3), 16),
  ])
  assert_false(poly.intersects_polygon(hole_poly))
}
