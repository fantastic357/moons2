// Copyright 2014 Google Inc. All rights reserved.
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
// Ported and adapted from github.com/golang/geo/s2/cap.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
let default_cap_center : Point = Point::from_coords(1.0, 0.0, 0.0)

///|
/// Closed spherical cap (disc on S^2) defined by unit center and chord radius.
#derive(Eq, Debug)
pub struct Cap {
  center : Point
  radius : @s1.ChordAngle
}

///|
/// Returns the canonical empty spherical cap.
pub fn Cap::empty() -> Cap {
  { center: default_cap_center, radius: @s1.ChordAngle::negative(), }
}

///|
/// Returns the canonical full spherical cap covering the entire sphere.
pub fn Cap::full() -> Cap {
  { center: default_cap_center, radius: @s1.ChordAngle::straight(), }
}

///|
/// Constructs a cap containing a single unit point `p`.
pub fn Cap::from_point(p : Point) -> Cap {
  { center: p, radius: @s1.ChordAngle::zero(), }
}

///|
/// Constructs a cap from unit center and chord angle radius.
pub fn Cap::from_center_chord_angle(
  center : Point,
  radius : @s1.ChordAngle,
) -> Cap {
  { center, radius, }
}

///|
/// Constructs a cap from unit center and angular radius.
pub fn Cap::from_center_angle(center : Point, angle : @s1.Angle) -> Cap {
  { center, radius: @s1.ChordAngle::from_angle(angle), }
}

///|
/// Constructs a cap from unit center and cap height `h = 1 - cos(r)`.
pub fn Cap::from_center_height(center : Point, height : Double) -> Cap {
  { center, radius: @s1.ChordAngle::from_squared_length(2.0 * height), }
}

///|
/// Constructs a cap from unit center and surface area in steradians `[0, 4*pi]`.
pub fn Cap::from_center_area(center : Point, area : Double) -> Cap {
  { center, radius: @s1.ChordAngle::from_squared_length(area / @math.PI), }
}

///|
/// Reports whether this cap is valid.
pub fn Cap::is_valid(self : Cap) -> Bool {
  self.center.is_unit() && self.radius <= @s1.ChordAngle::straight()
}

///|
/// Reports whether this cap is empty.
pub fn Cap::is_empty(self : Cap) -> Bool {
  self.radius.length2() < 0.0
}

///|
/// Reports whether this cap covers the full sphere.
pub fn Cap::is_full(self : Cap) -> Bool {
  self.radius == @s1.ChordAngle::straight()
}

///|
pub fn Cap::center(self : Cap) -> Point {
  self.center
}

///|
pub fn Cap::chord_radius(self : Cap) -> @s1.ChordAngle {
  self.radius
}

///|
/// Height of the cap (`0.5 * chord_length^2`).
pub fn Cap::height(self : Cap) -> Double {
  0.5 * self.radius.length2()
}

///|
/// Angular radius of the cap as an `s1.Angle`.
pub fn Cap::radius(self : Cap) -> @s1.Angle {
  self.radius.angle()
}

///|
/// Surface area of the cap on the unit sphere (steradians).
pub fn Cap::area(self : Cap) -> Double {
  2.0 * @math.PI * 0.0.max(self.height())
}

///|
/// Reports whether `self` contains `other`.
pub fn Cap::contains(self : Cap, other : Cap) -> Bool {
  if self.is_full() || other.is_empty() {
    return true
  }
  self.radius >=
  chord_angle_between_points(self.center, other.center).add_chord(other.radius)
}

///|
/// Reports whether `self` intersects `other`.
pub fn Cap::intersects(self : Cap, other : Cap) -> Bool {
  if self.is_empty() || other.is_empty() {
    return false
  }
  self.radius.add_chord(other.radius) >=
  chord_angle_between_points(self.center, other.center)
}

///|
/// Reports whether the interior of `self` intersects `other`.
pub fn Cap::interior_intersects(self : Cap, other : Cap) -> Bool {
  if self.radius.length2() <= 0.0 || other.is_empty() {
    return false
  }
  self.radius.add_chord(other.radius) >
  chord_angle_between_points(self.center, other.center)
}

