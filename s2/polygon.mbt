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
// Ported and adapted from github.com/golang/geo/s2/polygon.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// A spherical polygon represented as a hierarchical nesting of CCW `Loop`s
/// (even depth = shell, odd depth = hole) ordered by DFS pre-order traversal.
#derive(Eq, Debug)
pub struct Polygon {
  mut loops : Array[Loop]
  mut has_holes : Bool
  mut num_vertices : Int32
  mut num_edges : Int32
  mut bound : Rect
  mut subregion_bound : Rect
}

///|
/// Returns the canonical empty `Polygon` (zero loops).
pub fn Polygon::empty() -> Polygon {
  {
    loops: [],
    has_holes: false,
    num_vertices: 0,
    num_edges: 0,
    bound: Rect::empty(),
    subregion_bound: Rect::empty(),
  }
}

///|
/// Returns the canonical full `Polygon` covering the entire sphere.
pub fn Polygon::full() -> Polygon {
  let fl = Loop::full()
  {
    loops: [fl],
    has_holes: false,
    num_vertices: fl.num_vertices(),
    num_edges: 0,
    bound: Rect::full(),
    subregion_bound: Rect::full(),
  }
}

///|
/// Constructs a single-loop `Polygon` matching `cell`.
pub fn Polygon::from_cell(cell : Cell) -> Polygon {
  Polygon::from_loops([Loop::from_cell(cell)])
}

///|
/// Constructs a `Polygon` from CCW loops, automatically inferring the shell/hole
/// containment hierarchy and reordering loops in DFS pre-order.
pub fn Polygon::from_loops(input_loops : Array[Loop]) -> Polygon {
  if input_loops.is_empty() ||
    (input_loops.length() == 1 && input_loops[0].is_empty()) {
    return Polygon::empty()
  }
  let cloned : Array[Loop] = Array(capacity=input_loops.length())
  for l in input_loops {
    cloned.push(l.clone())
  }
  let p : Polygon = {
    loops: cloned,
    has_holes: false,
    num_vertices: 0,
    num_edges: 0,
    bound: Rect::empty(),
    subregion_bound: Rect::empty(),
  }
  p.init_nested()
  p
}

///|
/// Constructs a `Polygon` from oriented loops where the polygon interior always
/// lies on the left side of every loop (i.e. shells are CCW and holes are CW,
/// matching GeoJSON / OGC orientation conventions). Holes are automatically
/// inverted into canonical S2 CCW form with odd nesting depth.
pub fn Polygon::from_oriented_loops(input_loops : Array[Loop]) -> Polygon {
  let n = input_loops.length()
  if n == 0 || (n == 1 && input_loops[0].is_empty()) {
    return Polygon::empty()
  }
  let orig_contains_origin : Array[Bool] = Array(capacity=n)
  let working : Array[Loop] = Array(capacity=n)
  for l in input_loops {
    let c = l.clone()
    orig_contains_origin.push(c.contains_origin())
    let angle = c.turning_angle()
    if angle.abs() > c.turning_angle_max_error() {
      if angle < 0.0 {
        c.invert()
      }
    } else if c.contains_origin() {
      c.invert()
    }
    working.push(c)
  }
  let (ordered_loops, ordered_orig_indices) = build_nested_order(working)
  let p : Polygon = {
    loops: ordered_loops,
    has_holes: false,
    num_vertices: 0,
    num_edges: 0,
    bound: Rect::empty(),
    subregion_bound: Rect::empty(),
  }
  p.init_loop_properties()
  if p.num_loops() > 0 {
    let mut origin_loop_idx = 0
    let mut poly_contains_origin = false
    for i in 0..<p.loops.length() {
      if p.loops[i].contains_origin() {
        poly_contains_origin = !poly_contains_origin
        origin_loop_idx = i
      }
    }
    if orig_contains_origin[ordered_orig_indices[origin_loop_idx]] !=
      poly_contains_origin {
      p.invert()
    }
  }
  p
}

