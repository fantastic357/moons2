// Copyright 2015 Google Inc. All rights reserved.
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
// Ported and adapted from github.com/golang/geo/s2/loop.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
let empty_loop_point : Point = Point::from_vec(@r3.Vector::new(0.0, 0.0, 1.0))

///|
let full_loop_point : Point = Point::from_vec(@r3.Vector::new(0.0, 0.0, -1.0))

///|
/// A simple spherical polygon (closed geodesic vertex chain) whose interior lies
/// to the left (CCW) of its directed edges.
#derive(Eq, Debug)
pub struct Loop {
  mut vertices : Array[Point]
  mut origin_inside : Bool
  mut depth : Int32
  mut bound : Rect
  mut subregion_bound : Rect
}

///|
/// Returns the special empty `Loop` containing no points.
pub fn Loop::empty() -> Loop {
  {
    vertices: [empty_loop_point],
    origin_inside: false,
    depth: 0,
    bound: Rect::empty(),
    subregion_bound: Rect::empty(),
  }
}

///|
/// Returns the special full `Loop` containing all points on the sphere.
pub fn Loop::full() -> Loop {
  {
    vertices: [full_loop_point],
    origin_inside: true,
    depth: 0,
    bound: Rect::full(),
    subregion_bound: Rect::full(),
  }
}

///|
/// Constructs a `Loop` from unit points (copies input). An empty array produces `Loop::empty()`.
pub fn Loop::from_points(pts : Array[Point]) -> Loop {
  if pts.is_empty() {
    return Loop::empty()
  }
  let l : Loop = {
    vertices: pts.copy(),
    origin_inside: false,
    depth: 0,
    bound: Rect::empty(),
    subregion_bound: Rect::empty(),
  }
  l.init_origin_and_bound()
  l
}

///|
/// Constructs a `Loop` from `LatLng` coordinates.
pub fn Loop::from_lat_lngs(pts : Array[LatLng]) -> Loop {
  let out : Array[Point] = Array(capacity=pts.length())
  for ll in pts {
    out.push(ll.to_point())
  }
  Loop::from_points(out)
}

///|
/// Constructs a `Loop` matching the 4 CCW corner vertices of `cell`.
pub fn Loop::from_cell(cell : Cell) -> Loop {
  Loop::from_points([
    cell.vertex(0),
    cell.vertex(1),
    cell.vertex(2),
    cell.vertex(3),
  ])
}

///|
/// Constructs a regular spherical polygon centered at `center` with angular `radius`
/// and `num_vertices` evenly spaced CCW vertices.
pub fn Loop::regular_loop(
  center : Point,
  radius : @s1.Angle,
  num_vertices : Int32,
) -> Loop {
  Loop::from_points(regular_points(center, radius, num_vertices))
}

///|
/// Returns an independent deep copy of this loop.
pub fn Loop::clone(self : Loop) -> Loop {
  {
    vertices: self.vertices.copy(),
    origin_inside: self.origin_inside,
    depth: self.depth,
    bound: self.bound,
    subregion_bound: self.subregion_bound,
  }
}

///|
/// Reports whether this is either the special empty or full loop.
pub fn Loop::is_empty_or_full(self : Loop) -> Bool {
  self.vertices.length() == 1
}

///|
/// Reports whether this is the special empty loop.
pub fn Loop::is_empty(self : Loop) -> Bool {
  self.is_empty_or_full() && !self.origin_inside
}

///|
/// Reports whether this is the special full loop.
pub fn Loop::is_full(self : Loop) -> Bool {
  self.is_empty_or_full() && self.origin_inside
}

///|
/// Reports whether this loop contains `Point::origin()`.
pub fn Loop::contains_origin(self : Loop) -> Bool {
  self.origin_inside
}

///|
/// Returns the nesting depth (even = shell, odd = hole).
pub fn Loop::depth(self : Loop) -> Int32 {
  self.depth
}

