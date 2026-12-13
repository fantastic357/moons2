// Copyright 2017 Google Inc. All rights reserved.
// Copyright 2026 fantastic357 (MoonBit port and adaptations).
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
//
// Ported and adapted from github.com/golang/geo/s2/rect_bounder.go and
// github.com/golang/geo/s2/wedge_relations.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
const INTERSECTS_RECT_ERROR_UV_DIST : Double = 3.0 * SQRT2 * MACHINE_EPSILON64

///|
/// Typed validation errors for S2 geometric objects (`Loop`, `Polyline`, `Polygon`).
#derive(Eq, Debug)
pub suberror S2Error {
  NonUnitVertex(Int32)
  TooFewVertices(Int32)
  DegenerateEdge(Int32)
  AntipodalVertices(Int32, Int32)
  DuplicateVertex(Int32, Int32)
  SelfIntersecting(Int32, Int32)
  EmptyLoopInPolygon(Int32)
  FullLoopInNonFullPolygon(Int32)
  InvalidLoopDepth(Int32, Int32)
  InvalidLoopNesting(Int32, Int32)
  LoopsCross(Int32, Int32)
}

///|
pub impl Show for S2Error with fn output(self, logger) {
  match self {
    NonUnitVertex(i) => logger.write_string("vertex \{i} is not unit length")
    TooFewVertices(n) =>
      logger.write_string(
        "non-empty, non-full loop must have at least 3 vertices (got \{n})",
      )
    DegenerateEdge(i) =>
      logger.write_string("edge \{i} is degenerate (duplicate adjacent vertex)")
    AntipodalVertices(i, j) =>
      logger.write_string("vertices \{i} and \{j} are antipodal")
    DuplicateVertex(i, j) =>
      logger.write_string("vertices \{i} and \{j} are duplicates")
    SelfIntersecting(i, j) =>
      logger.write_string("edges \{i} and \{j} intersect")
    EmptyLoopInPolygon(i) =>
      logger.write_string("loop \{i}: empty loops are not allowed in polygon")
    FullLoopInNonFullPolygon(i) =>
      logger.write_string("loop \{i}: full loop appears in non-full polygon")
    InvalidLoopDepth(i, d) =>
      logger.write_string("loop \{i}: invalid nesting depth \{d}")
    InvalidLoopNesting(i, j) =>
      logger.write_string("invalid nesting between loop \{i} and loop \{j}")
    LoopsCross(i, j) => logger.write_string("polygon loops \{i} and \{j} cross")
  }
}

///|
pub fn S2Error::to_string(self : S2Error) -> String {
  Show::to_string(self)
}

///|
/// Computes a conservative latitude-longitude bounding rectangle for a chain of
/// geodesic edges `(v0, v1, v2, ...)` on the unit sphere, accounting for interior
/// latitude extrema along great-circle arcs and floating-point rounding error.
pub struct RectBounder {
  mut a : Point
  mut a_ll : LatLng
  mut bound : Rect
}

///|
/// Creates an empty `RectBounder`.
pub fn RectBounder::new() -> RectBounder {
  {
    a: Point::origin(),
    a_ll: LatLng::from_radians(0.0, 0.0),
    bound: Rect::empty(),
  }
}

///|
/// Appends a unit point `b` to the geodesic edge chain.
pub fn RectBounder::add_point(self : RectBounder, b : Point) -> Unit {
  let b_ll = LatLng::from_point(b)
  if self.bound.is_empty() {
    self.a = b
    self.a_ll = b_ll
    self.bound = self.bound.add_point(b_ll)
    return
  }
  let n = self.a.vec.sub(b.vec).cross(self.a.vec.add(b.vec))
  let n_norm = n.norm()
  if n_norm < 1.91346e-15 {
    if self.a.vec.dot(b.vec) < 0.0 {
      self.bound = Rect::full()
    } else {
      self.bound = self.bound.union(
        Rect::from_lat_lng(self.a_ll).add_point(b_ll),
      )
    }
    self.a = b
    self.a_ll = b_ll
    return
  }
  let mut lng_ab = @s1.Interval::empty()
    .add_point(self.a_ll.lng.radians())
    .add_point(b_ll.lng.radians())
  if lng_ab.length() >= @math.PI - 2.0 * MACHINE_EPSILON64 {
    lng_ab = @s1.Interval::full()
  }
  let mut lat_ab = @r1.Interval::from_point(self.a_ll.lat.radians()).add_point(
    b_ll.lat.radians(),
  )
  let m = n.cross(@r3.Vector::new(0.0, 0.0, 1.0))
  let m_a = m.dot(self.a.vec)
  let m_b = m.dot(b.vec)
  let m_error = 6.06638e-16 * n_norm + 6.83174e-31
  if m_a * m_b < 0.0 || m_a.abs() <= m_error || m_b.abs() <= m_error {
    let max_lat = (@math.PI / 2.0).min(
      @math.atan2((n.x * n.x + n.y * n.y).sqrt(), n.z.abs()) +
      3.0 * MACHINE_EPSILON64,
    )
    let lat_budget = 2.0 *
      @math.asin(
        1.0.min(0.5 * self.a.vec.sub(b.vec).norm() * @math.sin(max_lat)),
      )
    let max_delta = 0.5 * (lat_budget - lat_ab.length()) + MACHINE_EPSILON64
    let mut lo = lat_ab.lo
    let mut hi = lat_ab.hi
    if m_a <= m_error && m_b >= -m_error {
      hi = max_lat.min(hi + max_delta)
    }
    if m_b <= m_error && m_a >= -m_error {
      lo = (-max_lat).max(lo - max_delta)
    }
    lat_ab = @r1.Interval::new(lo, hi)
  }
  self.a = b
  self.a_ll = b_ll
  self.bound = self.bound.union(Rect::new(lat_ab, lng_ab))
}