///|
/// Builds the nesting hierarchy tree using integer indices `0..<n` (virtual root = `n`)
/// and returns `(reordered_loops, original_indices)` in DFS pre-order with `depth` assigned.
fn build_nested_order(loops : Array[Loop]) -> (Array[Loop], Array[Int32]) {
  let n = loops.length()
  if n == 1 {
    loops[0].depth = 0
    return (loops, [0])
  }
  // children_of[n] holds top-level shells; children_of[k] holds immediate children of loop k.
  let children_of : Array[Array[Int32]] = Array(capacity=n + 1)
  for _ in 0..<=n {
    children_of.push([])
  }
  for new_idx in 0..<n {
    let mut parent = n
    let mut done = false
    while !done {
      done = true
      let kids = children_of[parent]
      for child in kids {
        if loops[child].contains_nested(loops[new_idx]) {
          parent = child
          done = false
          break
        }
      }
    }
    // Reparent any siblings of parent that are nested inside new_idx.
    let kept : Array[Int32] = []
    let adopted = children_of[new_idx]
    for child in children_of[parent] {
      if loops[new_idx].contains_nested(loops[child]) {
        adopted.push(child)
      } else {
        kept.push(child)
      }
    }
    kept.push(new_idx)
    children_of[parent] = kept
    children_of[new_idx] = adopted
  }
  // DFS pre-order traversal starting from virtual root `n` at depth -1.
  let out_loops : Array[Loop] = Array(capacity=n)
  let out_indices : Array[Int32] = Array(capacity=n)
  let stack : Array[(Int32, Int32)] = [(n, -1)]
  while !stack.is_empty() {
    let (node, depth) = stack.pop().unwrap()
    if node != n {
      loops[node].depth = depth
      out_loops.push(loops[node])
      out_indices.push(node)
    }
    let kids = children_of[node]
    for k = kids.length() - 1; k >= 0; k = k - 1 {
      stack.push((kids[k], depth + 1))
    }
  }
  (out_loops, out_indices)
}

///|
fn Polygon::init_nested(self : Polygon) -> Unit {
  if self.loops.length() == 1 {
    self.loops[0].depth = 0
    self.has_holes = false
    self.num_vertices = self.loops[0].num_vertices()
    self.num_edges = self.loops[0].num_edges()
    self.bound = self.loops[0].rect_bound()
    self.subregion_bound = expand_for_subregions(self.bound)
    return
  }
  let (ordered, _) = build_nested_order(self.loops)
  self.loops = ordered
  self.init_loop_properties()
}

///|
fn Polygon::init_loop_properties(self : Polygon) -> Unit {
  self.num_vertices = 0
  self.num_edges = 0
  self.bound = Rect::empty()
  self.has_holes = false
  for l in self.loops {
    if l.is_hole() {
      self.has_holes = true
    } else {
      self.bound = self.bound.union(l.rect_bound())
    }
    self.num_vertices += l.num_vertices()
    self.num_edges += l.num_edges()
  }
  self.subregion_bound = expand_for_subregions(self.bound)
}

///|
/// Reports whether this polygon is empty (contains no points).
pub fn Polygon::is_empty(self : Polygon) -> Bool {
  self.loops.is_empty()
}

///|
/// Reports whether this polygon covers the entire sphere.
pub fn Polygon::is_full(self : Polygon) -> Bool {
  self.loops.length() == 1 && self.loops[0].is_full()
}

///|
/// Returns the number of loops in this polygon.
pub fn Polygon::num_loops(self : Polygon) -> Int32 {
  self.loops.length()
}

///|
/// Returns the total number of vertices across all loops.
pub fn Polygon::num_vertices(self : Polygon) -> Int32 {
  self.num_vertices
}

///|
/// Returns the total number of edges across all loops.
pub fn Polygon::num_edges(self : Polygon) -> Int32 {
  self.num_edges
}

///|
/// Returns the `k`-th loop (in DFS pre-order hierarchy).
pub fn Polygon::loop_at(self : Polygon, k : Int32) -> Loop {
  self.loops[k]
}

///|
/// Returns a shallow copy of the loops array.
pub fn Polygon::loops(self : Polygon) -> Array[Loop] {
  self.loops.copy()
}

///|
/// Returns the index of the parent loop of loop `k`, or `None` if top-level.
pub fn Polygon::parent(self : Polygon, k : Int32) -> Int32? {
  let depth = self.loops[k].depth
  if depth == 0 {
    return None
  }
  let mut idx = k - 1
  while idx >= 0 && self.loops[idx].depth >= depth {
    idx -= 1
  }
  if idx >= 0 {
    Some(idx)
  } else {
    None
  }
}

///|
/// Returns the index of the last descendant of loop `k` (or the last loop if `k < 0`).
pub fn Polygon::last_descendant(self : Polygon, k : Int32) -> Int32 {
  if k < 0 {
    return self.loops.length() - 1
  }
  let depth = self.loops[k].depth
  let mut idx = k + 1
  while idx < self.loops.length() && self.loops[idx].depth > depth {
    idx += 1
  }
  idx - 1
}

