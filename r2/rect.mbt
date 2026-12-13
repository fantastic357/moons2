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
// Ported and adapted from github.com/golang/geo/r2/rect.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// A 2D point / vector in R^2.
#derive(Eq, Debug)
pub(all) struct Point {
  x : Double
  y : Double
}

///|
/// Constructs a 2D point.
pub fn Point::new(x : Double, y : Double) -> Point {
  { x, y, }
}

///|
/// Vector sum of `self` and `other`.
pub fn Point::add(self : Point, other : Point) -> Point {
  { x: self.x + other.x, y: self.y + other.y, }
}

///|
/// Vector difference `self - other`.
pub fn Point::sub(self : Point, other : Point) -> Point {
  { x: self.x - other.x, y: self.y - other.y, }
}

///|
/// Scalar multiplication `m * self`.
pub fn Point::mul(self : Point, m : Double) -> Point {
  { x: m * self.x, y: m * self.y, }
}

///|
/// Counterclockwise orthogonal vector with equal norm.
pub fn Point::ortho(self : Point) -> Point {
  { x: -self.y, y: self.x, }
}

///|
/// Euclidean dot product.
pub fn Point::dot(self : Point, other : Point) -> Double {
  self.x * other.x + self.y * other.y
}

///|
/// 2D scalar cross product (determinant).
pub fn Point::cross(self : Point, other : Point) -> Double {
  self.x * other.y - self.y * other.x
}

///|
/// Euclidean norm.
pub fn Point::norm(self : Point) -> Double {
  @math.hypot(self.x, self.y)
}

///|
/// Unit vector in the same direction (or zero vector if zero).
pub fn Point::normalize(self : Point) -> Point {
  if self.x == 0.0 && self.y == 0.0 {
    return self
  }
  self.mul(1.0 / self.norm())
}

///|
pub impl Show for Point with fn output(self, logger) {
  logger.write_string("(\{self.x}, \{self.y})")
}

///|
/// Closed axis-aligned rectangle in the (x, y) plane.
#derive(Eq, Debug)
pub(all) struct Rect {
  x : @r1.Interval
  y : @r1.Interval
}

///|
/// Constructs a rectangle from x and y intervals.
pub fn Rect::new(x : @r1.Interval, y : @r1.Interval) -> Rect {
  { x, y, }
}

///|
/// Returns the canonical empty rectangle.
pub fn Rect::empty() -> Rect {
  { x: @r1.Interval::empty(), y: @r1.Interval::empty(), }
}

///|
/// Constructs a minimal bounding rectangle containing `pts`.
pub fn Rect::from_points(pts : Array[Point]) -> Rect {
  if pts.is_empty() {
    return Rect::empty()
  }
  let mut r = Rect::new(
    @r1.Interval::from_point(pts[0].x),
    @r1.Interval::from_point(pts[0].y),
  )
  for i in 1..<pts.length() {
    r = r.add_point(pts[i])
  }
  r
}

///|
/// Constructs a rectangle with the given center and non-negative size.
pub fn Rect::from_center_size(center : Point, size : Point) -> Rect {
  {
    x: @r1.Interval::new(center.x - size.x / 2.0, center.x + size.x / 2.0),
    y: @r1.Interval::new(center.y - size.y / 2.0, center.y + size.y / 2.0),
  }
}

///|
/// Reports whether the rectangle is valid (x empty iff y empty).
pub fn Rect::is_valid(self : Rect) -> Bool {
  self.x.is_empty() == self.y.is_empty()
}

///|
/// Reports whether the rectangle is empty.
pub fn Rect::is_empty(self : Rect) -> Bool {
  self.x.is_empty()
}

///|
/// Returns the four corners in CCW order starting from (x.lo, y.lo).
pub fn Rect::vertices(self : Rect) -> FixedArray[Point] {
  [
    Point::new(self.x.lo, self.y.lo),
    Point::new(self.x.hi, self.y.lo),
    Point::new(self.x.hi, self.y.hi),
    Point::new(self.x.lo, self.y.hi),
  ]
}

///|
/// Returns the corner at (i in {0,1}, j in {0,1}).
pub fn Rect::vertex_ij(self : Rect, i : Int32, j : Int32) -> Point {
  let vx = if i == 1 { self.x.hi } else { self.x.lo }
  let vy = if j == 1 { self.y.hi } else { self.y.lo }
  Point::new(vx, vy)
}

