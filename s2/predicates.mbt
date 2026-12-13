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
// Ported and adapted from github.com/golang/geo/s2/predicates.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
const MAX_DETERMINANT_ERROR : Double = 1.8274 * MACHINE_EPSILON64

///|
const DET_ERROR_MULTIPLIER : Double = 3.2321 * MACHINE_EPSILON64

///|
/// Orientation of three points on S^2.
#derive(Eq, Debug)
pub(all) enum Direction {
  Clockwise
  Indeterminate
  CounterClockwise
}

///|
/// Converts `Direction` to -1 (CW), 0 (Indeterminate), or +1 (CCW).
pub fn Direction::to_int(self : Direction) -> Int32 {
  match self {
    Clockwise => -1
    Indeterminate => 0
    CounterClockwise => 1
  }
}

///|
/// Constructs a `Direction` from signum (-1, 0, +1).
pub fn Direction::from_int(v : Int32) -> Direction {
  if v > 0 {
    CounterClockwise
  } else if v < 0 {
    Clockwise
  } else {
    Indeterminate
  }
}

///|
/// Reverses orientation.
pub fn Direction::negate(self : Direction) -> Direction {
  match self {
    Clockwise => CounterClockwise
    Indeterminate => Indeterminate
    CounterClockwise => Clockwise
  }
}

///|
/// Fast orientation test returning true iff A, B, C are strictly CCW.
/// Guarantees `if sign(a, b, c) { !sign(c, b, a) }`.
pub fn sign(a : Point, b : Point, c : Point) -> Bool {
  c.vec.cross(a.vec).dot(b.vec) > 0.0
}

///|
/// Fast floating-point orientation triage with conservative determinant error bound.
pub fn triage_sign(a : Point, b : Point, c : Point) -> Direction {
  let det = a.vec.cross(b.vec).dot(c.vec)
  if det > MAX_DETERMINANT_ERROR {
    return CounterClockwise
  }
  if det < -MAX_DETERMINANT_ERROR {
    return Clockwise
  }
  Indeterminate
}

///|
fn stable_sign(a : Point, b : Point, c : Point) -> Direction {
  let ab = b.vec.sub(a.vec)
  let ab2 = ab.norm2()
  let bc = c.vec.sub(b.vec)
  let bc2 = bc.norm2()
  let ca = a.vec.sub(c.vec)
  let ca2 = ca.norm2()
  let (e1, e2, op) = if ab2 >= bc2 && ab2 >= ca2 {
    (ca, bc, c.vec)
  } else if bc2 >= ca2 {
    (ab, ca, a.vec)
  } else {
    (bc, ab, b.vec)
  }
  let det = -e1.cross(e2).dot(op)
  let max_err = DET_ERROR_MULTIPLIER * (e1.norm2() * e2.norm2()).sqrt()
  let min_no_underflow = DET_ERROR_MULTIPLIER * SMALLEST_NORMAL_FLOAT64.sqrt()
  if max_err < min_no_underflow {
    return Indeterminate
  }
  if det > max_err {
    return CounterClockwise
  }
  if det < -max_err {
    return Clockwise
  }
  Indeterminate
}

///|
/// Exact orientation test using `@r3.PreciseVector` (BigInt dyadic rationals)
/// plus Edelsbrunner-Muecke Simulation of Simplicity when determinant == 0.
pub fn exact_sign(a : Point, b : Point, c : Point, perturb : Bool) -> Direction {
  let mut perm_sign = 1
  let mut pa = a
  let mut pb = b
  let mut pc = c
  if pa.vec.cmp(pb.vec) > 0 {
    let tmp = pa
    pa = pb
    pb = tmp
    perm_sign = -perm_sign
  }
  if pb.vec.cmp(pc.vec) > 0 {
    let tmp = pb
    pb = pc
    pc = tmp
    perm_sign = -perm_sign
  }
  if pa.vec.cmp(pb.vec) > 0 {
    let tmp = pa
    pa = pb
    pb = tmp
    perm_sign = -perm_sign
  }
  let xa = @r3.PreciseVector::from_vector(pa.vec)
  let xb = @r3.PreciseVector::from_vector(pb.vec)
  let xc = @r3.PreciseVector::from_vector(pc.vec)
  let xb_cross_xc = xb.cross(xc)
  let det = xa.dot(xb_cross_xc)
  let mut det_sign = det.sign()
  if det_sign == 0 && perturb {
    det_sign = symbolically_perturbed_sign(xa, xb, xc, xb_cross_xc).to_int()
  }
  Direction::from_int(perm_sign * det_sign)
}

