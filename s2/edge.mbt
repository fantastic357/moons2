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
// Ported and adapted from github.com/golang/geo/s2/{edge_crosser,edge_crossings,edge_distances,edge_clipping}.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
const INTERSECTION_ERROR : Double = 8.0 * UNIT_ROUNDOFF64

///|
const FACE_CLIP_ERROR_RADIANS : Double = 3.0 * MACHINE_EPSILON64

///|
const FACE_CLIP_ERROR_UV_COORD : Double = 9.0 *
  (1.0 / SQRT2) *
  MACHINE_EPSILON64

///|
/// Result of testing whether two geodesic edges AB and CD cross.
#derive(Eq, Debug)
pub(all) enum Crossing {
  Cross
  MaybeCross
  DoNotCross
}

///|
pub impl Show for Crossing with fn output(self, logger) {
  match self {
    Cross => logger.write_string("Cross")
    MaybeCross => logger.write_string("MaybeCross")
    DoNotCross => logger.write_string("DoNotCross")
  }
}

///|
/// Efficient stateful edge-crossing tester for a fixed edge AB against a chain of edges.
pub struct EdgeCrosser {
  a : Point
  b : Point
  a_tangent : Point
  b_tangent : Point
  mut c : Point
  mut has_c : Bool
  mut acb : Direction
}

///|
/// Creates a new `EdgeCrosser` for fixed edge AB.
pub fn EdgeCrosser::new(a : Point, b : Point) -> EdgeCrosser {
  let norm = a.point_cross(b)
  {
    a,
    b,
    a_tangent: Point::from_vec(a.vec.cross(norm.vec)),
    b_tangent: Point::from_vec(norm.vec.cross(b.vec)),
    c: Point::origin(),
    has_c: false,
    acb: Indeterminate,
  }
}

///|
/// Creates a chain `EdgeCrosser` for fixed edge AB starting at vertex `c`.
pub fn EdgeCrosser::new_chain(a : Point, b : Point, c : Point) -> EdgeCrosser {
  let e = EdgeCrosser::new(a, b)
  e.restart_at(c)
  e
}

///|
/// Resets the chain vertex to `c`.
pub fn EdgeCrosser::restart_at(self : EdgeCrosser, c : Point) -> Unit {
  self.c = c
  self.has_c = true
  self.acb = triage_sign(self.a, self.b, c).negate()
}

///|
/// Tests whether fixed edge AB crosses edge CD.
pub fn EdgeCrosser::crossing_sign(
  self : EdgeCrosser,
  c : Point,
  d : Point,
) -> Crossing {
  if !self.has_c || c != self.c {
    self.restart_at(c)
  }
  self.chain_crossing_sign(d)
}

///|
/// Tests whether fixed edge AB crosses edge (prev_c, d) and advances chain state to `d`.
pub fn EdgeCrosser::chain_crossing_sign(
  self : EdgeCrosser,
  d : Point,
) -> Crossing {
  let bda = triage_sign(self.a, self.b, d)
  if self.acb == bda.negate() && bda != Indeterminate {
    self.c = d
    self.acb = bda.negate()
    return DoNotCross
  }
  self.crossing_sign_slow(d, bda)
}

///|
fn EdgeCrosser::crossing_sign_slow(
  self : EdgeCrosser,
  d : Point,
  bda_in : Direction,
) -> Crossing {
  let mut bda = bda_in
  let max_err = (1.5 + 1.0 / SQRT3) * MACHINE_EPSILON64
  if (
      self.c.vec.dot(self.a_tangent.vec) > max_err &&
      d.vec.dot(self.a_tangent.vec) > max_err
    ) ||
    (
      self.c.vec.dot(self.b_tangent.vec) > max_err &&
      d.vec.dot(self.b_tangent.vec) > max_err
    ) {
    self.c = d
    self.acb = bda.negate()
    return DoNotCross
  }
  if self.a == self.c || self.a == d || self.b == self.c || self.b == d {
    self.c = d
    self.acb = bda.negate()
    return MaybeCross
  }
  if self.a == self.b || self.c == d {
    self.c = d
    self.acb = bda.negate()
    return DoNotCross
  }
  if self.acb == Indeterminate {
    self.acb = expensive_sign(self.a, self.b, self.c).negate()
  }
  if bda == Indeterminate {
    bda = expensive_sign(self.a, self.b, d)
  }
  let res = if bda != self.acb {
    DoNotCross
  } else {
    let cbd = robust_sign(self.c, d, self.b).negate()
    if cbd != self.acb {
      DoNotCross
    } else {
      let dac = robust_sign(self.c, d, self.a)
      if dac != self.acb {
        DoNotCross
      } else {
        Cross
      }
    }
  }
  self.c = d
  self.acb = bda.negate()
  res
}