///|
/// Replaces this polygon in place by its spherical complement.
pub fn Polygon::invert(self : Polygon) -> Unit {
  if self.is_empty() {
    let fl = Loop::full()
    self.loops = [fl]
    self.init_loop_properties()
    return
  }
  if self.is_full() {
    self.loops = []
    self.init_loop_properties()
    return
  }
  let mut best = 0
  let none_sentinel = 10.0
  let mut best_angle = none_sentinel
  for i in 1..<self.loops.length() {
    if self.loops[i].depth != 0 {
      continue
    }
    if best_angle == none_sentinel {
      best_angle = self.loops[best].turning_angle()
    }
    let ang = self.loops[i].turning_angle()
    if ang < best_angle ||
      (ang == best_angle && compare_loops(self.loops[i], self.loops[best]) < 0) {
      best = i
      best_angle = ang
    }
  }
  self.loops[best].invert()
  let last_best = self.last_descendant(best)
  let new_loops : Array[Loop] = Array(capacity=self.loops.length())
  new_loops.push(self.loops[best])
  for i in 0..<self.loops.length() {
    if i < best || i > last_best {
      self.loops[i].depth += 1
      new_loops.push(self.loops[i])
    }
  }
  for i in 0..<self.loops.length() {
    if i > best && i <= last_best {
      self.loops[i].depth -= 1
      new_loops.push(self.loops[i])
    }
  }
  self.loops = new_loops
  self.init_loop_properties()
}

///|
/// Returns the conservative bounding `Rect`.
pub fn Polygon::rect_bound(self : Polygon) -> Rect {
  self.bound
}

///|
/// Returns the conservative bounding `Cap`.
pub fn Polygon::cap_bound(self : Polygon) -> Cap {
  self.bound.cap_bound()
}

///|
/// Returns a small set of `CellID`s covering this polygon.
pub fn Polygon::cell_union_bound(self : Polygon) -> Array[CellID] {
  self.cap_bound().cell_union_bound()
}

///|
/// Reports whether this polygon contains `point` (parity over nested loops).
pub fn Polygon::contains_point(self : Polygon, point : Point) -> Bool {
  if !self.bound.contains_point(point) {
    return false
  }
  let mut inside = false
  for l in self.loops {
    inside = inside != l.brute_force_contains_point(point)
  }
  inside
}

///|
fn Polygon::boundary_approx_intersects_cell(
  self : Polygon,
  cell : Cell,
) -> Bool {
  for l in self.loops {
    if l.boundary_approx_intersects_cell(cell) {
      return true
    }
  }
  false
}

///|
/// Reports whether this polygon completely contains `cell`.
pub fn Polygon::contains_cell(self : Polygon, cell : Cell) -> Bool {
  if self.is_empty() {
    return false
  }
  if self.is_full() {
    return true
  }
  if !self.bound.intersects(cell.rect_bound()) {
    return false
  }
  if self.boundary_approx_intersects_cell(cell) {
    return false
  }
  self.contains_point(cell.center())
}

///|
/// Reports whether this polygon intersects `cell`.
pub fn Polygon::intersects_cell(self : Polygon, cell : Cell) -> Bool {
  if self.is_empty() {
    return false
  }
  if self.is_full() {
    return true
  }
  if !self.bound.intersects(cell.rect_bound()) {
    return false
  }
  if self.boundary_approx_intersects_cell(cell) {
    return true
  }
  self.contains_point(cell.center())
}

///|
fn Polygon::compare_boundary(self : Polygon, other : Loop) -> Int32 {
  let mut result = -1
  for i in 0..<self.loops.length() {
    if result == 0 {
      break
    }
    result *= -self.loops[i].compare_boundary(other)
  }
  result
}

///|
fn Polygon::contains_boundary(self : Polygon, other : Polygon) -> Bool {
  for l in other.loops {
    if self.compare_boundary(l) <= 0 {
      return false
    }
  }
  true
}

///|
fn Polygon::excludes_boundary(self : Polygon, other : Polygon) -> Bool {
  for l in other.loops {
    if self.compare_boundary(l) >= 0 {
      return false
    }
  }
  true
}

///|
fn Polygon::contains_non_crossing_boundary(
  self : Polygon,
  other : Loop,
  reverse : Bool,
) -> Bool {
  let mut inside = false
  for l in self.loops {
    inside = inside != l.contains_non_crossing_boundary(other, reverse)
  }
  inside
}

///|
fn Polygon::excludes_non_crossing_shells(
  self : Polygon,
  other : Polygon,
) -> Bool {
  for l in other.loops {
    if l.is_hole() {
      continue
    }
    if self.contains_non_crossing_boundary(l, false) {
      return false
    }
  }
  true
}

///|
fn Polygon::excludes_non_crossing_complement_shells(
  self : Polygon,
  other : Polygon,
) -> Bool {
  if other.is_empty() {
    return !self.is_full()
  }
  if other.is_full() {
    return true
  }
  for j in 0..<other.loops.length() {
    let l = other.loops[j]
    if j > 0 && !l.is_hole() {
      continue
    }
    if self.contains_non_crossing_boundary(l, j == 0) {
      return false
    }
  }
  true
}