///|
/// Reports whether `self` contains unit point `p`.
pub fn Cap::contains_point(self : Cap, p : Point) -> Bool {
  chord_angle_between_points(self.center, p) <= self.radius
}

///|
/// Reports whether the interior of `self` contains unit point `p`.
pub fn Cap::interior_contains_point(self : Cap, p : Point) -> Bool {
  self.is_full() || chord_angle_between_points(self.center, p) < self.radius
}

///|
/// Returns the complement of the interior of this cap.
pub fn Cap::complement(self : Cap) -> Cap {
  if self.is_full() {
    return Cap::empty()
  }
  if self.is_empty() {
    return Cap::full()
  }
  Cap::from_center_chord_angle(
    Point::from_vec(self.center.vec.mul(-1.0)),
    @s1.ChordAngle::straight().sub_chord(self.radius),
  )
}

///|
pub fn Cap::cap_bound(self : Cap) -> Cap {
  self
}

///|
/// Returns a bounding lat-lng `Rect` for this cap.
pub fn Cap::rect_bound(self : Cap) -> Rect {
  if self.is_empty() {
    return Rect::empty()
  }
  let cap_angle = self.radius().radians()
  let mut all_lng = false
  let center_lat = point_latitude(self.center).radians()
  let mut lat_lo = center_lat - cap_angle
  let mut lat_hi = center_lat + cap_angle
  if lat_lo <= -@math.PI / 2.0 {
    lat_lo = -@math.PI / 2.0
    all_lng = true
  }
  if lat_hi >= @math.PI / 2.0 {
    lat_hi = @math.PI / 2.0
    all_lng = true
  }
  let mut lng = @s1.Interval::full()
  if !all_lng {
    let sin_a = self.radius.sin()
    let sin_c = @math.cos(center_lat)
    if sin_a <= sin_c {
      let angle_a = @math.asin(sin_a / sin_c)
      let center_lng = point_longitude(self.center).radians()
      lng = @s1.Interval::from_endpoints(
        ieee_remainder(center_lng - angle_a, 2.0 * @math.PI),
        ieee_remainder(center_lng + angle_a, 2.0 * @math.PI),
      )
    }
  }
  Rect::new(@r1.Interval::new(lat_lo, lat_hi), lng)
}

///|
pub fn Cap::equal(self : Cap, other : Cap) -> Bool {
  (self.radius == other.radius && self.center == other.center) ||
  (self.is_empty() && other.is_empty()) ||
  (self.is_full() && other.is_full())
}

///|
pub fn Cap::approx_equal(
  self : Cap,
  other : Cap,
  max_error~ : Double = 1.0e-14,
) -> Bool {
  let r2 = self.radius.length2()
  let or2 = other.radius.length2()
  (self.center.approx_equal(other.center) && (r2 - or2).abs() <= max_error) ||
  (self.is_empty() && or2 <= max_error) ||
  (other.is_empty() && r2 <= max_error) ||
  (self.is_full() && or2 >= 4.0 - max_error) ||
  (other.is_full() && r2 >= 4.0 - max_error)
}

///|
/// Expands the cap minimally to include unit point `p`.
pub fn Cap::add_point(self : Cap, p : Point) -> Cap {
  if self.is_empty() {
    return Cap::from_point(p)
  }
  let new_rad = chord_angle_between_points(self.center, p)
  if new_rad > self.radius {
    { center: self.center, radius: new_rad, }
  } else {
    self
  }
}

///|
/// Expands the cap minimally (keeping its center) to contain `other`.
pub fn Cap::add_cap(self : Cap, other : Cap) -> Cap {
  if self.is_empty() {
    return other
  }
  if other.is_empty() {
    return self
  }
  let dist = chord_angle_between_points(self.center, other.center).add_chord(
    other.radius,
  )
  let new_rad = dist.expanded(MACHINE_EPSILON64 * dist.length2())
  if new_rad > self.radius {
    { center: self.center, radius: new_rad, }
  } else {
    self
  }
}

