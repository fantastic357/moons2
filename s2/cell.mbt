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
// Ported and adapted from github.com/golang/geo/s2/cell.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
let pole_min_lat : Double = @math.asin((1.0 / 3.0).sqrt()) -
  0.5 * MACHINE_EPSILON64

///|
/// S2 spherical cell with cached face, level, orientation, and UV bounds.
#derive(Eq, Debug)
pub struct Cell {
  face : Int32
  level : Int32
  orientation : Int32
  id : CellID
  uv : @r2.Rect
}

///|
/// Constructs a `Cell` from a valid `CellID`.
pub fn Cell::from_cell_id(id : CellID) -> Cell {
  let (f, i, j, o) = id.face_ij_orientation()
  let lvl = id.level()
  let uv = ij_level_to_bound_uv(i, j, lvl)
  { face: f, level: lvl, orientation: o, id, uv, }
}

///|
/// Constructs the leaf `Cell` containing `p`.
pub fn Cell::from_point(p : Point) -> Cell {
  Cell::from_cell_id(CellID::from_point(p))
}

///|
/// Constructs the leaf `Cell` containing `ll`.
pub fn Cell::from_lat_lng(ll : LatLng) -> Cell {
  Cell::from_cell_id(CellID::from_lat_lng(ll))
}

///|
pub fn Cell::face(self : Cell) -> Int32 {
  self.face
}

///|
pub fn Cell::level(self : Cell) -> Int32 {
  self.level
}

///|
pub fn Cell::id(self : Cell) -> CellID {
  self.id
}

///|
pub fn Cell::is_leaf(self : Cell) -> Bool {
  self.level == MAX_LEVEL
}

///|
pub fn Cell::size_ij(self : Cell) -> Int32 {
  size_ij(self.level)
}

///|
pub fn Cell::size_st(self : Cell) -> Double {
  self.id.size_st(self.level)
}

///|
pub fn Cell::bound_uv(self : Cell) -> @r2.Rect {
  self.uv
}

///|
/// Returns unnormalized k-th corner vertex (k in 0..3) in CCW order.
pub fn Cell::vertex_raw(self : Cell, k : Int32) -> Point {
  let v = self.uv.vertices()[k & 3]
  Point::from_vec(face_uv_to_xyz(self.face, v.x, v.y))
}

///|
/// Returns normalized k-th corner vertex (k in 0..3) in CCW order.
pub fn Cell::vertex(self : Cell, k : Int32) -> Point {
  self.vertex_raw(k).normalize()
}

///|
/// Returns unnormalized inward-facing normal of k-th CCW edge.
pub fn Cell::edge_raw(self : Cell, k : Int32) -> Point {
  match k & 3 {
    0 => Point::from_vec(v_norm(self.face, self.uv.y.lo))
    1 => Point::from_vec(u_norm(self.face, self.uv.x.hi))
    2 => Point::from_vec(v_norm(self.face, self.uv.y.hi).mul(-1.0))
    _ => Point::from_vec(u_norm(self.face, self.uv.x.lo).mul(-1.0))
  }
}

///|
/// Returns normalized inward-facing normal of k-th CCW edge.
pub fn Cell::edge(self : Cell, k : Int32) -> Point {
  self.edge_raw(k).normalize()
}

///|
/// Returns normalized cell center on S^2.
pub fn Cell::center(self : Cell) -> Point {
  self.id.point()
}

///|
/// Subdivides this cell into its 4 direct child cells, or `None` if leaf.
pub fn Cell::children(self : Cell) -> FixedArray[Cell]? {
  if self.id.is_leaf() {
    return None
  }
  let uv_mid = self.id.center_uv()
  let mut cid = self.id.child_begin()
  let out : Array[Cell] = Array(capacity=4)
  for pos in 0..<4 {
    let ij = pos_to_ij[self.orientation][pos]
    let ci = ij >> 1
    let cj = ij & 1
    let ux = if ci == 1 {
      @r1.Interval::new(uv_mid.x, self.uv.x.hi)
    } else {
      @r1.Interval::new(self.uv.x.lo, uv_mid.x)
    }
    let uy = if cj == 1 {
      @r1.Interval::new(uv_mid.y, self.uv.y.hi)
    } else {
      @r1.Interval::new(self.uv.y.lo, uv_mid.y)
    }
    out.push({
      face: self.face,
      level: self.level + 1,
      orientation: self.orientation ^ pos_to_orientation[pos],
      id: cid,
      uv: @r2.Rect::new(ux, uy),
    })
    cid = cid.next()
  }
  Some([out[0], out[1], out[2], out[3]])
}