///|
/// Returns the conservative bounding `Rect` for all edges added so far.
pub fn RectBounder::rect_bound(self : RectBounder) -> Rect {
  self.bound
  .expanded(LatLng::from_radians(2.0 * MACHINE_EPSILON64, 0.0))
  .polar_closure()
}

///|
/// Expands a bounding `Rect` so that it is guaranteed to contain the `RectBound`
/// of any subregion computed using `RectBounder`.
pub fn expand_for_subregions(bound : Rect) -> Rect {
  if bound.is_empty() {
    return bound
  }
  let lng_gap = 0.0.max(@math.PI - bound.lng.length() - 2.5 * MACHINE_EPSILON64)
  let min_abs_lat = bound.lat.lo.max(-bound.lat.hi)
  let lat_gap_south = @math.PI / 2.0 + bound.lat.lo
  let lat_gap_north = @math.PI / 2.0 - bound.lat.hi
  if min_abs_lat >= 0.0 {
    if 2.0 * min_abs_lat + lng_gap < 1.354e-15 {
      return Rect::full()
    }
  } else if lng_gap >= @math.PI / 2.0 {
    if lat_gap_south + lat_gap_north < 1.687e-15 {
      return Rect::full()
    }
  } else if lat_gap_south.max(lat_gap_north) * lng_gap < 1.765e-15 {
    return Rect::full()
  }
  let lat_expansion = 9.0 * MACHINE_EPSILON64
  let lng_expansion = if lng_gap <= 0.0 { @math.PI } else { 0.0 }
  bound
  .expanded(LatLng::from_radians(lat_expansion, lng_expansion))
  .polar_closure()
}

///|
/// Topological relation between two spherical wedges sharing a vertex `ab1`.
#derive(Eq, Debug)
pub(all) enum WedgeRel {
  WedgeEquals
  WedgeProperlyContains
  WedgeIsProperlyContained
  WedgeProperlyOverlaps
  WedgeIsDisjoint
}

///|
/// Reports the relation between non-empty wedges `A=(a0, ab1, a2)` and `B=(b0, ab1, b2)`.
pub fn wedge_relation(
  a0 : Point,
  ab1 : Point,
  a2 : Point,
  b0 : Point,
  b2 : Point,
) -> WedgeRel {
  if a0 == b0 && a2 == b2 {
    return WedgeEquals
  }
  if ordered_ccw(a0, a2, b2, ab1) {
    if ordered_ccw(b2, b0, a0, ab1) {
      return WedgeProperlyContains
    }
    if a2 == b2 {
      return WedgeIsProperlyContained
    }
    return WedgeProperlyOverlaps
  }
  if ordered_ccw(a0, b0, b2, ab1) {
    return WedgeIsProperlyContained
  }
  if ordered_ccw(a0, b0, a2, ab1) {
    return WedgeIsDisjoint
  }
  WedgeProperlyOverlaps
}

///|
/// Reports whether non-empty wedge `A=(a0, ab1, a2)` contains `B=(b0, ab1, b2)`.
pub fn wedge_contains(
  a0 : Point,
  ab1 : Point,
  a2 : Point,
  b0 : Point,
  b2 : Point,
) -> Bool {
  ordered_ccw(a2, b2, b0, ab1) && ordered_ccw(b0, a0, a2, ab1)
}

///|
/// Reports whether non-empty wedge `A=(a0, ab1, a2)` intersects `B=(b0, ab1, b2)`.
pub fn wedge_intersects(
  a0 : Point,
  ab1 : Point,
  a2 : Point,
  b0 : Point,
  b2 : Point,
) -> Bool {
  !ordered_ccw(a0, b2, b0, ab1) || !ordered_ccw(b0, a2, a0, ab1)
}

///|
fn wedge_contains_semiwedge(
  a0 : Point,
  ab1 : Point,
  a2 : Point,
  b2 : Point,
  reverse : Bool,
) -> Bool {
  if b2 == a0 || b2 == a2 {
    return (b2 == a0) == reverse
  }
  ordered_ccw(a0, a2, b2, ab1)
}

///|
fn to_frame(m : Matrix3x3, p : Point) -> Point {
  Point::from_vec(
    @r3.Vector::new(
      m.c0.vec.dot(p.vec),
      m.c1.vec.dot(p.vec),
      m.c2.vec.dot(p.vec),
    ),
  )
}
