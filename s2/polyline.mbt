// Copyright 2016 Google Inc. All rights reserved.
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
// Ported and adapted from github.com/golang/geo/s2/polyline.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// A sequence of zero or more unit points connected by geodesic edges.
#derive(Eq, Debug)
pub struct Polyline {
  vertices : Array[Point]
}

///|
/// Constructs an empty `Polyline`.
pub fn Polyline::empty() -> Polyline {
  { vertices: [], }
}

///|
/// Constructs a `Polyline` from unit points (copies the input array).
pub fn Polyline::from_points(points : Array[Point]) -> Polyline {
  { vertices: points.copy(), }
}

///|
/// Constructs a `Polyline` from `LatLng` coordinates.
pub fn Polyline::from_lat_lngs(points : Array[LatLng]) -> Polyline {
  let out : Array[Point] = Array(capacity=points.length())
  for ll in points {
    out.push(ll.to_point())
  }
  { vertices: out, }
}

///|
/// Returns the number of vertices.
pub fn Polyline::num_vertices(self : Polyline) -> Int32 {
  self.vertices.length()
}

///|
/// Returns the number of geodesic edges.
pub fn Polyline::num_edges(self : Polyline) -> Int32 {
  if self.vertices.length() <= 1 {
    0
  } else {
    self.vertices.length() - 1
  }
}

///|
/// Returns a copy of the vertex array.
pub fn Polyline::vertices(self : Polyline) -> Array[Point] {
  self.vertices.copy()
}

///|
/// Returns the `i`-th vertex.
pub fn Polyline::vertex(self : Polyline, i : Int32) -> Point {
  self.vertices[i]
}

///|
/// Reports whether the polyline has zero vertices.
pub fn Polyline::is_empty(self : Polyline) -> Bool {
  self.vertices.is_empty()
}

///|
/// Reverses vertex order in place.
pub fn Polyline::reverse(self : Polyline) -> Unit {
  self.vertices.rev_in_place()
}

///|
/// Returns the total geodesic length of the polyline.
pub fn Polyline::length(self : Polyline) -> @s1.Angle {
  let mut total = 0.0
  for i in 1..<self.vertices.length() {
    total += self.vertices[i - 1].distance(self.vertices[i]).radians()
  }
  @s1.Angle::from_radians(total)
}

///|
/// Returns the true centroid of the polyline scaled by its total length.
pub fn Polyline::centroid(self : Polyline) -> Point {
  let mut sum = @r3.Vector::zero()
  for i in 1..<self.vertices.length() {
    let c = edge_true_centroid(self.vertices[i - 1], self.vertices[i])
    sum = sum.add(c.vec)
  }
  Point::from_vec(sum)
}

///|
/// Reports whether two polylines have equal length and corresponding vertices
/// within `max_error` radians (default 1e-15).
pub fn Polyline::approx_equal(
  self : Polyline,
  other : Polyline,
  max_error~ : Double = 1.0e-15,
) -> Bool {
  if self.vertices.length() != other.vertices.length() {
    return false
  }
  for i in 0..<self.vertices.length() {
    if !self.vertices[i].approx_equal(other.vertices[i], max_error~) {
      return false
    }
  }
  true
}

///|
/// Returns a conservative latitude-longitude bounding rectangle.
pub fn Polyline::rect_bound(self : Polyline) -> Rect {
  let rb = RectBounder::new()
  for v in self.vertices {
    rb.add_point(v)
  }
  rb.rect_bound()
}

///|
/// Returns a conservative bounding spherical cap.
pub fn Polyline::cap_bound(self : Polyline) -> Cap {
  self.rect_bound().cap_bound()
}

///|
/// Always returns `false` because 1D polylines contain no 2D cells.
pub fn Polyline::contains_cell(self : Polyline, cell : Cell) -> Bool {
  ignore(self)
  ignore(cell)
  false
}