///|
/// Reports whether this loop represents a hole (odd nesting depth).
pub fn Loop::is_hole(self : Loop) -> Bool {
  (self.depth & 1) != 0
}

///|
/// Returns `-1` if this loop is a hole, `+1` if it is a shell.
pub fn Loop::sign(self : Loop) -> Int32 {
  if self.is_hole() {
    -1
  } else {
    1
  }
}

///|
/// Returns the number of vertices (1 for special empty/full loops).
pub fn Loop::num_vertices(self : Loop) -> Int32 {
  self.vertices.length()
}

///|
/// Returns the number of edges (0 for empty/full loops).
pub fn Loop::num_edges(self : Loop) -> Int32 {
  if self.is_empty_or_full() {
    0
  } else {
    self.vertices.length()
  }
}

///|
/// Returns a copy of the vertices.
pub fn Loop::vertices(self : Loop) -> Array[Point] {
  self.vertices.copy()
}

///|
/// Returns the `i`-th vertex modulo `num_vertices`.
pub fn Loop::vertex(self : Loop, i : Int32) -> Point {
  let n = self.vertices.length()
  let mut idx = i % n
  if idx < 0 {
    idx += n
  }
  self.vertices[idx]
}

///|
/// Returns the `i`-th vertex in shell-oriented order (reversed for holes so that
/// the polygon interior always lies to the left).
pub fn Loop::oriented_vertex(self : Loop, i : Int32) -> Point {
  let n = self.vertices.length()
  let mut j = i % n
  if j < 0 {
    j += n
  }
  if self.is_hole() {
    j = n - 1 - j
  }
  self.vertices[j]
}

///|
fn Loop::brute_force_contains_point(self : Loop, p : Point) -> Bool {
  if self.is_empty_or_full() {
    return self.origin_inside
  }
  let n = self.vertices.length()
  if n < 3 {
    return false
  }
  let mut inside = self.origin_inside
  let crosser = EdgeCrosser::new_chain(Point::origin(), p, self.vertices[0])
  for i in 1..<=n {
    inside = inside != crosser.edge_or_vertex_chain_crossing(self.vertex(i))
  }
  inside
}

///|
fn Loop::init_origin_and_bound(self : Loop) -> Unit {
  let n = self.vertices.length()
  if n < 3 {
    if !self.is_empty_or_full() {
      self.origin_inside = false
      self.bound = Rect::empty()
      self.subregion_bound = Rect::empty()
      return
    }
    self.origin_inside = self.vertices[0].z() < 0.0
  } else {
    let v1_inside = self.vertices[0] != self.vertices[1] &&
      self.vertices[2] != self.vertices[1] &&
      angle_contains_vertex(
        self.vertices[0],
        self.vertices[1],
        self.vertices[2],
      )
    self.origin_inside = false
    if v1_inside != self.brute_force_contains_point(self.vertices[1]) {
      self.origin_inside = true
    }
  }
  self.init_bound()
}

///|
fn Loop::init_bound(self : Loop) -> Unit {
  if self.vertices.is_empty() {
    self.vertices = [empty_loop_point]
    self.origin_inside = false
    self.bound = Rect::empty()
    self.subregion_bound = Rect::empty()
    return
  }
  if self.is_empty_or_full() {
    if self.is_empty() {
      self.bound = Rect::empty()
    } else {
      self.bound = Rect::full()
    }
    self.subregion_bound = self.bound
    return
  }
  let bounder = RectBounder::new()
  let n = self.vertices.length()
  for i in 0..<=n {
    bounder.add_point(self.vertex(i))
  }
  let mut b = bounder.rect_bound()
  let north_pole = Point::from_vec(@r3.Vector::new(0.0, 0.0, 1.0))
  let south_pole = Point::from_vec(@r3.Vector::new(0.0, 0.0, -1.0))
  if self.brute_force_contains_point(north_pole) {
    b = Rect::new(
      @r1.Interval::new(b.lat.lo, @math.PI / 2.0),
      @s1.Interval::full(),
    )
  }
  if b.lng.is_full() && self.brute_force_contains_point(south_pole) {
    b = Rect::new(@r1.Interval::new(-@math.PI / 2.0, b.lat.hi), b.lng)
  }
  self.bound = b
  self.subregion_bound = expand_for_subregions(b)
}

