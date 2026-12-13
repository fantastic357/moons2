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
// Ported and adapted from github.com/golang/geo/s2/stuv.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// Maximum valid discrete (si, ti) coordinate = 2^31.
pub const MAX_SI_TI : UInt32 = 0x8000_0000U

///|
/// Converts a discrete si/ti coordinate in [0, 2^31] to s/t in [0, 1].
pub fn si_ti_to_st(si : UInt32) -> Double {
  if si > MAX_SI_TI {
    return 1.0
  }
  si.to_double() / MAX_SI_TI.to_double()
}

///|
/// Converts an s/t value to the nearest discrete si/ti coordinate.
pub fn st_to_si_ti(s : Double) -> UInt32 {
  if s < 0.0 {
    (s * MAX_SI_TI.to_double() - 0.5)
    .to_int64()
    .reinterpret_as_uint64()
    .to_uint()
  } else {
    (s * MAX_SI_TI.to_double() + 0.5).to_uint()
  }
}

///|
/// Quadratic S2 projection from cell-space s in [0, 1] to cube-space u in [-1, 1].
pub fn st_to_uv(s : Double) -> Double {
  if s >= 0.5 {
    1.0 / 3.0 * (4.0 * s * s - 1.0)
  } else {
    1.0 / 3.0 * (1.0 - 4.0 * (1.0 - s) * (1.0 - s))
  }
}

///|
/// Inverse quadratic S2 projection from cube-space u in [-1, 1] to cell-space s in [0, 1].
pub fn uv_to_st(u : Double) -> Double {
  if u >= 0.0 {
    0.5 * (1.0 + 3.0 * u).sqrt()
  } else {
    1.0 - 0.5 * (1.0 - 3.0 * u).sqrt()
  }
}

///|
/// Returns the S2 cube face index in [0, 5] containing direction vector `r`.
pub fn face_from_vec(r : @r3.Vector) -> Int32 {
  match r.largest_component() {
    XAxis => if r.x < 0.0 { 3 } else { 0 }
    YAxis => if r.y < 0.0 { 4 } else { 1 }
    ZAxis => if r.z < 0.0 { 5 } else { 2 }
  }
}

///|
/// Converts leaf-cell index i in [0, 2^30] to minimum s/t value.
pub fn ij_to_st_min(i : Int32) -> Double {
  i.to_double() / MAX_SIZE.to_double()
}

///|
/// Converts s/t in [0, 1] to leaf-cell index i/j in [0, 2^30 - 1].
pub fn st_to_ij(s : Double) -> Int32 {
  clamp_int((MAX_SIZE.to_double() * s).floor().to_int(), 0, MAX_SIZE - 1)
}

///|
/// Projects direction vector `r` onto cube face `face` (assumes positive face dot product).
pub fn valid_face_xyz_to_uv(face : Int32, r : @r3.Vector) -> (Double, Double) {
  match face {
    0 => (r.y / r.x, r.z / r.x)
    1 => (-r.x / r.y, r.z / r.y)
    2 => (-r.x / r.z, -r.y / r.z)
    3 => (r.z / r.x, r.y / r.x)
    4 => (r.z / r.y, -r.x / r.y)
    _ => (-r.y / r.z, -r.x / r.z)
  }
}

///|
/// Projects a 3D direction vector to `(face, u, v)`.
pub fn xyz_to_face_uv(r : @r3.Vector) -> (Int32, Double, Double) {
  let f = face_from_vec(r)
  let (u, v) = valid_face_xyz_to_uv(f, r)
  (f, u, v)
}

///|
/// Converts `(face, u, v)` into an unnormalized 3D vector on the biunit cube.
pub fn face_uv_to_xyz(face : Int32, u : Double, v : Double) -> @r3.Vector {
  match face {
    0 => @r3.Vector::new(1.0, u, v)
    1 => @r3.Vector::new(-u, 1.0, v)
    2 => @r3.Vector::new(-u, -v, 1.0)
    3 => @r3.Vector::new(-1.0, -v, -u)
    4 => @r3.Vector::new(v, -1.0, -u)
    _ => @r3.Vector::new(v, u, -1.0)
  }
}

///|
/// Projects `p` onto `face` if its dot product with the face normal is strictly positive.
pub fn face_xyz_to_uv(face : Int32, p : Point) -> (Double, Double)? {
  let ok = match face {
    0 => p.x() > 0.0
    1 => p.y() > 0.0
    2 => p.z() > 0.0
    3 => p.x() < 0.0
    4 => p.y() < 0.0
    _ => p.z() < 0.0
  }
  if !ok {
    return None
  }
  Some(valid_face_xyz_to_uv(face, p.vec))
}

///|
/// Transforms `p` into the right-handed `(u, v, w)` frame of `face`.
pub fn face_xyz_to_uvw(face : Int32, p : Point) -> Point {
  match face {
    0 => Point::from_vec(@r3.Vector::new(p.y(), p.z(), p.x()))
    1 => Point::from_vec(@r3.Vector::new(-p.x(), p.z(), p.y()))
    2 => Point::from_vec(@r3.Vector::new(-p.x(), -p.y(), p.z()))
    3 => Point::from_vec(@r3.Vector::new(-p.z(), -p.y(), -p.x()))
    4 => Point::from_vec(@r3.Vector::new(-p.z(), p.x(), -p.y()))
    _ => Point::from_vec(@r3.Vector::new(p.y(), p.x(), -p.z()))
  }
}