///|
/// Tests whether AB crosses CD, handling shared vertices via `vertex_crossing`.
pub fn EdgeCrosser::edge_or_vertex_crossing(
  self : EdgeCrosser,
  c : Point,
  d : Point,
) -> Bool {
  if !self.has_c || c != self.c {
    self.restart_at(c)
  }
  self.edge_or_vertex_chain_crossing(d)
}

///|
/// Tests whether AB crosses (prev_c, d) with shared-vertex tie-breaking.
pub fn EdgeCrosser::edge_or_vertex_chain_crossing(
  self : EdgeCrosser,
  d : Point,
) -> Bool {
  let c = self.c
  match self.chain_crossing_sign(d) {
    DoNotCross => false
    Cross => true
    MaybeCross => vertex_crossing(self.a, self.b, c, d)
  }
}

///|
/// Stateless exact crossing predicate for edges AB and CD.
pub fn crossing_sign(a : Point, b : Point, c : Point, d : Point) -> Crossing {
  EdgeCrosser::new_chain(a, b, c).chain_crossing_sign(d)
}

///|
/// Deterministic vertex-crossing rule for edges sharing at least one endpoint.
pub fn vertex_crossing(a : Point, b : Point, c : Point, d : Point) -> Bool {
  if a == b || c == d {
    return false
  }
  if a == c {
    b == d || ordered_ccw(a.reference_dir(), d, b, a)
  } else if b == d {
    ordered_ccw(b.reference_dir(), c, a, b)
  } else if a == d {
    b == c || ordered_ccw(a.reference_dir(), c, b, a)
  } else if b == c {
    ordered_ccw(b.reference_dir(), d, a, b)
  } else {
    false
  }
}

///|
/// Exact crossing test including shared-vertex tie-breaking (used for point-in-polygon).
pub fn edge_or_vertex_crossing(
  a : Point,
  b : Point,
  c : Point,
  d : Point,
) -> Bool {
  match crossing_sign(a, b, c, d) {
    DoNotCross => false
    Cross => true
    MaybeCross => vertex_crossing(a, b, c, d)
  }
}

///|
/// Reports whether the wedge ABC contains vertex B under S2 semi-open boundary semantics.
pub fn angle_contains_vertex(a : Point, b : Point, c : Point) -> Bool {
  !ordered_ccw(b.reference_dir(), c, a, b)
}

///|
fn projection_err(
  x : @r3.Vector,
  a_norm : @r3.Vector,
  a_norm_len : Double,
  a0 : Point,
  a1 : Point,
) -> (Double, Double) {
  let x0 = x.sub(a0.vec)
  let x1 = x.sub(a1.vec)
  let x0_d2 = x0.norm2()
  let x1_d2 = x1.norm2()
  let (dist, proj) = if x0_d2 < x1_d2 || (x0_d2 == x1_d2 && x0.cmp(x1) == -1) {
    (x0_d2.sqrt(), x0.dot(a_norm))
  } else {
    (x1_d2.sqrt(), x1.dot(a_norm))
  }
  let t_err = UNIT_ROUNDOFF64
  let bound = (
      ((3.5 + 2.0 * SQRT3) * a_norm_len + 32.0 * SQRT3 * UNIT_ROUNDOFF64) * dist +
      1.5 * proj.abs()
    ) *
    t_err
  (proj, bound)
}

