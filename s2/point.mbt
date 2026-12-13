// Copyright 2014 Google Inc. All rights reserved.
// Copyright 2015 Google Inc. All rights reserved.
// Copyright 2018 Google Inc. All rights reserved.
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
// Ported and adapted from github.com/golang/geo/s2/{point,point_measures,centroids,matrix3x3}.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// IEEE-754 binary64 machine epsilon (2^-52).
pub const MACHINE_EPSILON64 : Double = 2.220446049250313080847263336181640625e-16

///|
/// S2 rounding epsilon (DBL_EPSILON / 2 = 2^-53).
const UNIT_ROUNDOFF64 : Double = MACHINE_EPSILON64 / 2.0

///|
/// Smallest positive normal IEEE-754 binary64 (2^-1022).
const SMALLEST_NORMAL_FLOAT64 : Double = 2.225073858507201383090232717332404064219215980462331830553327416887204434813918195854283159012511020564067339731035811005152434161553460108856012385377718821130777993532002330479610147442583636071921565046942503734208375250806650616658158948720491179968591639648500635908770118304874799780887753749949451580451605050915399856582470818645113537935804992115981085766051992433352114352390148795699609591288891602992641511063466313393663477586513029371762047325631781485664350872122828637642044846811407613911477062801689853244110024161447421618567166150540154285084716752901903161322778896729707373123334086988983175067838846926092773977972858659654941091369095406136467568702398678315290680984617210924625396728515625e-308

///|
const SQRT2 : Double = 1.41421356237309504880168872420969807856967187537694807317667974

///|
const SQRT3 : Double = 1.73205080756887729352744634150587236694280525381038062805580

///|
/// Mean Earth radius in kilometers (for convenience conversions).
pub const EARTH_RADIUS_KM : Double = 6371.01