///|
/// Converts `(face, si, ti)` to an unnormalized `Point`.
pub fn face_si_ti_to_xyz(face : Int32, si : UInt32, ti : UInt32) -> Point {
  Point::from_vec(
    face_uv_to_xyz(face, st_to_uv(si_ti_to_st(si)), st_to_uv(si_ti_to_st(ti))),
  )
}

///|
/// Right-handed normal for an edge along +v at coordinate `u` on `face`.
pub fn u_norm(face : Int32, u : Double) -> @r3.Vector {
  match face {
    0 => @r3.Vector::new(u, -1.0, 0.0)
    1 => @r3.Vector::new(1.0, u, 0.0)
    2 => @r3.Vector::new(1.0, 0.0, u)
    3 => @r3.Vector::new(-u, 0.0, 1.0)
    4 => @r3.Vector::new(0.0, -u, 1.0)
    _ => @r3.Vector::new(0.0, -1.0, -u)
  }
}

///|
/// Right-handed normal for an edge along +u at coordinate `v` on `face`.
pub fn v_norm(face : Int32, v : Double) -> @r3.Vector {
  match face {
    0 => @r3.Vector::new(-v, 0.0, 1.0)
    1 => @r3.Vector::new(0.0, -v, 1.0)
    2 => @r3.Vector::new(0.0, -1.0, -v)
    3 => @r3.Vector::new(v, -1.0, 0.0)
    4 => @r3.Vector::new(1.0, v, 0.0)
    _ => @r3.Vector::new(1.0, 0.0, v)
  }
}

///|
fn uvw_axis(face : Int32, axis : Int32) -> Point {
  match (face, axis) {
    (0, 0) => Point::from_vec(@r3.Vector::new(0.0, 1.0, 0.0))
    (0, 1) => Point::from_vec(@r3.Vector::new(0.0, 0.0, 1.0))
    (0, _) => Point::from_vec(@r3.Vector::new(1.0, 0.0, 0.0))
    (1, 0) => Point::from_vec(@r3.Vector::new(-1.0, 0.0, 0.0))
    (1, 1) => Point::from_vec(@r3.Vector::new(0.0, 0.0, 1.0))
    (1, _) => Point::from_vec(@r3.Vector::new(0.0, 1.0, 0.0))
    (2, 0) => Point::from_vec(@r3.Vector::new(-1.0, 0.0, 0.0))
    (2, 1) => Point::from_vec(@r3.Vector::new(0.0, -1.0, 0.0))
    (2, _) => Point::from_vec(@r3.Vector::new(0.0, 0.0, 1.0))
    (3, 0) => Point::from_vec(@r3.Vector::new(0.0, 0.0, -1.0))
    (3, 1) => Point::from_vec(@r3.Vector::new(0.0, -1.0, 0.0))
    (3, _) => Point::from_vec(@r3.Vector::new(-1.0, 0.0, 0.0))
    (4, 0) => Point::from_vec(@r3.Vector::new(0.0, 0.0, -1.0))
    (4, 1) => Point::from_vec(@r3.Vector::new(1.0, 0.0, 0.0))
    (4, _) => Point::from_vec(@r3.Vector::new(0.0, -1.0, 0.0))
    (_, 0) => Point::from_vec(@r3.Vector::new(0.0, 1.0, 0.0))
    (_, 1) => Point::from_vec(@r3.Vector::new(1.0, 0.0, 0.0))
    (_, _) => Point::from_vec(@r3.Vector::new(0.0, 0.0, -1.0))
  }
}

///|
fn uvw_face(face : Int32, axis : Int32, direction : Int32) -> Int32 {
  match (face, axis, direction) {
    (0, 0, 0) => 4
    (0, 0, _) => 1
    (0, 1, 0) => 5
    (0, 1, _) => 2
    (0, _, 0) => 3
    (0, _, _) => 0
    (1, 0, 0) => 0
    (1, 0, _) => 3
    (1, 1, 0) => 5
    (1, 1, _) => 2
    (1, _, 0) => 4
    (1, _, _) => 1
    (2, 0, 0) => 0
    (2, 0, _) => 3
    (2, 1, 0) => 1
    (2, 1, _) => 4
    (2, _, 0) => 5
    (2, _, _) => 2
    (3, 0, 0) => 2
    (3, 0, _) => 5
    (3, 1, 0) => 1
    (3, 1, _) => 4
    (3, _, 0) => 0
    (3, _, _) => 3
    (4, 0, 0) => 2
    (4, 0, _) => 5
    (4, 1, 0) => 3
    (4, 1, _) => 0
    (4, _, 0) => 1
    (4, _, _) => 4
    (_, 0, 0) => 4
    (_, 0, _) => 1
    (_, 1, 0) => 3
    (_, 1, _) => 0
    (_, _, 0) => 2
    (_, _, _) => 5
  }
}

///|
pub fn u_axis(face : Int32) -> Point {
  uvw_axis(face, 0)
}

///|
pub fn v_axis(face : Int32) -> Point {
  uvw_axis(face, 1)
}

///|
pub fn unit_norm(face : Int32) -> Point {
  uvw_axis(face, 2)
}
