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
// Ported and adapted from github.com/golang/geo/s2/rect.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
let valid_rect_lat_range : @r1.Interval = @r1.Interval::new(
  -@math.PI / 2.0,
  @math.PI / 2.0,
)

///|
/// Closed latitude-longitude rectangle on S^2 supporting +-180 deg antimeridian wrapping.
#derive(Eq, Debug)
pub(all) struct Rect {
  lat : @r1.Interval
  lng : @s1.Interval
}

///|
pub fn Rect::new(lat : @r1.Interval, lng : @s1.Interval) -> Rect {
  { lat, lng, }
}

///|
pub fn Rect::empty() -> Rect {
  { lat: @r1.Interval::empty(), lng: @s1.Interval::empty(), }
}

///|
pub fn Rect::full() -> Rect {
  { lat: valid_rect_lat_range, lng: @s1.Interval::full(), }
}

///|
pub fn Rect::from_lat_lng(ll : LatLng) -> Rect {
  Rect::from_endpoints(ll, ll)
}

///|
/// Constructs a rectangle from lower-left `lo` and upper-right `hi`.
/// If `lo.lng > hi.lng`, the rectangle wraps across the +-180 deg antimeridian.
pub fn Rect::from_endpoints(lo : LatLng, hi : LatLng) -> Rect {
  {
    lat: @r1.Interval::new(lo.lat.radians(), hi.lat.radians()),
    lng: @s1.Interval::from_endpoints(lo.lng.radians(), hi.lng.radians()),
  }
}

///|
/// Convenience constructor from degrees `[lo_lat, lo_lng]` to `[hi_lat, hi_lng]`.
pub fn Rect::from_degrees(
  lo_lat : Double,
  lo_lng : Double,
  hi_lat : Double,
  hi_lng : Double,
) -> Rect {
  Rect::from_endpoints(
    LatLng::from_degrees(lo_lat, lo_lng),
    LatLng::from_degrees(hi_lat, hi_lng),
  )
}

///|
/// Constructs a rectangle with the given center and angular size.
pub fn Rect::from_center_size(center : LatLng, size : LatLng) -> Rect {
  let half = LatLng::from_radians(
    0.5 * size.lat.radians(),
    0.5 * size.lng.radians(),
  )
  Rect::from_lat_lng(center).expanded(half)
}

///|
pub fn Rect::is_valid(self : Rect) -> Bool {
  self.lat.lo.abs() <= @math.PI / 2.0 &&
  self.lat.hi.abs() <= @math.PI / 2.0 &&
  self.lng.is_valid() &&
  self.lat.is_empty() == self.lng.is_empty()
}

///|
pub fn Rect::is_empty(self : Rect) -> Bool {
  self.lat.is_empty()
}

///|
pub fn Rect::is_full(self : Rect) -> Bool {
  self.lat.equal(valid_rect_lat_range) && self.lng.is_full()
}

///|
pub fn Rect::is_point(self : Rect) -> Bool {
  self.lat.lo == self.lat.hi && self.lng.lo == self.lng.hi
}

///|
pub fn Rect::vertex(self : Rect, i : Int32) -> LatLng {
  match i & 3 {
    0 => LatLng::from_radians(self.lat.lo, self.lng.lo)
    1 => LatLng::from_radians(self.lat.lo, self.lng.hi)
    2 => LatLng::from_radians(self.lat.hi, self.lng.hi)
    _ => LatLng::from_radians(self.lat.hi, self.lng.lo)
  }
}

///|
pub fn Rect::lo(self : Rect) -> LatLng {
  LatLng::from_radians(self.lat.lo, self.lng.lo)
}

///|
pub fn Rect::hi(self : Rect) -> LatLng {
  LatLng::from_radians(self.lat.hi, self.lng.hi)
}

///|
pub fn Rect::center(self : Rect) -> LatLng {
  LatLng::from_radians(self.lat.center(), self.lng.center())
}