///|
fn compare_edges(
  a0_in : Point,
  a1_in : Point,
  b0_in : Point,
  b1_in : Point,
) -> Bool {
  let (a0, a1) = if a0_in.vec.cmp(a1_in.vec) != -1 {
    (a1_in, a0_in)
  } else {
    (a0_in, a1_in)
  }
  let (b0, b1) = if b0_in.vec.cmp(b1_in.vec) != -1 {
    (b1_in, b0_in)
  } else {
    (b0_in, b1_in)
  }
  a0.vec.cmp(b0.vec) == -1 || (a0 == b0 && a1.vec.cmp(b1.vec) == -1)
}

///|
fn intersection_stable_sorted(
  a0 : Point,
  a1 : Point,
  b0 : Point,
  b1 : Point,
) -> Point? {
  let a_norm = a0.vec.sub(a1.vec).cross(a0.vec.add(a1.vec))
  let a_norm_len = a_norm.norm()
  let b_len = b1.vec.sub(b0.vec).norm()
  let (b0_dist, b0_err) = projection_err(b0.vec, a_norm, a_norm_len, a0, a1)
  let (b1_dist, b1_err) = projection_err(b1.vec, a_norm, a_norm_len, a0, a1)
  let dist_sum = (b0_dist - b1_dist).abs()
  let err_sum = b0_err + b1_err
  if dist_sum <= err_sum {
    return None
  }
  let x = b1.vec.mul(b0_dist).sub(b0.vec.mul(b1_dist))
  let t_err = UNIT_ROUNDOFF64
  let err = b_len *
    (b0_dist * b1_err - b1_dist * b0_err).abs() /
    (dist_sum - err_sum) +
    2.0 * dist_sum * t_err
  let x_len = x.norm()
  if x_len == 0.0 || err > (INTERSECTION_ERROR - t_err) * x_len {
    return None
  }
  Some(Point::from_vec(x.mul(1.0 / x_len)))
}

///|
fn intersection_exact(a0 : Point, a1 : Point, b0 : Point, b1 : Point) -> Point {
  let a0p = @r3.PreciseVector::from_vector(a0.vec)
  let a1p = @r3.PreciseVector::from_vector(a1.vec)
  let b0p = @r3.PreciseVector::from_vector(b0.vec)
  let b1p = @r3.PreciseVector::from_vector(b1.vec)
  let a_norm_p = a0p.cross(a1p)
  let b_norm_p = b0p.cross(b1p)
  let x_p = a_norm_p.cross(b_norm_p)
  let xv = x_p.to_vector()
  if xv == @r3.Vector::zero() {
    let mut best = @r3.Vector::new(10.0, 10.0, 10.0)
    let a_norm = Point::from_vec(a_norm_p.to_vector())
    let b_norm = Point::from_vec(b_norm_p.to_vector())
    if ordered_ccw(b0, a0, b1, b_norm) && a0.vec.cmp(best) == -1 {
      best = a0.vec
    }
    if ordered_ccw(b0, a1, b1, b_norm) && a1.vec.cmp(best) == -1 {
      best = a1.vec
    }
    if ordered_ccw(a0, b0, a1, a_norm) && b0.vec.cmp(best) == -1 {
      best = b0.vec
    }
    if ordered_ccw(a0, b1, a1, a_norm) && b1.vec.cmp(best) == -1 {
      best = b1.vec
    }
    return Point::from_vec(best)
  }
  Point::from_vec(xv.normalize())
}

///|
/// Computes the intersection point of two crossing edges (a0, a1) and (b0, b1).
pub fn intersection(a0 : Point, a1 : Point, b0 : Point, b1 : Point) -> Point {
  let a_len2 = a1.vec.sub(a0.vec).norm2()
  let b_len2 = b1.vec.sub(b0.vec).norm2()
  let stable = if a_len2 < b_len2 ||
    (a_len2 == b_len2 && compare_edges(a0, a1, b0, b1)) {
    intersection_stable_sorted(b0, b1, a0, a1)
  } else {
    intersection_stable_sorted(a0, a1, b0, b1)
  }
  let mut pt = match stable {
    Some(p) => p
    None => intersection_exact(a0, a1, b0, b1)
  }
  let sum = a0.vec.add(a1.vec).add(b0.vec.add(b1.vec))
  if pt.vec.dot(sum) < 0.0 {
    pt = Point::from_vec(pt.vec.mul(-1.0))
  }
  pt
}