///|
/// Returns the conservative bounding `Rect` for this loop.
pub fn Loop::rect_bound(self : Loop) -> Rect {
  self.bound
}

///|
/// Returns the conservative bounding `Cap` for this loop.
pub fn Loop::cap_bound(self : Loop) -> Cap {
  self.bound.cap_bound()
}

///|
/// Returns a small set of `CellID`s covering this loop.
pub fn Loop::cell_union_bound(self : Loop) -> Array[CellID] {
  self.cap_bound().cell_union_bound()
}

///|
/// Reports whether this loop contains `p` (semi-open boundary model).
pub fn Loop::contains_point(self : Loop, p : Point) -> Bool {
  if !self.bound.contains_point(p) {
    return false
  }
  self.brute_force_contains_point(p)
}

///|
fn Loop::boundary_approx_intersects_cell(self : Loop, target : Cell) -> Bool {
  if self.is_empty_or_full() {
    return false
  }
  let max_error = FACE_CLIP_ERROR_UV_COORD + INTERSECTS_RECT_ERROR_UV_DIST
  let bound = target.bound_uv().expanded_by_margin(max_error)
  let n = self.vertices.length()
  let face = target.face()
  for i in 0..<n {
    match
      clip_to_padded_face(self.vertex(i), self.vertex(i + 1), face, max_error) {
      Some((v0, v1)) => if edge_intersects_rect(v0, v1, bound) { return true }
      None => ()
    }
  }
  false
}

///|
/// Reports whether this loop completely contains `target`.
pub fn Loop::contains_cell(self : Loop, target : Cell) -> Bool {
  if self.is_empty() {
    return false
  }
  if self.is_full() {
    return true
  }
  if !self.bound.intersects(target.rect_bound()) {
    return false
  }
  if self.boundary_approx_intersects_cell(target) {
    return false
  }
  self.contains_point(target.center())
}

///|
/// Reports whether this loop intersects `target`.
pub fn Loop::intersects_cell(self : Loop, target : Cell) -> Bool {
  if self.is_empty() {
    return false
  }
  if self.is_full() {
    return true
  }
  if !self.bound.intersects(target.rect_bound()) {
    return false
  }
  if self.boundary_approx_intersects_cell(target) {
    return true
  }
  self.contains_point(target.center())
}

///|
/// Returns the canonical starting vertex index and traversal direction (+1 or -1)
/// invariant under cyclic rotation and vertex reversal.
pub fn Loop::canonical_first_vertex(self : Loop) -> (Int32, Int32) {
  let n = self.vertices.length()
  let mut first = 0
  for i in 1..<n {
    if self.vertices[i] < self.vertices[first] {
      first = i
    }
  }
  if self.vertex(first + 1) < self.vertex(first + n - 1) {
    (first, 1)
  } else {
    (first + n, -1)
  }
}

///|
/// Returns the sum of exterior turning angles at all vertices (geodesic curvature).
/// Positive for CCW loops covering < 2*pi, negative for CW loops covering > 2*pi.
pub fn Loop::turning_angle(self : Loop) -> Double {
  if self.is_empty_or_full() {
    return if self.origin_inside { -2.0 * @math.PI } else { 2.0 * @math.PI }
  }
  let n = self.vertices.length()
  if n < 3 {
    return 0.0
  }
  let (first, dir) = self.canonical_first_vertex()
  let mut i = first
  let mut sum = turn_angle(
    self.vertex(i + n - dir),
    self.vertex(i),
    self.vertex(i + dir),
  ).radians()
  let mut comp = 0.0
  let mut rem = n - 1
  while rem > 0 {
    i += dir
    let mut ang = turn_angle(
      self.vertex(i - dir),
      self.vertex(i),
      self.vertex(i + dir),
    ).radians()
    let old_sum = sum
    ang += comp
    sum += ang
    comp = old_sum - sum + ang
    rem -= 1
  }
  let max_curvature = 2.0 * @math.PI - 4.0 * MACHINE_EPSILON64
  (-max_curvature).max(max_curvature.min(dir.to_double() * (sum + comp)))
}