///|
/// Returns the lower-left corner.
pub fn Rect::lo(self : Rect) -> Point {
  Point::new(self.x.lo, self.y.lo)
}

///|
/// Returns the upper-right corner.
pub fn Rect::hi(self : Rect) -> Point {
  Point::new(self.x.hi, self.y.hi)
}

///|
/// Returns the center point.
pub fn Rect::center(self : Rect) -> Point {
  Point::new(self.x.center(), self.y.center())
}

///|
/// Returns (width, height).
pub fn Rect::size(self : Rect) -> Point {
  Point::new(self.x.length(), self.y.length())
}

///|
/// Reports whether the closed rectangle contains `p`.
pub fn Rect::contains_point(self : Rect, p : Point) -> Bool {
  self.x.contains(p.x) && self.y.contains(p.y)
}

///|
/// Reports whether the open interior contains `p`.
pub fn Rect::interior_contains_point(self : Rect, p : Point) -> Bool {
  self.x.interior_contains(p.x) && self.y.interior_contains(p.y)
}

///|
/// Reports whether `self` contains `other`.
pub fn Rect::contains(self : Rect, other : Rect) -> Bool {
  self.x.contains_interval(other.x) && self.y.contains_interval(other.y)
}

///|
/// Reports whether the interior of `self` contains `other`.
pub fn Rect::interior_contains(self : Rect, other : Rect) -> Bool {
  self.x.interior_contains_interval(other.x) &&
  self.y.interior_contains_interval(other.y)
}

///|
/// Reports whether `self` and `other` intersect.
pub fn Rect::intersects(self : Rect, other : Rect) -> Bool {
  self.x.intersects(other.x) && self.y.intersects(other.y)
}

///|
/// Reports whether the interior of `self` intersects `other`.
pub fn Rect::interior_intersects(self : Rect, other : Rect) -> Bool {
  self.x.interior_intersects(other.x) && self.y.interior_intersects(other.y)
}

///|
/// Returns the minimal rectangle containing `self` and `p`.
pub fn Rect::add_point(self : Rect, p : Point) -> Rect {
  { x: self.x.add_point(p.x), y: self.y.add_point(p.y), }
}

///|
/// Returns the minimal rectangle containing `self` and `other`.
pub fn Rect::add_rect(self : Rect, other : Rect) -> Rect {
  { x: self.x.union(other.x), y: self.y.union(other.y), }
}

///|
/// Clamps `p` to the closest point inside a non-empty rectangle.
pub fn Rect::clamp_point(self : Rect, p : Point) -> Point {
  Point::new(self.x.clamp_point(p.x), self.y.clamp_point(p.y))
}

///|
/// Expands the rectangle by `margin.x` horizontally and `margin.y` vertically.
pub fn Rect::expanded(self : Rect, margin : Point) -> Rect {
  let xx = self.x.expanded(margin.x)
  let yy = self.y.expanded(margin.y)
  if xx.is_empty() || yy.is_empty() {
    return Rect::empty()
  }
  { x: xx, y: yy, }
}

///|
/// Expands all sides by `margin`.
pub fn Rect::expanded_by_margin(self : Rect, margin : Double) -> Rect {
  self.expanded(Point::new(margin, margin))
}

///|
/// Returns the bounding rectangle of the union of `self` and `other`.
pub fn Rect::union(self : Rect, other : Rect) -> Rect {
  { x: self.x.union(other.x), y: self.y.union(other.y), }
}

///|
/// Returns the intersection of `self` and `other`, or empty if disjoint.
pub fn Rect::intersection(self : Rect, other : Rect) -> Rect {
  let xx = self.x.intersection(other.x)
  let yy = self.y.intersection(other.y)
  if xx.is_empty() || yy.is_empty() {
    return Rect::empty()
  }
  { x: xx, y: yy, }
}

///|
/// Reports whether both interval axes are approximately equal.
pub fn Rect::approx_equal(self : Rect, other : Rect) -> Bool {
  self.x.approx_equal(other.x) && self.y.approx_equal(other.y)
}

///|
pub impl Show for Rect with fn output(self, logger) {
  logger.write_string("[Lo\{self.lo()}, Hi\{self.hi()}]")
}