///|
/// Simulation of Simplicity tie-breaking for strictly ordered distinct coplanar points a < b < c.
fn symbolically_perturbed_sign(
  a : @r3.PreciseVector,
  b : @r3.PreciseVector,
  c : @r3.PreciseVector,
  b_cross_c : @r3.PreciseVector,
) -> Direction {
  let mut s = b_cross_c.z.sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = b_cross_c.y.sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = b_cross_c.x.sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = c.x.mul(a.y).sub(c.y.mul(a.x)).sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = c.x.sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = -c.y.sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = c.z.mul(a.x).sub(c.x.mul(a.z)).sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = c.z.sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = a.x.mul(b.y).sub(a.y.mul(b.x)).sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = -b.x.sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = b.y.sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  s = a.x.sign()
  if s != 0 {
    return Direction::from_int(s)
  }
  CounterClockwise
}

///|
/// Fallback path for `robust_sign` when `triage_sign` is indeterminate.
pub fn expensive_sign(a : Point, b : Point, c : Point) -> Direction {
  if a == b || b == c || c == a {
    return Indeterminate
  }
  let det_sign = stable_sign(a, b, c)
  if det_sign != Indeterminate {
    return det_sign
  }
  exact_sign(a, b, c, true)
}

///|
/// Exact, rotation-invariant, anti-symmetric orientation predicate on S^2.
/// Returns `Indeterminate` if and only if two input points are equal.
pub fn robust_sign(a : Point, b : Point, c : Point) -> Direction {
  let s = triage_sign(a, b, c)
  if s != Indeterminate {
    return s
  }
  expensive_sign(a, b, c)
}

///|
fn cos_distance(x : Point, y : Point) -> (Double, Double) {
  let c = x.vec.dot(y.vec)
  (c, 9.5 * UNIT_ROUNDOFF64 * c.abs() + 1.5 * UNIT_ROUNDOFF64)
}

///|
fn sin2_distance(x : Point, y : Point) -> (Double, Double) {
  let n = x.vec.sub(y.vec).cross(x.vec.add(y.vec))
  let s2 = 0.25 * n.norm2()
  let u = UNIT_ROUNDOFF64
  let err = (21.0 + 4.0 * SQRT3) * u * s2 +
    32.0 * SQRT3 * u * u * s2.sqrt() +
    768.0 * u * u * u * u
  (s2, err)
}

///|
fn triage_compare_cos_distances(x : Point, a : Point, b : Point) -> Int32 {
  let (cos_ax, err_ax) = cos_distance(a, x)
  let (cos_bx, err_bx) = cos_distance(b, x)
  let diff = cos_ax - cos_bx
  let err = err_ax + err_bx
  if diff > err {
    -1
  } else if diff < -err {
    1
  } else {
    0
  }
}

///|
fn triage_compare_sin2_distances(x : Point, a : Point, b : Point) -> Int32 {
  let (s2_ax, err_ax) = sin2_distance(a, x)
  let (s2_bx, err_bx) = sin2_distance(b, x)
  let diff = s2_ax - s2_bx
  let err = err_ax + err_bx
  if diff > err {
    1
  } else if diff < -err {
    -1
  } else {
    0
  }
}

///|
fn exact_compare_distances(
  x : @r3.PreciseVector,
  a : @r3.PreciseVector,
  b : @r3.PreciseVector,
) -> Int32 {
  let cos_ax = x.dot(a)
  let cos_bx = x.dot(b)
  let a_sign = cos_ax.sign()
  let b_sign = cos_bx.sign()
  if a_sign != b_sign {
    return if a_sign > b_sign { -1 } else { 1 }
  }
  let cos_ax2 = cos_ax.mul(cos_ax)
  let cos_bx2 = cos_bx.mul(cos_bx)
  let cmp = cos_bx2.mul(a.norm2()).sub(cos_ax2.mul(b.norm2()))
  a_sign * cmp.sign()
}