///|
/// Exact spherical area of this cell (steradians).
pub fn Cell::exact_area(self : Cell) -> Double {
  let v0 = self.vertex(0)
  let v1 = self.vertex(1)
  let v2 = self.vertex(2)
  let v3 = self.vertex(3)
  point_area(v0, v1, v2) + point_area(v0, v2, v3)
}

///|
/// Approximate spherical area of this cell (steradians).
pub fn Cell::approx_area(self : Cell) -> Double {
  if self.level < 2 {
    return self.average_area()
  }
  let flat_area = 0.5 *
    self.vertex(2).vec
    .sub(self.vertex(0).vec)
    .cross(self.vertex(3).vec.sub(self.vertex(1).vec))
    .norm()
  flat_area * 2.0 / (1.0 + (1.0 - (1.0 / @math.PI * flat_area).min(1.0)).sqrt())
}

///|
/// Average area of cells at this cell's level (steradians).
pub fn Cell::average_area(self : Cell) -> Double {
  avg_area_metric.value(self.level)
}

///|
/// Reports whether `self` contains `other`.
pub fn Cell::contains_cell(self : Cell, other : Cell) -> Bool {
  self.id.contains(other.id)
}

///|
/// Reports whether `self` intersects `other`.
pub fn Cell::intersects_cell(self : Cell, other : Cell) -> Bool {
  self.id.intersects(other.id)
}

///|
/// Reports whether this closed cell contains `p`.
pub fn Cell::contains_point(self : Cell, p : Point) -> Bool {
  match face_xyz_to_uv(self.face, p) {
    None => false
    Some((u, v)) =>
      self.uv
      .expanded_by_margin((1.125 + MACHINE_EPSILON64) * MACHINE_EPSILON64)
      .contains_point(@r2.Point::new(u, v))
  }
}

///|
fn Cell::corner_lat(self : Cell, i : Int32, j : Int32) -> Double {
  let u = if i == 1 { self.uv.x.hi } else { self.uv.x.lo }
  let v = if j == 1 { self.uv.y.hi } else { self.uv.y.lo }
  point_latitude(Point::from_vec(face_uv_to_xyz(self.face, u, v))).radians()
}

///|
fn Cell::corner_lng(self : Cell, i : Int32, j : Int32) -> Double {
  let u = if i == 1 { self.uv.x.hi } else { self.uv.x.lo }
  let v = if j == 1 { self.uv.y.hi } else { self.uv.y.lo }
  point_longitude(Point::from_vec(face_uv_to_xyz(self.face, u, v))).radians()
}

///|
/// Bounding lat-lng `Rect` of this cell.
pub fn Cell::rect_bound(self : Cell) -> Rect {
  if self.level > 0 {
    let u = self.uv.x.lo + self.uv.x.hi
    let v = self.uv.y.lo + self.uv.y.hi
    let i = if u_axis(self.face).z() == 0.0 {
      if u < 0.0 {
        1
      } else {
        0
      }
    } else if u > 0.0 {
      1
    } else {
      0
    }
    let j = if v_axis(self.face).z() == 0.0 {
      if v < 0.0 {
        1
      } else {
        0
      }
    } else if v > 0.0 {
      1
    } else {
      0
    }
    let lat = @r1.Interval::from_point(self.corner_lat(i, j)).add_point(
      self.corner_lat(1 - i, 1 - j),
    )
    let lng = @s1.Interval::empty()
      .add_point(self.corner_lng(i, 1 - j))
      .add_point(self.corner_lng(1 - i, j))
    let margin = LatLng::from_radians(
      2.0 * MACHINE_EPSILON64,
      2.0 * MACHINE_EPSILON64,
    )
    return Rect::new(lat, lng).expanded(margin).polar_closure()
  }
  let bound = match self.face {
    0 =>
      Rect::new(
        @r1.Interval::new(-@math.PI / 4.0, @math.PI / 4.0),
        @s1.Interval::from_endpoints(-@math.PI / 4.0, @math.PI / 4.0),
      )
    1 =>
      Rect::new(
        @r1.Interval::new(-@math.PI / 4.0, @math.PI / 4.0),
        @s1.Interval::from_endpoints(@math.PI / 4.0, 3.0 * @math.PI / 4.0),
      )
    2 =>
      Rect::new(
        @r1.Interval::new(pole_min_lat, @math.PI / 2.0),
        @s1.Interval::full(),
      )
    3 =>
      Rect::new(
        @r1.Interval::new(-@math.PI / 4.0, @math.PI / 4.0),
        @s1.Interval::from_endpoints(
          3.0 * @math.PI / 4.0,
          -3.0 * @math.PI / 4.0,
        ),
      )
    4 =>
      Rect::new(
        @r1.Interval::new(-@math.PI / 4.0, @math.PI / 4.0),
        @s1.Interval::from_endpoints(-3.0 * @math.PI / 4.0, -@math.PI / 4.0),
      )
    _ =>
      Rect::new(
        @r1.Interval::new(-@math.PI / 2.0, -pole_min_lat),
        @s1.Interval::full(),
      )
  }
  bound.expanded(LatLng::from_radians(MACHINE_EPSILON64, 0.0))
}