///|
fn clamp_int(v : Int32, lo : Int32, hi : Int32) -> Int32 {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
fn ilogb_pos(x : Double) -> Int32 {
  let bits = x.reinterpret_as_uint64()
  let exp = ((bits >> 52) & 0x7FFUL).to_int()
  if exp == 0 {
    let mant = bits & 0x000F_FFFF_FFFF_FFFFUL
    if mant == 0UL {
      return -2147483647
    }
    let msb = 63 - mant.clz()
    msb - 1074
  } else {
    exp - 1023
  }
}

///|
fn signbit(x : Double) -> Bool {
  x.reinterpret_as_uint64() >> 63 != 0UL
}

///|
fn ieee_remainder(x : Double, y : Double) -> Double {
  if x.is_nan() || y.is_nan() || x.is_inf() || y == 0.0 {
    return @double.not_a_number
  }
  if y.is_inf() {
    return x
  }
  let ay = y.abs()
  let q = x / ay
  let f = q.floor()
  let frac = q - f
  let n = if frac < 0.5 {
    f
  } else if frac > 0.5 {
    f + 1.0
  } else {
    let half = f * 0.5
    if half == half.floor() {
      f
    } else {
      f + 1.0
    }
  }
  x - n * ay
}

///|
fn nextafter(x : Double, y : Double) -> Double {
  if x.is_nan() || y.is_nan() {
    return @double.not_a_number
  }
  if x == y {
    return y
  }
  if x == 0.0 {
    if y > 0.0 {
      return 1UL.reinterpret_as_double()
    } else {
      return 0x8000_0000_0000_0001UL.reinterpret_as_double()
    }
  }
  let bits = x.reinterpret_as_uint64()
  let next_bits = if (x > 0.0 && y > x) || (x < 0.0 && y < x) {
    bits + 1UL
  } else {
    bits - 1UL
  }
  next_bits.reinterpret_as_double()
}

///|
/// A point on the unit sphere S^2 represented as a 3D vector.
#derive(Eq, Compare, Debug)
pub(all) struct Point {
  vec : @r3.Vector
}

///|
/// Wraps an `r3.Vector` directly without re-normalizing (for raw/intermediate points).
pub fn Point::from_vec(vec : @r3.Vector) -> Point {
  { vec, }
}

///|
/// Constructs a normalized unit `Point` from Cartesian coordinates.
/// Returns `Point::origin()` if all coordinates are zero.
pub fn Point::from_coords(x : Double, y : Double, z : Double) -> Point {
  if x == 0.0 && y == 0.0 && z == 0.0 {
    return Point::origin()
  }
  { vec: @r3.Vector::new(x, y, z).normalize(), }
}

///|
/// Returns the canonical S2 origin point used as the reference "point at infinity"
/// for spherical point-in-polygon ray crossing tests.
pub fn Point::origin() -> Point {
  {
    vec: @r3.Vector::new(
      -0.0099994664350250197, 0.0025924542609324121, 0.99994664350250195,
    ),
  }
}

///|
/// Returns the underlying x coordinate.
pub fn Point::x(self : Point) -> Double {
  self.vec.x
}

///|
/// Returns the underlying y coordinate.
pub fn Point::y(self : Point) -> Double {
  self.vec.y
}

///|
/// Returns the underlying z coordinate.
pub fn Point::z(self : Point) -> Double {
  self.vec.z
}

///|
/// Returns the normalized version of `self`.
pub fn Point::normalize(self : Point) -> Point {
  { vec: self.vec.normalize(), }
}

///|
/// Reports whether `self` is approximately unit length.
pub fn Point::is_unit(self : Point) -> Bool {
  self.vec.is_unit()
}

///|
/// Returns a non-zero vector orthogonal to both `self` and `other`, robust
/// for nearly parallel, identical, or antipodal inputs.
pub fn Point::point_cross(self : Point, other : Point) -> Point {
  let x = self.vec.add(other.vec).cross(other.vec.sub(self.vec))
  if x == @r3.Vector::zero() {
    return { vec: self.vec.ortho(), }
  }
  { vec: x, }
}

///|
/// Returns the geodesic angle between two points on the unit sphere.
pub fn Point::distance(self : Point, other : Point) -> @s1.Angle {
  self.vec.angle(other.vec)
}

///|
/// Kahan's stable angle formula 2 * atan2(|a - b|, |a + b|) for unit vectors.
pub fn Point::stable_angle(self : Point, other : Point) -> @s1.Angle {
  @s1.Angle::from_radians(
    2.0 *
    @math.atan2(self.vec.sub(other.vec).norm(), self.vec.add(other.vec).norm()),
  )
}

///|
/// Reports whether two points are within `max_error` radians (default 1e-15).
pub fn Point::approx_equal(
  self : Point,
  other : Point,
  max_error~ : Double = 1.0e-15,
) -> Bool {
  self.distance(other).radians() <= max_error
}

///|
/// Computes the `s1.ChordAngle` between two unit points.
pub fn chord_angle_between_points(x : Point, y : Point) -> @s1.ChordAngle {
  @s1.ChordAngle::from_squared_length(4.0.min(x.vec.sub(y.vec).norm2()))
}

///|
/// Returns a unit vector orthogonal to `a` avoiding zero coordinates where possible.
pub fn ortho(a : Point) -> Point {
  let (tx, ty, tz) = match a.vec.largest_component() {
    XAxis => (0.012, 0.0053, 1.0)
    YAxis => (1.0, 0.0053, 0.00457)
    ZAxis => (0.012, 1.0, 0.00457)
  }
  { vec: a.vec.cross(@r3.Vector::new(tx, ty, tz)).normalize(), }
}

///|
/// Reference direction used for semi-open polygon vertex containment.
pub fn Point::reference_dir(self : Point) -> Point {
  ortho(self)
}

///|
/// Rotates unit point `p` about unit `axis` by `angle`.
pub fn rotate(p : Point, axis : Point, angle : @s1.Angle) -> Point {
  let center = axis.vec.mul(p.vec.dot(axis.vec))
  let dx = p.vec.sub(center)
  let dy = axis.vec.cross(p.vec)
  let rad = angle.radians()
  {
    vec: dx
    .mul(@math.cos(rad))
    .add(dy.mul(@math.sin(rad)))
    .add(center)
    .normalize(),
  }
}

///|
/// Reports whether `a`, `b`, `c` appear in CCW order around `o`.
pub fn ordered_ccw(a : Point, b : Point, c : Point, o : Point) -> Bool {
  let mut sum = 0
  if robust_sign(b, o, a) != Clockwise {
    sum += 1
  }
  if robust_sign(c, o, b) != Clockwise {
    sum += 1
  }
  if robust_sign(a, o, c) == CounterClockwise {
    sum += 1
  }
  sum >= 2
}

///|
/// Reports whether the spherical triangle area computed by Girard's formula.
pub fn girard_area(a : Point, b : Point, c : Point) -> Double {
  let ab = a.point_cross(b)
  let bc = b.point_cross(c)
  let ac = a.point_cross(c)
  let area = ab.vec.angle(ac.vec).radians() -
    ab.vec.angle(bc.vec).radians() +
    bc.vec.angle(ac.vec).radians()
  if area < 0.0 {
    0.0
  } else {
    area
  }
}

///|
/// Returns the area of spherical triangle ABC using L'Huilier's theorem with
/// automatic fallback to Girard's formula for long skinny triangles.
pub fn point_area(a : Point, b : Point, c : Point) -> Double {
  let sa = b.stable_angle(c).radians()
  let sb = c.stable_angle(a).radians()
  let sc = a.stable_angle(b).radians()
  let s = 0.5 * (sa + sb + sc)
  if s >= 3.0e-4 {
    let dmin = s - sa.max(sb.max(sc))
    if dmin < 1.0e-2 * s * s * s * s * s {
      let area = girard_area(a, b, c)
      if dmin < s * 0.1 * (area + 5.0e-15) {
        return area
      }
    }
  }
  let prod = @math.tan(0.5 * s) *
    @math.tan(0.5 * (s - sa)) *
    @math.tan(0.5 * (s - sb)) *
    @math.tan(0.5 * (s - sc))
  4.0 * @math.atan(0.0.max(prod).sqrt())
}

///|
/// Returns positive area for CCW triangles and negative for CW triangles.
pub fn signed_area(a : Point, b : Point, c : Point) -> Double {
  robust_sign(a, b, c).to_int().to_double() * point_area(a, b, c)
}

///|
/// Returns the interior angle at vertex `b` in spherical triangle ABC in [0, pi].
pub fn point_angle(a : Point, b : Point, c : Point) -> @s1.Angle {
  a.point_cross(b).vec.angle(c.point_cross(b).vec)
}

///|
/// Returns the signed exterior turn angle at vertex `b` along A -> B -> C.
pub fn turn_angle(a : Point, b : Point, c : Point) -> @s1.Angle {
  let angle = a.point_cross(b).vec.angle(b.point_cross(c).vec)
  if robust_sign(a, b, c) == CounterClockwise {
    angle
  } else {
    -angle
  }
}

///|
/// Returns the true (mass) centroid of spherical triangle ABC scaled by its signed area.
pub fn true_centroid(a : Point, b : Point, c : Point) -> Point {
  let sa = b.distance(c).radians()
  let ra = if sa != 0.0 { sa / @math.sin(sa) } else { 1.0 }
  let sb = c.distance(a).radians()
  let rb = if sb != 0.0 { sb / @math.sin(sb) } else { 1.0 }
  let sc = a.distance(b).radians()
  let rc = if sc != 0.0 { sc / @math.sin(sc) } else { 1.0 }
  let x = @r3.Vector::new(a.x(), b.x() - a.x(), c.x() - a.x())
  let y = @r3.Vector::new(a.y(), b.y() - a.y(), c.y() - a.y())
  let z = @r3.Vector::new(a.z(), b.z() - a.z(), c.z() - a.z())
  let r = @r3.Vector::new(ra, rb - ra, rc - ra)
  {
    vec: @r3.Vector::new(
      y.cross(z).dot(r),
      z.cross(x).dot(r),
      x.cross(y).dot(r),
    ).mul(0.5),
  }
}

///|
/// Returns the true centroid of geodesic edge AB scaled by its length.
pub fn edge_true_centroid(a : Point, b : Point) -> Point {
  let v_diff = a.vec.sub(b.vec)
  let v_sum = a.vec.add(b.vec)
  let sin2 = v_diff.norm2()
  let cos2 = v_sum.norm2()
  if cos2 == 0.0 {
    return { vec: @r3.Vector::zero(), }
  }
  { vec: v_sum.mul((sin2 / cos2).sqrt()), }
}

///|
/// Returns the planar centroid of triangle ABC.
pub fn planar_centroid(a : Point, b : Point, c : Point) -> Point {
  { vec: a.vec.add(b.vec).add(c.vec).mul(1.0 / 3.0), }
}

///|
priv struct Matrix3x3 {
  c0 : Point
  c1 : Point
  c2 : Point
}

///|
fn get_frame(p : Point) -> Matrix3x3 {
  let c2 = p
  let c1 = ortho(p)
  let c0 = Point::from_vec(c1.vec.cross(p.vec))
  { c0, c1, c2, }
}

///|
fn from_frame(m : Matrix3x3, q : Point) -> Point {
  Point::from_vec(
    @r3.Vector::new(
      m.c0.x() * q.x() + m.c1.x() * q.y() + m.c2.x() * q.z(),
      m.c0.y() * q.x() + m.c1.y() * q.y() + m.c2.y() * q.z(),
      m.c0.z() * q.x() + m.c1.z() * q.y() + m.c2.z() * q.z(),
    ),
  )
}

///|
/// Generates `num_vertices` evenly spaced CCW vertices on a spherical circle of
/// angular `radius` around `center`.
pub fn regular_points(
  center : Point,
  radius : @s1.Angle,
  num_vertices : Int32,
) -> Array[Point] {
  let frame = get_frame(center)
  let z = @math.cos(radius.radians())
  let r = @math.sin(radius.radians())
  let step = 2.0 * @math.PI / num_vertices.to_double()
  let out : Array[Point] = Array(capacity=num_vertices)
  for i in 0..<num_vertices {
    let ang = i.to_double() * step
    let p = Point::from_vec(
      @r3.Vector::new(r * @math.cos(ang), r * @math.sin(ang), z),
    )
    out.push(from_frame(frame, p).normalize())
  }
  out
}

///|
pub impl Show for Point with fn output(self, logger) {
  logger.write_string("(\{self.x()}, \{self.y()}, \{self.z()})")
}