///|
/// Exact self-consistent distance comparison: returns -1 if AX < BX, 0 if A == B, +1 if AX > BX.
pub fn compare_distances(x : Point, a : Point, b : Point) -> Int32 {
  let mut s = triage_compare_cos_distances(x, a, b)
  if s != 0 {
    return s
  }
  if a == b {
    return 0
  }
  let cos_ax = a.vec.dot(x.vec)
  if cos_ax > 1.0 / SQRT2 {
    s = triage_compare_sin2_distances(x, a, b)
  } else if cos_ax < -1.0 / SQRT2 {
    s = -triage_compare_sin2_distances(x, a, b)
  }
  if s != 0 {
    return s
  }
  s = exact_compare_distances(
    @r3.PreciseVector::from_vector(x.vec),
    @r3.PreciseVector::from_vector(a.vec),
    @r3.PreciseVector::from_vector(b.vec),
  )
  if s != 0 {
    return s
  }
  // Symbolic tie-breaking: smaller lexicographic point has higher pedestal -> larger distance.
  match a.vec.cmp(b.vec) {
    -1 => 1
    1 => -1
    _ => 0
  }
}

///|
/// Compares the exact spherical distance XY against chord angle `r`:
/// returns -1 if XY < r, 0 if XY == r, +1 if XY > r.
pub fn compare_distance(x : Point, y : Point, r : @s1.ChordAngle) -> Int32 {
  let r2 = r.length2()
  let (cos_xy, cos_xy_err) = cos_distance(x, y)
  let cos_r = 1.0 - 0.5 * r2
  let cos_r_err = 2.0 * UNIT_ROUNDOFF64 * cos_r
  let diff = cos_xy - cos_r
  let err = cos_xy_err + cos_r_err
  if diff > err {
    return -1
  }
  if diff < -err {
    return 1
  }
  if r2 < 2.0 - SQRT2 {
    let (s2_xy, s2_xy_err) = sin2_distance(x, y)
    let s2_r = r2 * (1.0 - 0.25 * r2)
    let s2_r_err = 3.0 * UNIT_ROUNDOFF64 * s2_r
    let sdiff = s2_xy - s2_r
    let serr = s2_xy_err + s2_r_err
    if sdiff > serr {
      return 1
    }
    if sdiff < -serr {
      return -1
    }
  }
  let px = @r3.PreciseVector::from_vector(x.vec)
  let py = @r3.PreciseVector::from_vector(y.vec)
  let cos_xy_p = px.dot(py)
  let one = @r3.Dyadic::from_double(1.0)
  let half = @r3.Dyadic::from_double(0.5)
  let cos_r_p = one.sub(half.mul(@r3.Dyadic::from_double(r2)))
  let xy_sign = cos_xy_p.sign()
  let r_sign = cos_r_p.sign()
  if xy_sign != r_sign {
    return if xy_sign > r_sign { -1 } else { 1 }
  }
  let lhs = cos_r_p.mul(cos_r_p).mul(px.norm2().mul(py.norm2()))
  let rhs = cos_xy_p.mul(cos_xy_p)
  xy_sign * lhs.sub(rhs).sign()
}

///|
/// Reports the exact sign (-1, 0, +1) of `a.dot(b)` for vectors with |a|^2 <= 2, |b|^2 <= 2.
pub fn sign_dot_prod(a : Point, b : Point) -> Int32 {
  let max_err = 3.046875 * MACHINE_EPSILON64
  let na = a.vec.dot(b.vec)
  if na.abs() > max_err {
    return if na > 0.0 { 1 } else { -1 }
  }
  @r3.PreciseVector::from_vector(a.vec)
  .dot(@r3.PreciseVector::from_vector(b.vec))
  .sign()
}