///|
/// Always returns `false` because polylines are open 1D curves.
pub fn Polyline::contains_point(self : Polyline, p : Point) -> Bool {
  ignore(self)
  ignore(p)
  false
}

///|
/// Reports whether this polyline intersects the given `Cell`.
pub fn Polyline::intersects_cell(self : Polyline, cell : Cell) -> Bool {
  if self.vertices.is_empty() {
    return false
  }
  for v in self.vertices {
    if cell.contains_point(v) {
      return true
    }
  }
  let cv : FixedArray[Point] = [
    cell.vertex(0),
    cell.vertex(1),
    cell.vertex(2),
    cell.vertex(3),
  ]
  for j in 0..<4 {
    let crosser = EdgeCrosser::new_chain(
      cv[j],
      cv[(j + 1) & 3],
      self.vertices[0],
    )
    for i in 1..<self.vertices.length() {
      if crosser.chain_crossing_sign(self.vertices[i]) != DoNotCross {
        return true
      }
    }
  }
  false
}

///|
/// Returns a small set of `CellID`s covering this polyline.
pub fn Polyline::cell_union_bound(self : Polyline) -> Array[CellID] {
  self.cap_bound().cell_union_bound()
}

///|
/// Validates unit vertices and checks that adjacent vertices are neither identical nor antipodal.
pub fn Polyline::validate(self : Polyline) -> Unit raise S2Error {
  for i in 0..<self.vertices.length() {
    if !self.vertices[i].is_unit() {
      raise NonUnitVertex(i)
    }
  }
  for i in 1..<self.vertices.length() {
    let prev = self.vertices[i - 1]
    let cur = self.vertices[i]
    if prev == cur {
      raise DegenerateEdge(i - 1)
    }
    if prev == Point::from_vec(cur.vec.mul(-1.0)) {
      raise AntipodalVertices(i - 1, i)
    }
  }
}

///|
/// Reports whether this polyline intersects `other`.
pub fn Polyline::intersects(self : Polyline, other : Polyline) -> Bool {
  if self.vertices.is_empty() || other.vertices.is_empty() {
    return false
  }
  if !self.rect_bound().intersects(other.rect_bound()) {
    return false
  }
  for i in 1..<self.vertices.length() {
    let crosser = EdgeCrosser::new_chain(
      self.vertices[i - 1],
      self.vertices[i],
      other.vertices[0],
    )
    for j in 1..<other.vertices.length() {
      if crosser.chain_crossing_sign(other.vertices[j]) != DoNotCross {
        return true
      }
    }
  }
  false
}

///|
/// Returns the closest point on this polyline to `point`, along with the index of
/// the next vertex after the projected point (in `[1, num_vertices]`).
pub fn Polyline::project(self : Polyline, point : Point) -> (Point, Int32) {
  let n = self.vertices.length()
  if n == 1 {
    return (self.vertices[0], 1)
  }
  let mut min_dist = @s1.Angle::from_radians(10.0)
  let mut min_index = 1
  for i in 1..<n {
    let d = distance_from_segment(point, self.vertices[i - 1], self.vertices[i])
    if d < min_dist {
      min_dist = d
      min_index = i
    }
  }
  let closest = project(
    point,
    self.vertices[min_index - 1],
    self.vertices[min_index],
  )
  let next_idx = if closest == self.vertices[min_index] {
    min_index + 1
  } else {
    min_index
  }
  (closest, next_idx)
}

///|
/// Reports whether `point` lies on the right-hand side of this polyline.
pub fn Polyline::is_on_right(self : Polyline, point : Point) -> Bool {
  let n = self.vertices.length()
  if n < 2 {
    return false
  }
  let (closest, next_in) = self.project(point)
  if closest == self.vertices[next_in - 1] && next_in > 1 && next_in < n {
    if point == self.vertices[next_in - 1] {
      return false
    }
    return ordered_ccw(
      self.vertices[next_in - 2],
      point,
      self.vertices[next_in],
      self.vertices[next_in - 1],
    )
  }
  let next = if next_in == n { next_in - 1 } else { next_in }
  sign(point, self.vertices[next], self.vertices[next - 1])
}