///|
fn interior_dist(
  x : Point,
  a : Point,
  b : Point,
  min_dist : @s1.ChordAngle,
  always_update : Bool,
) -> (@s1.ChordAngle, Bool) {
  let xa2 = x.vec.sub(a.vec).norm2()
  let xb2 = x.vec.sub(b.vec).norm2()
  let ab2 = a.vec.sub(b.vec).norm2()
  let max_err = 4.75 * MACHINE_EPSILON64 * (xa2 + xb2 + ab2) +
    8.0 * MACHINE_EPSILON64 * MACHINE_EPSILON64
  if (xa2 - xb2).abs() >= ab2 + max_err {
    return (min_dist, false)
  }
  let c = a.point_cross(b)
  let c2 = c.vec.norm2()
  let x_dot_c = x.vec.dot(c.vec)
  let x_dot_c2 = x_dot_c * x_dot_c
  if !always_update && x_dot_c2 > c2 * min_dist.length2() {
    return (min_dist, false)
  }
  let cx = c.vec.cross(x.vec)
  if a.vec.sub(x.vec).dot(cx) >= 0.0 || b.vec.sub(x.vec).dot(cx) <= 0.0 {
    return (min_dist, false)
  }
  let qr = 1.0 - (cx.norm2() / c2).sqrt()
  let dist = @s1.ChordAngle::from_squared_length(x_dot_c2 / c2 + qr * qr)
  if !always_update && dist >= min_dist {
    return (min_dist, false)
  }
  (dist, true)
}

///|
fn update_min_distance_internal(
  x : Point,
  a : Point,
  b : Point,
  min_dist : @s1.ChordAngle,
  always_update : Bool,
) -> (@s1.ChordAngle, Bool) {
  let (d, ok) = interior_dist(x, a, b, min_dist, always_update)
  if ok {
    return (d, true)
  }
  let xa2 = x.vec.sub(a.vec).norm2()
  let xb2 = x.vec.sub(b.vec).norm2()
  let dist = @s1.ChordAngle::from_squared_length(xa2.min(xb2))
  if !always_update && dist >= min_dist {
    return (min_dist, false)
  }
  (dist, true)
}

///|
/// Minimum geodesic distance from point `x` to spherical segment AB.
pub fn distance_from_segment(x : Point, a : Point, b : Point) -> @s1.Angle {
  let (d, _) = update_min_distance_internal(
    x,
    a,
    b,
    @s1.ChordAngle::inf(),
    true,
  )
  d.angle()
}

///|
/// Updates `min_dist` if point `x` is strictly closer to segment AB.
pub fn update_min_distance(
  x : Point,
  a : Point,
  b : Point,
  min_dist : @s1.ChordAngle,
) -> (@s1.ChordAngle, Bool) {
  update_min_distance_internal(x, a, b, min_dist, false)
}

///|
/// Reports whether distance from `x` to AB is strictly less than `limit`.
pub fn is_distance_less(
  x : Point,
  a : Point,
  b : Point,
  limit : @s1.ChordAngle,
) -> Bool {
  let (_, less) = update_min_distance(x, a, b, limit)
  less
}

///|
/// Updates `min_dist` if closest point on AB is strictly interior and closer than `min_dist`.
pub fn update_min_interior_distance(
  x : Point,
  a : Point,
  b : Point,
  min_dist : @s1.ChordAngle,
) -> (@s1.ChordAngle, Bool) {
  interior_dist(x, a, b, min_dist, false)
}