///|
fn Loop::turning_angle_max_error(self : Loop) -> Double {
  11.25 * MACHINE_EPSILON64 * self.vertices.length().to_double()
}

///|
/// Reports whether this loop encloses at most half the sphere (area <= 2*pi).
pub fn Loop::is_normalized(self : Loop) -> Bool {
  if self.bound.lng.length() < @math.PI {
    return true
  }
  self.turning_angle() >= -self.turning_angle_max_error()
}

///|
/// Reverses this loop in place, replacing it by its spherical complement.
pub fn Loop::invert(self : Loop) -> Unit {
  if self.is_empty_or_full() {
    self.vertices[0] = if self.is_full() {
      empty_loop_point
    } else {
      full_loop_point
    }
  } else {
    self.vertices.rev_in_place()
  }
  self.origin_inside = !self.origin_inside
  if self.bound.lat.lo > -@math.PI / 2.0 && self.bound.lat.hi < @math.PI / 2.0 {
    self.bound = Rect::full()
    self.subregion_bound = self.bound
  } else {
    self.init_bound()
  }
}

///|
/// Inverts this loop in place if its area exceeds 2*pi so that it encloses <= 2*pi.
pub fn Loop::normalize(self : Loop) -> Unit {
  if !self.is_normalized() {
    self.invert()
  }
}

///|
fn Loop::surface_integral_double(
  self : Loop,
  f : (Point, Point, Point) -> Double,
) -> Double {
  let n = self.vertices.length()
  if n < 3 {
    return 0.0
  }
  let max_length = @math.PI - 1.0e-5
  let mut sum = 0.0
  let mut origin = self.vertices[0]
  for i in 1..<(n - 1) {
    if self.vertices[i + 1].distance(origin).radians() > max_length {
      let old_origin = origin
      if origin == self.vertices[0] {
        origin = self.vertices[0].point_cross(self.vertices[i]).normalize()
      } else if self.vertices[i].distance(self.vertices[0]).radians() <
        max_length {
        origin = self.vertices[0]
      } else {
        origin = Point::from_vec(self.vertices[0].vec.cross(old_origin.vec))
        sum += f(self.vertices[0], old_origin, origin)
      }
      sum += f(old_origin, self.vertices[i], origin)
    }
    sum += f(origin, self.vertices[i], self.vertices[i + 1])
  }
  if origin != self.vertices[0] {
    sum += f(origin, self.vertices[n - 1], self.vertices[0])
  }
  sum
}

///|
fn Loop::surface_integral_point(
  self : Loop,
  f : (Point, Point, Point) -> Point,
) -> Point {
  let n = self.vertices.length()
  if n < 3 {
    return Point::from_vec(@r3.Vector::zero())
  }
  let max_length = @math.PI - 1.0e-5
  let mut sum = @r3.Vector::zero()
  let mut origin = self.vertices[0]
  for i in 1..<(n - 1) {
    if self.vertices[i + 1].distance(origin).radians() > max_length {
      let old_origin = origin
      if origin == self.vertices[0] {
        origin = self.vertices[0].point_cross(self.vertices[i]).normalize()
      } else if self.vertices[i].distance(self.vertices[0]).radians() <
        max_length {
        origin = self.vertices[0]
      } else {
        origin = Point::from_vec(self.vertices[0].vec.cross(old_origin.vec))
        sum = sum.add(f(self.vertices[0], old_origin, origin).vec)
      }
      sum = sum.add(f(old_origin, self.vertices[i], origin).vec)
    }
    sum = sum.add(f(origin, self.vertices[i], self.vertices[i + 1]).vec)
  }
  if origin != self.vertices[0] {
    sum = sum.add(f(origin, self.vertices[n - 1], self.vertices[0]).vec)
  }
  Point::from_vec(sum)
}