///|
/// Expands the cap radius by `distance` (empty stays empty).
pub fn Cap::expanded(self : Cap, distance : @s1.Angle) -> Cap {
  if self.is_empty() {
    return Cap::empty()
  }
  Cap::from_center_chord_angle(
    self.center,
    self.radius.add_chord(@s1.ChordAngle::from_angle(distance)),
  )
}

///|
/// Returns the smallest cap enclosing both `self` and `other`.
pub fn Cap::union(self : Cap, other : Cap) -> Cap {
  let (c, o) = if self.radius < other.radius {
    (other, self)
  } else {
    (self, other)
  }
  if c.is_full() || o.is_empty() {
    return c
  }
  let cr = c.radius().radians()
  let orad = o.radius().radians()
  let dist = c.center.distance(o.center).radians()
  if cr >= dist + orad {
    return c
  }
  let res_rad = 0.5 * (dist + cr + orad)
  let res_center = interpolate_at_distance(
    @s1.Angle::from_radians(0.5 * (dist - cr + orad)),
    c.center,
    o.center,
  )
  Cap::from_center_angle(res_center, @s1.Angle::from_radians(res_rad))
}

///|
fn Cap::intersects_cell_interior(
  self : Cap,
  cell : Cell,
  vertices : FixedArray[Point],
) -> Bool {
  if self.radius >= @s1.ChordAngle::right() || self.is_empty() {
    return false
  }
  if cell.contains_point(self.center) {
    return true
  }
  let sin2_angle = self.radius.sin2()
  for k in 0..<4 {
    let edge = cell.edge(k).vec
    let dot = self.center.vec.dot(edge)
    if dot > 0.0 {
      continue
    }
    if dot * dot > sin2_angle * edge.norm2() {
      return false
    }
    let dir = edge.cross(self.center.vec)
    if dir.dot(vertices[k].vec) < 0.0 &&
      dir.dot(vertices[(k + 1) & 3].vec) > 0.0 {
      return true
    }
  }
  false
}

///|
/// Reports whether this cap completely contains `cell`.
pub fn Cap::contains_cell(self : Cap, cell : Cell) -> Bool {
  let verts : FixedArray[Point] = [
    cell.vertex(0),
    cell.vertex(1),
    cell.vertex(2),
    cell.vertex(3),
  ]
  for k in 0..<4 {
    if !self.contains_point(verts[k]) {
      return false
    }
  }
  !self.complement().intersects_cell_interior(cell, verts)
}

///|
/// Reports whether this cap intersects `cell`.
pub fn Cap::intersects_cell(self : Cap, cell : Cell) -> Bool {
  let verts : FixedArray[Point] = [
    cell.vertex(0),
    cell.vertex(1),
    cell.vertex(2),
    cell.vertex(3),
  ]
  for k in 0..<4 {
    if self.contains_point(verts[k]) {
      return true
    }
  }
  self.intersects_cell_interior(cell, verts)
}

///|
/// Coarse initial cell covering (4 or 6 cells) for `RegionCoverer`.
pub fn Cap::cell_union_bound(self : Cap) -> Array[CellID] {
  if self.is_empty() {
    return []
  }
  let level = min_width_metric.max_level(self.radius().radians()) - 1
  if level < 0 {
    return [
      CellID::from_face(0),
      CellID::from_face(1),
      CellID::from_face(2),
      CellID::from_face(3),
      CellID::from_face(4),
      CellID::from_face(5),
    ]
  }
  CellID::from_point(self.center).vertex_neighbors(level)
}

///|
/// True mass centroid of this cap multiplied by its area.
pub fn Cap::centroid(self : Cap) -> Point {
  if self.is_empty() {
    return Point::from_vec(@r3.Vector::zero())
  }
  let r = 1.0 - 0.5 * self.height()
  Point::from_vec(self.center.vec.mul(r * self.area()))
}

///|
pub impl Show for Cap with fn output(self, logger) {
  logger.write_string(
    "[Center=\{self.center}, Radius=\{self.radius().degrees()} deg]",
  )
}