///|
fn Polygon::any_loop_contains(self : Polygon, other : Loop) -> Bool {
  for l in self.loops {
    if l.contains_loop(other) {
      return true
    }
  }
  false
}

///|
fn Polygon::any_loop_intersects(self : Polygon, other : Loop) -> Bool {
  for l in self.loops {
    if l.intersects_loop(other) {
      return true
    }
  }
  false
}

///|
/// Reports whether `self` contains all points of `other`.
pub fn Polygon::contains_polygon(self : Polygon, other : Polygon) -> Bool {
  if self.loops.length() == 1 && other.loops.length() == 1 {
    return self.loops[0].contains_loop(other.loops[0])
  }
  if !self.subregion_bound.contains(other.bound) {
    if !self.bound.lng.union(other.bound.lng).is_full() {
      return false
    }
  }
  if !self.has_holes && !other.has_holes {
    for l in other.loops {
      if !self.any_loop_contains(l) {
        return false
      }
    }
    return true
  }
  self.contains_boundary(other) &&
  other.excludes_non_crossing_complement_shells(self)
}

///|
/// Reports whether `self` and `other` share at least one point.
pub fn Polygon::intersects_polygon(self : Polygon, other : Polygon) -> Bool {
  if self.loops.length() == 1 && other.loops.length() == 1 {
    return self.loops[0].intersects_loop(other.loops[0])
  }
  if !self.bound.intersects(other.bound) {
    return false
  }
  if !self.has_holes && !other.has_holes {
    for l in other.loops {
      if self.any_loop_intersects(l) {
        return true
      }
    }
    return false
  }
  !self.excludes_boundary(other) || !other.excludes_non_crossing_shells(self)
}

///|
/// Returns the spherical area of this polygon in steradians `[0, 4*pi]`.
pub fn Polygon::area(self : Polygon) -> Double {
  let mut area = 0.0
  for l in self.loops {
    area += l.sign().to_double() * l.area()
  }
  area
}

///|
/// Returns the true centroid of this polygon scaled by its area.
pub fn Polygon::centroid(self : Polygon) -> Point {
  let mut sum = @r3.Vector::zero()
  for l in self.loops {
    let v = l.centroid().vec
    if l.sign() < 0 {
      sum = sum.sub(v)
    } else {
      sum = sum.add(v)
    }
  }
  Point::from_vec(sum)
}

///|
/// Returns the minimum geodesic distance from `p` to any loop boundary.
pub fn Polygon::distance_to_boundary(self : Polygon, p : Point) -> @s1.Angle {
  if self.is_empty() || self.is_full() {
    return @s1.Angle::from_radians(@math.PI)
  }
  let mut min_d = @s1.Angle::from_radians(@math.PI)
  for l in self.loops {
    let d = l.distance_to_boundary(p)
    if d < min_d {
      min_d = d
    }
  }
  min_d
}

///|
/// Returns the geodesic distance from `p` to this polygon (`0` if inside).
pub fn Polygon::distance(self : Polygon, p : Point) -> @s1.Angle {
  if self.contains_point(p) {
    return @s1.Angle::from_radians(0.0)
  }
  self.distance_to_boundary(p)
}

///|
/// Validates all loops, non-crossing boundaries, and nesting hierarchy.
pub fn Polygon::validate(self : Polygon) -> Unit raise S2Error {
  let n = self.loops.length()
  for i in 0..<n {
    let l = self.loops[i]
    l.validate()
    if l.is_empty() {
      raise EmptyLoopInPolygon(i)
    }
    if l.is_full() && n > 1 {
      raise FullLoopInNonFullPolygon(i)
    }
  }
  // Check pairwise non-crossing boundaries.
  for i in 0..<n {
    for j in (i + 1)..<n {
      if self.loops[i].compare_boundary(self.loops[j]) == 0 {
        raise LoopsCross(i, j)
      }
    }
  }
  // Verify depths and nesting consistency.
  let mut last_depth = -1
  for i in 0..<n {
    let d = self.loops[i].depth
    if d < 0 || d > last_depth + 1 {
      raise InvalidLoopDepth(i, d)
    }
    last_depth = d
  }
  for i in 0..<n {
    let last = self.last_descendant(i)
    for j in 0..<n {
      if i == j {
        continue
      }
      let nested = j >= i + 1 && j <= last
      if self.loops[i].contains_non_crossing_boundary(self.loops[j], false) !=
        nested {
        raise InvalidLoopNesting(i, j)
      }
    }
  }
}