///|
/// Returns the spherical area of the loop interior in steradians `[0, 4*pi]`.
pub fn Loop::area(self : Loop) -> Double {
  if self.is_empty_or_full() {
    return if self.origin_inside { 4.0 * @math.PI } else { 0.0 }
  }
  let mut area = self.surface_integral_double(signed_area)
  let max_error = self.turning_angle_max_error()
  if area < 0.0 {
    area += 4.0 * @math.PI
  }
  if area > 4.0 * @math.PI {
    area = 4.0 * @math.PI
  }
  if area < 0.0 {
    area = 0.0
  }
  if area < max_error && !self.is_normalized() {
    return 4.0 * @math.PI
  }
  if area > 4.0 * @math.PI - max_error && self.is_normalized() {
    return 0.0
  }
  area
}

///|
/// Returns the true centroid of this loop scaled by its area.
pub fn Loop::centroid(self : Loop) -> Point {
  self.surface_integral_point(true_centroid)
}

///|
/// Finds vertex `p` in `1..=num_vertices`, or `None` if absent.
fn Loop::find_vertex(self : Loop, p : Point) -> Int32? {
  let n = self.vertices.length()
  for i in 1..<=n {
    if self.vertex(i) == p {
      return Some(i)
    }
  }
  None
}

///|
/// Reports whether two loops have identical boundaries (up to cyclic rotation).
pub fn Loop::boundary_equal(self : Loop, other : Loop) -> Bool {
  if self.vertices.length() != other.vertices.length() {
    return false
  }
  if self.is_empty_or_full() {
    return self.is_empty() == other.is_empty()
  }
  let n = self.vertices.length()
  for offset in 0..<n {
    if self.vertices[offset] == other.vertices[0] {
      let mut all_match = true
      for i in 0..<n {
        if self.vertex(i + offset) != other.vertices[i] {
          all_match = false
          break
        }
      }
      return all_match
    }
  }
  false
}

///|
/// Helper testing all edge pairs of `a` and `b` for crossings or shared-vertex wedge conflicts.
fn check_loop_crossings(
  a : Loop,
  b : Loop,
  wedges_cross : (Point, Point, Point, Point, Point) -> Bool,
) -> (Bool, Bool) {
  let na = a.vertices.length()
  let nb = b.vertices.length()
  let mut found_shared = false
  for i in 0..<na {
    let a0 = a.vertex(i)
    let a1 = a.vertex(i + 1)
    let crosser = EdgeCrosser::new_chain(a0, a1, b.vertex(0))
    for j in 0..<nb {
      let b1 = b.vertex(j + 1)
      let c = crosser.chain_crossing_sign(b1)
      if c == DoNotCross {
        continue
      }
      if c == Cross {
        return (true, found_shared)
      }
      // Shared vertex: handle each shared vertex once when a1 == b1.
      if a1 == b1 {
        found_shared = true
        if wedges_cross(a0, a1, a.vertex(i + 2), b.vertex(j), b.vertex(j + 2)) {
          return (true, found_shared)
        }
      }
    }
  }
  (false, found_shared)
}

///|
/// Reports whether this loop contains `other` (assuming valid non-crossing polygon loops).
pub fn Loop::contains_nested(self : Loop, other : Loop) -> Bool {
  if !self.subregion_bound.contains(other.bound) {
    return false
  }
  if self.is_empty_or_full() || other.num_vertices() < 2 {
    return self.is_full() || other.is_empty()
  }
  match self.find_vertex(other.vertex(1)) {
    None => self.contains_point(other.vertex(1))
    Some(m) =>
      wedge_contains(
        self.vertex(m - 1),
        self.vertex(m),
        self.vertex(m + 1),
        other.vertex(0),
        other.vertex(2),
      )
  }
}

