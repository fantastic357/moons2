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
// Ported and adapted from github.com/golang/geo/r3/vector.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// Enumerates the three coordinate axes of R^3.
#derive(Eq, Debug)
pub(all) enum Axis {
  XAxis
  YAxis
  ZAxis
}

///|
/// A 3D Euclidean vector in R^3.
#derive(Eq, Debug)
pub(all) struct Vector {
  x : Double
  y : Double
  z : Double
}

///|
/// Constructs a 3D vector.
pub fn Vector::new(x : Double, y : Double, z : Double) -> Vector {
  { x, y, z, }
}

///|
/// Returns the zero vector (0, 0, 0).
pub fn Vector::zero() -> Vector {
  { x: 0.0, y: 0.0, z: 0.0, }
}

///|
/// Reports whether two vectors are component-wise within `max_error` (default 1e-16).
pub fn Vector::approx_equal(
  self : Vector,
  other : Vector,
  max_error~ : Double = 1.0e-16,
) -> Bool {
  (self.x - other.x).abs() < max_error &&
  (self.y - other.y).abs() < max_error &&
  (self.z - other.z).abs() < max_error
}

///|
/// Returns the squared Euclidean norm.
pub fn Vector::norm2(self : Vector) -> Double {
  self.dot(self)
}

///|
/// Returns the Euclidean norm.
pub fn Vector::norm(self : Vector) -> Double {
  self.norm2().sqrt()
}

///|
/// Returns a unit vector in the same direction (or zero vector if zero).
pub fn Vector::normalize(self : Vector) -> Vector {
  let n2 = self.norm2()
  if n2 == 0.0 {
    return Vector::zero()
  }
  self.mul(1.0 / n2.sqrt())
}

///|
/// Reports whether this vector has approximately unit length (within 5e-14).
pub fn Vector::is_unit(self : Vector) -> Bool {
  (self.norm2() - 1.0).abs() <= 5.0e-14
}

///|
/// Returns the component-wise absolute value vector.
pub fn Vector::abs(self : Vector) -> Vector {
  { x: self.x.abs(), y: self.y.abs(), z: self.z.abs(), }
}

///|
/// Vector addition.
pub fn Vector::add(self : Vector, other : Vector) -> Vector {
  { x: self.x + other.x, y: self.y + other.y, z: self.z + other.z, }
}

///|
/// Vector subtraction.
pub fn Vector::sub(self : Vector, other : Vector) -> Vector {
  { x: self.x - other.x, y: self.y - other.y, z: self.z - other.z, }
}

///|
/// Scalar multiplication.
pub fn Vector::mul(self : Vector, m : Double) -> Vector {
  { x: m * self.x, y: m * self.y, z: m * self.z, }
}

///|
/// Dot product.
pub fn Vector::dot(self : Vector, other : Vector) -> Double {
  self.x * other.x + self.y * other.y + self.z * other.z
}

///|
/// Cross product.
pub fn Vector::cross(self : Vector, other : Vector) -> Vector {
  {
    x: self.y * other.z - self.z * other.y,
    y: self.z * other.x - self.x * other.z,
    z: self.x * other.y - self.y * other.x,
  }
}

///|
/// Euclidean distance between two vectors.
pub fn Vector::distance(self : Vector, other : Vector) -> Double {
  self.sub(other).norm()
}

///|
/// Returns the angle between `self` and `other` as an `s1.Angle`.
pub fn Vector::angle(self : Vector, other : Vector) -> @s1.Angle {
  @s1.Angle::from_radians(
    @math.atan2(self.cross(other).norm(), self.dot(other)),
  )
}

///|
/// Returns a unit vector orthogonal to `self` satisfying ortho(-v) == -ortho(v).
pub fn Vector::ortho(self : Vector) -> Vector {
  let ov = match self.largest_component() {
    XAxis => Vector::new(0.0, 0.0, 1.0)
    YAxis => Vector::new(1.0, 0.0, 0.0)
    ZAxis => Vector::new(0.0, 1.0, 0.0)
  }
  self.cross(ov).normalize()
}

///|
/// Returns the axis with the largest absolute component.
pub fn Vector::largest_component(self : Vector) -> Axis {
  let t = self.abs()
  if t.x > t.y {
    if t.x > t.z {
      XAxis
    } else {
      ZAxis
    }
  } else if t.y > t.z {
    YAxis
  } else {
    ZAxis
  }
}

///|
/// Returns the axis with the smallest absolute component.
pub fn Vector::smallest_component(self : Vector) -> Axis {
  let t = self.abs()
  if t.x < t.y {
    if t.x < t.z {
      XAxis
    } else {
      ZAxis
    }
  } else if t.y < t.z {
    YAxis
  } else {
    ZAxis
  }
}

///|
/// Lexicographic comparison returning -1, 0, or 1.
pub fn Vector::cmp(self : Vector, other : Vector) -> Int32 {
  if self.x < other.x {
    return -1
  }
  if self.x > other.x {
    return 1
  }
  if self.y < other.y {
    return -1
  }
  if self.y > other.y {
    return 1
  }
  if self.z < other.z {
    return -1
  }
  if self.z > other.z {
    return 1
  }
  0
}

///|
pub impl Add for Vector with fn add(self, other) {
  Vector::add(self, other)
}

///|
pub impl Sub for Vector with fn sub(self, other) {
  Vector::sub(self, other)
}

///|
pub impl Neg for Vector with fn neg(self) {
  Vector::new(-self.x, -self.y, -self.z)
}

///|
pub impl Compare for Vector with fn compare(self, other) {
  self.cmp(other)
}

///|
pub impl Show for Vector with fn output(self, logger) {
  logger.write_string("(\{self.x}, \{self.y}, \{self.z})")
}