///|
pub fn Rect::size(self : Rect) -> LatLng {
  LatLng::from_radians(self.lat.length(), self.lng.length())
}

///|
/// Surface area on the unit sphere (steradians).
pub fn Rect::area(self : Rect) -> Double {
  if self.is_empty() {
    return 0.0
  }
  self.lng.length() * (@math.sin(self.lat.hi) - @math.sin(self.lat.lo)).abs()
}

///|
/// Minimally expands the rectangle to include `ll`.
pub fn Rect::add_point(self : Rect, ll : LatLng) -> Rect {
  if !ll.is_valid() {
    return self
  }
  {
    lat: self.lat.add_point(ll.lat.radians()),
    lng: self.lng.add_point(ll.lng.radians()),
  }
}

///|
/// Expands the rectangle by `margin.lat` and `margin.lng` on each side.
pub fn Rect::expanded(self : Rect, margin : LatLng) -> Rect {
  let lat = self.lat.expanded(margin.lat.radians())
  let lng = self.lng.expanded(margin.lng.radians())
  if lat.is_empty() || lng.is_empty() {
    return Rect::empty()
  }
  { lat: lat.intersection(valid_rect_lat_range), lng, }
}

///|
/// Expands the rectangle to contain all points within spherical angle `distance`.
pub fn Rect::expanded_by_distance(self : Rect, distance : @s1.Angle) -> Rect {
  if distance.radians() >= 0.0 {
    let lat_exp = self.lat.expanded(distance.radians())
    if lat_exp.lo <= -@math.PI / 2.0 || lat_exp.hi >= @math.PI / 2.0 {
      return {
        lat: lat_exp.intersection(valid_rect_lat_range),
        lng: @s1.Interval::full(),
      }
    }
    let max_lat = lat_exp.lo.abs().max(lat_exp.hi.abs())
    let sin_d = @math.sin(distance.radians())
    let cos_lat = @math.cos(max_lat)
    let lng = if sin_d >= cos_lat {
      @s1.Interval::full()
    } else {
      self.lng.expanded(@math.asin(sin_d / cos_lat))
    }
    return { lat: lat_exp.intersection(valid_rect_lat_range), lng, }
  }
  self.expanded(LatLng::new(distance, distance))
}

///|
/// Expands longitude to full [-pi, pi] if the rectangle touches either pole.
pub fn Rect::polar_closure(self : Rect) -> Rect {
  if self.lat.lo == -@math.PI / 2.0 || self.lat.hi == @math.PI / 2.0 {
    return { lat: self.lat, lng: @s1.Interval::full(), }
  }
  self
}

///|
pub fn Rect::union(self : Rect, other : Rect) -> Rect {
  { lat: self.lat.union(other.lat), lng: self.lng.union(other.lng), }
}

///|
pub fn Rect::intersection(self : Rect, other : Rect) -> Rect {
  let lat = self.lat.intersection(other.lat)
  let lng = self.lng.intersection(other.lng)
  if lat.is_empty() || lng.is_empty() {
    return Rect::empty()
  }
  { lat, lng, }
}

///|
pub fn Rect::intersects(self : Rect, other : Rect) -> Bool {
  self.lat.intersects(other.lat) && self.lng.intersects(other.lng)
}

///|
pub fn Rect::contains(self : Rect, other : Rect) -> Bool {
  self.lat.contains_interval(other.lat) && self.lng.contains_interval(other.lng)
}

///|
pub fn Rect::interior_contains(self : Rect, other : Rect) -> Bool {
  self.lat.interior_contains_interval(other.lat) &&
  self.lng.interior_contains_interval(other.lng)
}

///|
pub fn Rect::contains_lat_lng(self : Rect, ll : LatLng) -> Bool {
  if !ll.is_valid() {
    return false
  }
  self.lat.contains(ll.lat.radians()) && self.lng.contains(ll.lng.radians())
}