///|
/// Reports whether the region contained by `self` is a superset of `other`.
pub fn Loop::contains_loop(self : Loop, other : Loop) -> Bool {
  if !self.subregion_bound.contains(other.bound) {
    return false
  }
  if self.is_empty_or_full() || other.is_empty_or_full() {
    return self.is_full() || other.is_empty()
  }
  let (crossed, found_shared) = check_loop_crossings(self, other, fn(
    a0,
    ab1,
    a2,
    b0,
    b2,
  ) {
    !wedge_contains(a0, ab1, a2, b0, b2)
  })
  if crossed {
    return false
  }
  if found_shared {
    return true
  }
  if !self.contains_point(other.vertex(0)) {
    return false
  }
  if (
      other.subregion_bound.contains(self.bound) ||
      other.bound.union(self.bound).is_full()
    ) &&
    other.contains_point(self.vertex(0)) {
    return false
  }
  true
}

///|
/// Reports whether the regions contained by `self` and `other` intersect.
pub fn Loop::intersects_loop(self : Loop, other : Loop) -> Bool {
  if !self.bound.intersects(other.bound) {
    return false
  }
  if self.is_empty_or_full() || other.is_empty_or_full() {
    return !self.is_empty() && !other.is_empty()
  }
  let (crossed, found_shared) = check_loop_crossings(self, other, fn(
    a0,
    ab1,
    a2,
    b0,
    b2,
  ) {
    wedge_intersects(a0, ab1, a2, b0, b2)
  })
  if crossed {
    return true
  }
  if found_shared {
    return false
  }
  if self.subregion_bound.contains(other.bound) ||
    self.bound.union(other.bound).is_full() {
    if self.contains_point(other.vertex(0)) {
      return true
    }
  }
  if other.subregion_bound.contains(self.bound) {
    if other.contains_point(self.vertex(0)) {
      return true
    }
  }
  false
}

///|
/// Compares `self` against `other`'s boundary: returns `+1` if `self` contains
/// `other`'s boundary, `-1` if it excludes it, and `0` if their boundaries cross.
fn Loop::compare_boundary(self : Loop, other : Loop) -> Int32 {
  if !self.bound.intersects(other.bound) {
    return -1
  }
  if self.is_full() {
    return 1
  }
  if other.is_full() {
    return -1
  }
  let reverse = other.is_hole()
  let mut contains_edge = false
  let mut excludes_edge = false
  let (crossed, found_shared) = check_loop_crossings(self, other, fn(
    a0,
    ab1,
    a2,
    _b0,
    b2,
  ) {
    if wedge_contains_semiwedge(a0, ab1, a2, b2, reverse) {
      contains_edge = true
    } else {
      excludes_edge = true
    }
    contains_edge && excludes_edge
  })
  if crossed {
    return 0
  }
  if found_shared {
    return if contains_edge { 1 } else { -1 }
  }
  if self.contains_point(other.vertex(0)) {
    1
  } else {
    -1
  }
}

///|
fn Loop::contains_non_crossing_boundary(
  self : Loop,
  other : Loop,
  reverse_other : Bool,
) -> Bool {
  if !self.bound.intersects(other.bound) {
    return false
  }
  if self.is_full() {
    return true
  }
  if other.is_full() {
    return false
  }
  match self.find_vertex(other.vertex(0)) {
    None => self.contains_point(other.vertex(0))
    Some(m) =>
      wedge_contains_semiwedge(
        self.vertex(m - 1),
        self.vertex(m),
        self.vertex(m + 1),
        other.vertex(1),
        reverse_other,
      )
  }
}