///|
/// Updates `max_dist` if the maximum distance from `x` to AB exceeds `max_dist`.
pub fn update_max_distance(
  x : Point,
  a : Point,
  b : Point,
  max_dist : @s1.ChordAngle,
) -> (@s1.ChordAngle, Bool) {
  let mut dist = chord_angle_between_points(x, a).max(
    chord_angle_between_points(x, b),
  )
  if dist > @s1.ChordAngle::right() {
    let (anti, _) = update_min_distance_internal(
      Point::from_vec(x.vec.mul(-1.0)),
      a,
      b,
      dist,
      true,
    )
    dist = @s1.ChordAngle::from_squared_length(4.0 - anti.length2())
  }
  if max_dist < dist {
    (dist, true)
  } else {
    (max_dist, false)
  }
}

///|
/// Projects point `x` onto the closest point on spherical segment AB.
pub fn project(x : Point, a : Point, b : Point) -> Point {
  let axb = a.point_cross(b)
  let p = x.vec.sub(axb.vec.mul(x.vec.dot(axb.vec) / axb.vec.norm2()))
  let pp = Point::from_vec(p)
  if sign(axb, a, pp) && sign(pp, b, axb) {
    return pp.normalize()
  }
  if x.vec.sub(a.vec).norm2() <= x.vec.sub(b.vec).norm2() {
    a
  } else {
    b
  }
}

///|
/// Fractional position of `x` along AB in [0, 1].
pub fn distance_fraction(x : Point, a : Point, b : Point) -> Double {
  let d0 = x.vec.angle(a.vec).radians()
  let d1 = x.vec.angle(b.vec).radians()
  d0 / (d0 + d1)
}

///|
/// Point along geodesic AB at angular distance `ax` from `a`.
pub fn interpolate_at_distance(ax : @s1.Angle, a : Point, b : Point) -> Point {
  let rad = ax.radians()
  let normal = a.point_cross(b)
  let tangent = normal.vec.cross(a.vec)
  let t_norm = tangent.norm()
  Point::from_vec(
    a.vec
    .mul(@math.cos(rad))
    .add(tangent.mul(@math.sin(rad) / t_norm))
    .normalize(),
  )
}

///|
/// Interpolates along geodesic AB by fraction `t`.
pub fn interpolate(t : Double, a : Point, b : Point) -> Point {
  if t == 0.0 {
    return a
  }
  if t == 1.0 {
    return b
  }
  let ab = a.vec.angle(b.vec).radians()
  interpolate_at_distance(@s1.Angle::from_radians(t * ab), a, b)
}

///|
fn uvw_intersects_face(p : @r3.Vector) -> Bool {
  let u = p.x.abs()
  let v = p.y.abs()
  let w = p.z.abs()
  v >= w - u && u >= w - v
}

///|
fn uvw_intersects_opposite_edges(p : @r3.Vector) -> Bool {
  let u = p.x.abs()
  let v = p.y.abs()
  let w = p.z.abs()
  if (u - v).abs() != w {
    return (u - v).abs() >= w
  }
  if u >= v {
    u - w >= v
  } else {
    v - w >= u
  }
}

///|
fn uvw_exit_axis(p : @r3.Vector) -> Int32 {
  if uvw_intersects_opposite_edges(p) {
    return if p.x.abs() >= p.y.abs() { 1 } else { 0 }
  }
  let sx = if signbit(p.x) { 1 } else { 0 }
  let sy = if signbit(p.y) { 1 } else { 0 }
  let sz = if signbit(p.z) { 1 } else { 0 }
  if (sx ^ sy ^ sz) == 0 {
    1
  } else {
    0
  }
}

///|
fn uvw_exit_point(p : @r3.Vector, axis : Int32) -> @r2.Point {
  if axis == 0 {
    let u = if p.y > 0.0 { 1.0 } else { -1.0 }
    return @r2.Point::new(u, (-u * p.x - p.z) / p.y)
  }
  let v = if p.x < 0.0 { 1.0 } else { -1.0 }
  @r2.Point::new((-v * p.y - p.z) / p.x, v)
}