///|
pub fn Rect::interior_contains_lat_lng(self : Rect, ll : LatLng) -> Bool {
  if !ll.is_valid() {
    return false
  }
  self.lat.interior_contains(ll.lat.radians()) &&
  self.lng.interior_contains(ll.lng.radians())
}

///|
pub fn Rect::contains_point(self : Rect, p : Point) -> Bool {
  self.contains_lat_lng(LatLng::from_point(p))
}

///|
pub fn Rect::rect_bound(self : Rect) -> Rect {
  self
}

///|
/// Bounding spherical `Cap` of this rectangle.
pub fn Rect::cap_bound(self : Rect) -> Cap {
  if self.is_empty() {
    return Cap::empty()
  }
  let (pole_z, pole_angle) = if self.lat.hi + self.lat.lo < 0.0 {
    (-1.0, @math.PI / 2.0 + self.lat.hi)
  } else {
    (1.0, @math.PI / 2.0 - self.lat.lo)
  }
  let pole_cap = Cap::from_center_angle(
    Point::from_vec(@r3.Vector::new(0.0, 0.0, pole_z)),
    @s1.Angle::from_radians(pole_angle),
  )
  if ieee_remainder(self.lng.hi - self.lng.lo, 2.0 * @math.PI) >= 0.0 &&
    self.lng.hi - self.lng.lo <= @math.PI {
    let mid_cap = Cap::from_point(self.center().to_point())
      .add_point(self.lo().to_point())
      .add_point(self.hi().to_point())
    if mid_cap.height() < pole_cap.height() {
      return mid_cap
    }
  }
  pole_cap
}

///|
pub fn Rect::cell_union_bound(self : Rect) -> Array[CellID] {
  self.cap_bound().cell_union_bound()
}

///|
pub fn Rect::contains_cell(self : Rect, c : Cell) -> Bool {
  self.contains(c.rect_bound())
}

///|
fn intersects_lat_edge(
  a : Point,
  b : Point,
  lat : @s1.Angle,
  lng : @s1.Interval,
) -> Bool {
  let mut z = a.point_cross(b).normalize()
  if z.z() < 0.0 {
    z = Point::from_vec(z.vec.mul(-1.0))
  }
  let y = z.point_cross(Point::from_coords(0.0, 0.0, 1.0)).normalize()
  let x = y.vec.cross(z.vec)
  let sin_lat = @math.sin(lat.radians())
  if sin_lat.abs() >= x.z {
    return false
  }
  let cos_theta = sin_lat / x.z
  let sin_theta = 0.0.max(1.0 - cos_theta * cos_theta).sqrt()
  let theta = @math.atan2(sin_theta, cos_theta)
  let ab_theta = @s1.Interval::from_point_pair(
    @math.atan2(a.vec.dot(y.vec), a.vec.dot(x)),
    @math.atan2(b.vec.dot(y.vec), b.vec.dot(x)),
  )
  if ab_theta.contains(theta) {
    let isect = x.mul(cos_theta).add(y.vec.mul(sin_theta))
    if lng.contains(@math.atan2(isect.y, isect.x)) {
      return true
    }
  }
  if ab_theta.contains(-theta) {
    let isect = x.mul(cos_theta).sub(y.vec.mul(sin_theta))
    if lng.contains(@math.atan2(isect.y, isect.x)) {
      return true
    }
  }
  false
}

///|
fn intersects_lng_edge(
  a : Point,
  b : Point,
  lat : @r1.Interval,
  lng : @s1.Angle,
) -> Bool {
  crossing_sign(
    a,
    b,
    LatLng::new(@s1.Angle::from_radians(lat.lo), lng).to_point(),
    LatLng::new(@s1.Angle::from_radians(lat.hi), lng).to_point(),
  ) ==
  Cross
}