///|
/// Returns the minimum geodesic distance from `p` to this loop's boundary edges.
/// Returns `Angle::from_radians(PI)` for empty or full loops.
pub fn Loop::distance_to_boundary(self : Loop, p : Point) -> @s1.Angle {
  if self.is_empty_or_full() {
    return @s1.Angle::from_radians(@math.PI)
  }
  let n = self.vertices.length()
  let mut min_d = @s1.ChordAngle::inf()
  for i in 0..<n {
    let (d, _) = update_min_distance(
      p,
      self.vertex(i),
      self.vertex(i + 1),
      min_d,
    )
    min_d = d
  }
  min_d.angle()
}

///|
/// Returns the geodesic distance from `p` to this loop (`0` if `p` is contained).
pub fn Loop::distance(self : Loop, p : Point) -> @s1.Angle {
  if self.contains_point(p) {
    return @s1.Angle::from_radians(0.0)
  }
  self.distance_to_boundary(p)
}

///|
/// Projects `p` onto the closest point on this loop's boundary.
pub fn Loop::project_to_boundary(self : Loop, p : Point) -> Point {
  if self.is_empty_or_full() {
    return p
  }
  let n = self.vertices.length()
  let mut min_d = @s1.ChordAngle::inf()
  let mut best_i = 0
  for i in 0..<n {
    let (d, updated) = update_min_distance(
      p,
      self.vertex(i),
      self.vertex(i + 1),
      min_d,
    )
    if updated {
      min_d = d
      best_i = i
    }
  }
  project(p, self.vertex(best_i), self.vertex(best_i + 1))
}

///|
/// Projects `p` onto the loop (returns `p` unchanged if `p` is inside).
pub fn Loop::project(self : Loop, p : Point) -> Point {
  if self.contains_point(p) {
    return p
  }
  self.project_to_boundary(p)
}

///|
/// Checks loop validity without non-adjacent crossing checks.
fn Loop::validate_basic(self : Loop) -> Unit raise S2Error {
  let n = self.vertices.length()
  for i in 0..<n {
    if !self.vertices[i].is_unit() {
      raise NonUnitVertex(i)
    }
  }
  if n < 3 {
    if self.is_empty_or_full() {
      return
    }
    raise TooFewVertices(n)
  }
  for i in 0..<n {
    let v = self.vertices[i]
    let next_v = self.vertex(i + 1)
    if v == next_v {
      raise DegenerateEdge(i)
    }
    if v == Point::from_vec(next_v.vec.mul(-1.0)) {
      raise AntipodalVertices(i, (i + 1) % n)
    }
  }
}

///|
/// Fully validates this loop: unit vertices, >= 3 vertices (unless empty/full),
/// no duplicate vertices, no antipodal adjacent vertices, and no self-intersections.
pub fn Loop::validate(self : Loop) -> Unit raise S2Error {
  self.validate_basic()
  if self.is_empty_or_full() {
    return
  }
  let n = self.vertices.length()
  for i in 0..<n {
    for j in (i + 1)..<n {
      if self.vertices[i] == self.vertices[j] {
        raise DuplicateVertex(i, j)
      }
    }
  }
  for i in 0..<n {
    let a0 = self.vertex(i)
    let a1 = self.vertex(i + 1)
    let crosser = EdgeCrosser::new(a0, a1)
    for j in (i + 2)..<n {
      if i == 0 && j == n - 1 {
        continue
      }
      if crosser.crossing_sign(self.vertex(j), self.vertex(j + 1)) != DoNotCross {
        raise SelfIntersecting(i, j)
      }
    }
  }
}

///|
fn compare_loops(a : Loop, b : Loop) -> Int32 {
  let na = a.num_vertices()
  let nb = b.num_vertices()
  if na != nb {
    return na - nb
  }
  let (ai_start, a_dir) = a.canonical_first_vertex()
  let (bi_start, b_dir) = b.canonical_first_vertex()
  if a_dir != b_dir {
    return a_dir - b_dir
  }
  let mut ai = ai_start
  let mut bi = bi_start
  for _ in 0..<na {
    let cmp = Compare::compare(a.vertex(ai), b.vertex(bi))
    if cmp != 0 {
      return cmp
    }
    ai += a_dir
    bi += b_dir
  }
  0
}