///|
fn clip_destination(
  a : @r3.Vector,
  b : @r3.Vector,
  scaled_n : @r3.Vector,
  a_tan : @r3.Vector,
  b_tan : @r3.Vector,
  scale_uv : Double,
) -> (@r2.Point, Int32) {
  let max_safe = 1.0 - FACE_CLIP_ERROR_UV_COORD
  if b.z > 0.0 {
    let uv = @r2.Point::new(b.x / b.z, b.y / b.z)
    if uv.x.abs().max(uv.y.abs()) <= max_safe {
      return (uv, 0)
    }
  }
  let mut uv = uvw_exit_point(scaled_n, uvw_exit_axis(scaled_n)).mul(scale_uv)
  let p = @r3.Vector::new(uv.x, uv.y, 1.0)
  let mut score = if p.sub(a).dot(a_tan) < 0.0 {
    2
  } else if p.sub(b).dot(b_tan) < 0.0 {
    1
  } else {
    0
  }
  if score > 0 {
    if b.z <= 0.0 {
      score = 3
    } else {
      uv = @r2.Point::new(b.x / b.z, b.y / b.z)
    }
  }
  (uv, score)
}

///|
/// Clips spherical edge AB to cube face `f` expanded by `padding` in UV space.
pub fn clip_to_padded_face(
  a : Point,
  b : Point,
  f : Int32,
  padding : Double,
) -> (@r2.Point, @r2.Point)? {
  if face_from_vec(a.vec) == f && face_from_vec(b.vec) == f {
    let (au, av) = valid_face_xyz_to_uv(f, a.vec)
    let (bu, bv) = valid_face_xyz_to_uv(f, b.vec)
    return Some((@r2.Point::new(au, av), @r2.Point::new(bu, bv)))
  }
  let mut norm_uvw = face_xyz_to_uvw(f, a.point_cross(b)).vec
  let a_uvw = face_xyz_to_uvw(f, a).vec
  let b_uvw = face_xyz_to_uvw(f, b).vec
  let scale_uv = 1.0 + padding
  let scaled_n = @r3.Vector::new(
    scale_uv * norm_uvw.x,
    scale_uv * norm_uvw.y,
    norm_uvw.z,
  )
  if !uvw_intersects_face(scaled_n) {
    return None
  }
  if norm_uvw.x.abs().max(norm_uvw.y.abs().max(norm_uvw.z.abs())) <
    @math.scalbn(1.0, -511) {
    norm_uvw = norm_uvw.mul(@math.scalbn(1.0, 563))
  }
  norm_uvw = norm_uvw.normalize()
  let a_tan = norm_uvw.cross(a_uvw)
  let b_tan = b_uvw.cross(norm_uvw)
  let (a_uv, a_score) = clip_destination(
    b_uvw,
    a_uvw,
    scaled_n.mul(-1.0),
    b_tan,
    a_tan,
    scale_uv,
  )
  let (b_uv, b_score) = clip_destination(
    a_uvw, b_uvw, scaled_n, a_tan, b_tan, scale_uv,
  )
  if a_score + b_score < 3 {
    Some((a_uv, b_uv))
  } else {
    None
  }
}

///|
/// Clips spherical edge AB to cube face `f` (`[-1, 1] x [-1, 1]`).
pub fn clip_to_face(a : Point, b : Point, f : Int32) -> (@r2.Point, @r2.Point)? {
  clip_to_padded_face(a, b, f, 0.0)
}

///|
/// Reports whether 2D edge AB intersects closed 2D rectangle `r`.
pub fn edge_intersects_rect(a : @r2.Point, b : @r2.Point, r : @r2.Rect) -> Bool {
  if !r.intersects(@r2.Rect::from_points([a, b])) {
    return false
  }
  let n = b.sub(a).ortho()
  let i = if n.x >= 0.0 { 1 } else { 0 }
  let j = if n.y >= 0.0 { 1 } else { 0 }
  let max_v = n.dot(r.vertex_ij(i, j).sub(a))
  let min_v = n.dot(r.vertex_ij(1 - i, 1 - j).sub(a))
  max_v >= 0.0 && min_v <= 0.0
}

///|
fn sum_equal(u : Double, v : Double, w : Double) -> Bool {
  u + v == w && u == w - v && v == w - u
}