///|
/// Bounding spherical `Cap` of this cell.
pub fn Cell::cap_bound(self : Cell) -> Cap {
  let c = self.uv.center()
  let mut cap = Cap::from_point(
    Point::from_vec(face_uv_to_xyz(self.face, c.x, c.y).normalize()),
  )
  for k in 0..<4 {
    cap = cap.add_point(self.vertex(k))
  }
  cap
}

///|
/// Covering cell union bound for `Region` trait.
pub fn Cell::cell_union_bound(self : Cell) -> Array[CellID] {
  [self.id]
}

///|
fn Cell::vertex_chord_dist2(
  self : Cell,
  p : Point,
  x_hi : Bool,
  y_hi : Bool,
) -> @s1.ChordAngle {
  let x = if x_hi { self.uv.x.hi } else { self.uv.x.lo }
  let y = if y_hi { self.uv.y.hi } else { self.uv.y.lo }
  chord_angle_between_points(p, Point::from_coords(x, y, 1.0))
}

///|
fn Cell::u_edge_is_closest(self : Cell, p : Point, v_hi : Bool) -> Bool {
  let u0 = self.uv.x.lo
  let u1 = self.uv.x.hi
  let v = if v_hi { self.uv.y.hi } else { self.uv.y.lo }
  let dir0 = @r3.Vector::new(v * v + 1.0, -u0 * v, -u0)
  let dir1 = @r3.Vector::new(v * v + 1.0, -u1 * v, -u1)
  p.vec.dot(dir0) > 0.0 && p.vec.dot(dir1) < 0.0
}

///|
fn Cell::v_edge_is_closest(self : Cell, p : Point, u_hi : Bool) -> Bool {
  let v0 = self.uv.y.lo
  let v1 = self.uv.y.hi
  let u = if u_hi { self.uv.x.hi } else { self.uv.x.lo }
  let dir0 = @r3.Vector::new(-u * v0, u * u + 1.0, -v0)
  let dir1 = @r3.Vector::new(-u * v1, u * u + 1.0, -v1)
  p.vec.dot(dir0) > 0.0 && p.vec.dot(dir1) < 0.0
}

///|
fn cell_edge_distance(ij : Double, uv : Double) -> @s1.ChordAngle {
  let pq2 = ij * ij / (1.0 + uv * uv)
  let qr = 1.0 - 0.0.max(1.0 - pq2).sqrt()
  @s1.ChordAngle::from_squared_length(pq2 + qr * qr)
}