///|
/// Exact test for whether this lat-lng rectangle intersects `cell`.
pub fn Rect::intersects_cell(self : Rect, c : Cell) -> Bool {
  if self.is_empty() {
    return false
  }
  if self.contains_point(Point::from_vec(c.id.raw_point())) {
    return true
  }
  if c.contains_point(self.center().to_point()) {
    return true
  }
  if !self.intersects(c.rect_bound()) {
    return false
  }
  let verts : FixedArray[Point] = [
    c.vertex(0),
    c.vertex(1),
    c.vertex(2),
    c.vertex(3),
  ]
  let lls : FixedArray[LatLng] = [
    LatLng::from_point(verts[0]),
    LatLng::from_point(verts[1]),
    LatLng::from_point(verts[2]),
    LatLng::from_point(verts[3]),
  ]
  for i in 0..<4 {
    if self.contains_lat_lng(lls[i]) {
      return true
    }
    if c.contains_point(self.vertex(i).to_point()) {
      return true
    }
  }
  for i in 0..<4 {
    let next = (i + 1) & 3
    let edge_lng = @s1.Interval::from_endpoints(
      lls[i].lng.radians(),
      lls[next].lng.radians(),
    )
    if !self.lng.intersects(edge_lng) {
      continue
    }
    let a = verts[i]
    let b = verts[next]
    if edge_lng.contains(self.lng.lo) &&
      intersects_lng_edge(a, b, self.lat, @s1.Angle::from_radians(self.lng.lo)) {
      return true
    }
    if edge_lng.contains(self.lng.hi) &&
      intersects_lng_edge(a, b, self.lat, @s1.Angle::from_radians(self.lng.hi)) {
      return true
    }
    if intersects_lat_edge(a, b, @s1.Angle::from_radians(self.lat.lo), self.lng) {
      return true
    }
    if intersects_lat_edge(a, b, @s1.Angle::from_radians(self.lat.hi), self.lng) {
      return true
    }
  }
  false
}

///|
/// Minimum spherical distance from `ll` to this rectangle.
pub fn Rect::distance_to_lat_lng(self : Rect, ll : LatLng) -> @s1.Angle {
  if self.lng.contains(ll.lng.radians()) {
    let d = 0.0
      .max(ll.lat.radians() - self.lat.hi)
      .max(self.lat.lo - ll.lat.radians())
    return @s1.Angle::from_radians(d)
  }
  let i = @s1.Interval::from_endpoints(
    self.lng.hi,
    self.lng.complement_center(),
  )
  let rect_lng = if i.contains(ll.lng.radians()) {
    self.lng.hi
  } else {
    self.lng.lo
  }
  let lo = LatLng::from_radians(self.lat.lo, rect_lng)
  let hi = LatLng::from_radians(self.lat.hi, rect_lng)
  distance_from_segment(ll.to_point(), lo.to_point(), hi.to_point())
}

///|
/// True mass centroid of this rectangle multiplied by its surface area.
pub fn Rect::centroid(self : Rect) -> Point {
  if self.is_empty() {
    return Point::from_vec(@r3.Vector::zero())
  }
  let z1 = @math.sin(self.lat.lo)
  let z2 = @math.sin(self.lat.hi)
  let r1 = @math.cos(self.lat.lo)
  let r2 = @math.cos(self.lat.hi)
  let alpha = 0.5 * self.lng.length()
  let r0 = @math.sin(alpha) * (r2 * z2 - r1 * z1 + self.lat.length())
  let lng = self.lng.center()
  let z = alpha * (z2 + z1) * (z2 - z1)
  Point::from_vec(@r3.Vector::new(r0 * @math.cos(lng), r0 * @math.sin(lng), z))
}

///|
pub fn Rect::approx_equal(
  self : Rect,
  other : Rect,
  max_error~ : Double = @r1.EPSILON,
) -> Bool {
  self.lat.approx_equal(other.lat, max_error~) &&
  self.lng.approx_equal(other.lng, max_error~)
}

///|
pub impl Show for Rect with fn output(self, logger) {
  logger.write_string("[Lo\{self.lo()}, Hi\{self.hi()}]")
}