///|
/// Geodesic edge clipped to one cube face in UV space.
#derive(Eq, Debug)
pub(all) struct FaceSegment {
  face : Int32
  a : @r2.Point
  b : @r2.Point
}

///|
fn move_origin_to_valid_face(
  face_in : Int32,
  a : Point,
  ab : Point,
  a_uv_in : @r2.Point,
) -> (Int32, @r2.Point) {
  let max_safe = 1.0 - FACE_CLIP_ERROR_UV_COORD
  if a_uv_in.x.abs().max(a_uv_in.y.abs()) <= max_safe {
    return (face_in, a_uv_in)
  }
  let n = face_xyz_to_uvw(face_in, ab).vec
  if uvw_intersects_face(n) {
    let uv = uvw_exit_point(n, uvw_exit_axis(n))
    let exit = face_uv_to_xyz(face_in, uv.x, uv.y)
    let a_tan = ab.vec.normalize().cross(a.vec)
    if exit.sub(a.vec).dot(a_tan) >= -FACE_CLIP_ERROR_RADIANS {
      return (face_in, a_uv_in)
    }
  }
  let new_face = if a_uv_in.x.abs() >= a_uv_in.y.abs() {
    uvw_face(face_in, 0, if a_uv_in.x > 0.0 { 1 } else { 0 })
  } else {
    uvw_face(face_in, 1, if a_uv_in.y > 0.0 { 1 } else { 0 })
  }
  let (nu, nv) = valid_face_xyz_to_uv(new_face, a.vec)
  (new_face, @r2.Point::new((-1.0).max(1.0.min(nu)), (-1.0).max(1.0.min(nv))))
}

///|
fn next_face(
  face : Int32,
  exit : @r2.Point,
  axis : Int32,
  n : @r3.Vector,
  target_face : Int32,
) -> Int32 {
  let (exit_a, exit_1m) = if axis == 1 {
    (exit.y, exit.x)
  } else {
    (exit.x, exit.y)
  }
  let exit_a_pos = if exit_a > 0.0 { 1 } else { 0 }
  let exit_1m_pos = if exit_1m > 0.0 { 1 } else { 0 }
  if exit_1m.abs() == 1.0 &&
    uvw_face(face, 1 - axis, exit_1m_pos) == target_face &&
    sum_equal(exit.x * n.x, exit.y * n.y, -n.z) {
    return target_face
  }
  uvw_face(face, axis, exit_a_pos)
}

///|
/// Subdivides geodesic edge AB at every cube face crossing.
pub fn face_segments(a : Point, b : Point) -> Array[FaceSegment] {
  let (af0, au0, av0) = xyz_to_face_uv(a.vec)
  let (bf0, bu0, bv0) = xyz_to_face_uv(b.vec)
  if af0 == bf0 {
    return [
      { face: af0, a: @r2.Point::new(au0, av0), b: @r2.Point::new(bu0, bv0), },
    ]
  }
  let ab = a.point_cross(b)
  let (a_face, a_uv) = move_origin_to_valid_face(
    af0,
    a,
    ab,
    @r2.Point::new(au0, av0),
  )
  let (b_face, b_saved) = move_origin_to_valid_face(
    bf0,
    b,
    Point::from_vec(ab.vec.mul(-1.0)),
    @r2.Point::new(bu0, bv0),
  )
  let segments : Array[FaceSegment] = []
  let mut cur_face = a_face
  let mut cur_a = a_uv
  while cur_face != b_face {
    let n = face_xyz_to_uvw(cur_face, ab).vec
    let axis = uvw_exit_axis(n)
    let cur_b = uvw_exit_point(n, axis)
    segments.push({ face: cur_face, a: cur_a, b: cur_b, })
    let exit_xyz = face_uv_to_xyz(cur_face, cur_b.x, cur_b.y)
    cur_face = next_face(cur_face, cur_b, axis, n, b_face)
    let exit_uvw = face_xyz_to_uvw(cur_face, Point::from_vec(exit_xyz))
    cur_a = @r2.Point::new(exit_uvw.x(), exit_uvw.y())
  }
  segments.push({ face: cur_face, a: cur_a, b: b_saved, })
  segments
}