///|
/// Returns the point at arc-length `fraction` in `[0, 1]` along the polyline
/// together with the next vertex index.
pub fn Polyline::interpolate(
  self : Polyline,
  fraction : Double,
) -> (Point, Int32) {
  let n = self.vertices.length()
  if fraction <= 0.0 {
    return (self.vertices[0], 1)
  }
  let mut target = fraction * self.length().radians()
  for i in 1..<n {
    let len = self.vertices[i - 1].distance(self.vertices[i]).radians()
    if target < len {
      let result = interpolate_at_distance(
        @s1.Angle::from_radians(target),
        self.vertices[i - 1],
        self.vertices[i],
      )
      if result == self.vertices[i] {
        return (result, i + 1)
      }
      return (result, i)
    }
    target -= len
  }
  (self.vertices[n - 1], n)
}

///|
/// Inverse of `interpolate`: returns the arc-length fraction in `[0, 1]`.
pub fn Polyline::uninterpolate(
  self : Polyline,
  point : Point,
  next_vertex : Int32,
) -> Double {
  let n = self.vertices.length()
  if n < 2 {
    return 0.0
  }
  let mut sum = 0.0
  for i in 1..<next_vertex {
    sum += self.vertices[i - 1].distance(self.vertices[i]).radians()
  }
  let length_to_point = sum +
    self.vertices[next_vertex - 1].distance(point).radians()
  for i in next_vertex..<n {
    sum += self.vertices[i - 1].distance(self.vertices[i]).radians()
  }
  if sum == 0.0 {
    return 0.0
  }
  1.0.min(length_to_point / sum)
}

///|
fn find_end_vertex(
  verts : Array[Point],
  tolerance : @s1.Angle,
  start_index : Int32,
) -> Int32 {
  let origin = verts[start_index]
  let frame = get_frame(origin)
  let mut current_wedge = @s1.Interval::full()
  let mut last_distance = @s1.Angle::from_radians(0.0)
  let mut idx = start_index + 1
  while idx < verts.length() {
    let candidate = verts[idx]
    let distance = origin.distance(candidate)
    if distance.radians() > @math.PI / 2.0 && last_distance.radians() > 0.0 {
      break
    }
    if distance < last_distance && last_distance > tolerance {
      break
    }
    last_distance = distance
    if distance <= tolerance {
      idx += 1
      continue
    }
    let direction = to_frame(frame, candidate)
    let center = @math.atan2(direction.y(), direction.x())
    if !current_wedge.contains(center) {
      break
    }
    let ratio = (@math.sin(tolerance.radians()) / @math.sin(distance.radians()))
      .min(1.0)
      .max(-1.0)
    let half_angle = @math.asin(ratio)
    let target = @s1.Interval::from_point_pair(center, center).expanded(
      half_angle,
    )
    current_wedge = current_wedge.intersection(target)
    idx += 1
  }
  idx - 1
}

///|
/// Linear-time spherical polyline simplification returning a subsequence of
/// vertex indices never further than `tolerance` from the original polyline.
pub fn Polyline::subsample_vertices(
  self : Polyline,
  tolerance : @s1.Angle,
) -> Array[Int32] {
  let result : Array[Int32] = []
  let n = self.vertices.length()
  if n < 1 {
    return result
  }
  result.push(0)
  let clamped = @s1.Angle::from_radians(0.0.max(tolerance.radians()))
  let mut idx = 0
  while idx + 1 < n {
    let next_idx = find_end_vertex(self.vertices, clamped, idx)
    if self.vertices[next_idx] != self.vertices[idx] {
      result.push(next_idx)
    }
    idx = next_idx
  }
  result
}