///|
fn Cell::distance_internal(
  self : Cell,
  target_xyz : Point,
  to_interior : Bool,
) -> @s1.ChordAngle {
  let target = face_xyz_to_uvw(self.face, target_xyz)
  let dir00 = target.x() - target.z() * self.uv.x.lo
  let dir01 = target.x() - target.z() * self.uv.x.hi
  let dir10 = target.y() - target.z() * self.uv.y.lo
  let dir11 = target.y() - target.z() * self.uv.y.hi
  let mut inside = true
  if dir00 < 0.0 {
    inside = false
    if self.v_edge_is_closest(target, false) {
      return cell_edge_distance(-dir00, self.uv.x.lo)
    }
  }
  if dir01 > 0.0 {
    inside = false
    if self.v_edge_is_closest(target, true) {
      return cell_edge_distance(dir01, self.uv.x.hi)
    }
  }
  if dir10 < 0.0 {
    inside = false
    if self.u_edge_is_closest(target, false) {
      return cell_edge_distance(-dir10, self.uv.y.lo)
    }
  }
  if dir11 > 0.0 {
    inside = false
    if self.u_edge_is_closest(target, true) {
      return cell_edge_distance(dir11, self.uv.y.hi)
    }
  }
  if inside {
    if to_interior {
      return @s1.ChordAngle::zero()
    }
    return cell_edge_distance(-dir00, self.uv.x.lo)
      .min(cell_edge_distance(dir01, self.uv.x.hi))
      .min(cell_edge_distance(-dir10, self.uv.y.lo))
      .min(cell_edge_distance(dir11, self.uv.y.hi))
  }
  self
  .vertex_chord_dist2(target, false, false)
  .min(self.vertex_chord_dist2(target, true, false))
  .min(self.vertex_chord_dist2(target, false, true))
  .min(self.vertex_chord_dist2(target, true, true))
}

///|
/// Minimum spherical distance from this cell (interior + boundary) to `target`.
pub fn Cell::distance(self : Cell, target : Point) -> @s1.ChordAngle {
  self.distance_internal(target, true)
}

///|
/// Distance from this cell's boundary to `target`.
pub fn Cell::boundary_distance(self : Cell, target : Point) -> @s1.ChordAngle {
  self.distance_internal(target, false)
}

///|
/// Maximum distance from this cell to `target`.
pub fn Cell::max_distance(self : Cell, target : Point) -> @s1.ChordAngle {
  let target_uvw = face_xyz_to_uvw(self.face, target)
  let max_d = self
    .vertex_chord_dist2(target_uvw, false, false)
    .max(self.vertex_chord_dist2(target_uvw, true, false))
    .max(self.vertex_chord_dist2(target_uvw, false, true))
    .max(self.vertex_chord_dist2(target_uvw, true, true))
  if max_d <= @s1.ChordAngle::right() {
    return max_d
  }
  let anti = self.distance(Point::from_vec(target.vec.mul(-1.0)))
  @s1.ChordAngle::from_squared_length(4.0 - anti.length2())
}

///|
/// Minimum distance from this cell to geodesic edge AB (zero if intersecting).
pub fn Cell::distance_to_edge(
  self : Cell,
  a : Point,
  b : Point,
) -> @s1.ChordAngle {
  let mut min_d = self.distance(a).min(self.distance(b))
  if min_d == @s1.ChordAngle::zero() {
    return min_d
  }
  let crosser = EdgeCrosser::new_chain(a, b, self.vertex(3))
  for i in 0..<4 {
    if crosser.chain_crossing_sign(self.vertex(i)) != DoNotCross {
      return @s1.ChordAngle::zero()
    }
  }
  for i in 0..<4 {
    let (d, _) = update_min_distance(self.vertex(i), a, b, min_d)
    min_d = d
  }
  min_d
}

///|
/// Minimum distance between two cells (zero if touching or overlapping).
pub fn Cell::distance_to_cell(self : Cell, target : Cell) -> @s1.ChordAngle {
  if self.face == target.face && self.uv.intersects(target.uv) {
    return @s1.ChordAngle::zero()
  }
  let va : FixedArray[Point] = [
    self.vertex(0),
    self.vertex(1),
    self.vertex(2),
    self.vertex(3),
  ]
  let vb : FixedArray[Point] = [
    target.vertex(0),
    target.vertex(1),
    target.vertex(2),
    target.vertex(3),
  ]
  let mut min_d = @s1.ChordAngle::inf()
  for i in 0..<4 {
    for j in 0..<4 {
      let (d1, _) = update_min_distance(va[i], vb[j], vb[(j + 1) & 3], min_d)
      min_d = d1
      let (d2, _) = update_min_distance(vb[i], va[j], va[(j + 1) & 3], min_d)
      min_d = d2
    }
  }
  min_d
}
