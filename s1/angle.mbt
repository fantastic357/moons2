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
// Ported and adapted from github.com/golang/geo/s1/angle.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// Default comparison tolerance matching upstream golang/geo s1.
pub const EPSILON : Double = 1.0e-15

///|
/// IEEE-754 binary64 machine epsilon (2^-52).
pub const MACHINE_EPSILON64 : Double = 2.220446049250313080847263336181640625e-16

///|
/// One radian in radians.
pub const RADIAN : Double = 1.0

///|
/// One degree in radians (pi / 180).
pub const DEGREE : Double = @math.PI / 180.0

///|
/// 1e-5 degree in radians.
pub const E5 : Double = 1.0e-5 * DEGREE

///|
/// 1e-6 degree in radians.
pub const E6 : Double = 1.0e-6 * DEGREE

///|
/// 1e-7 degree in radians.
pub const E7 : Double = 1.0e-7 * DEGREE

///|
/// IEEE-754 remainder(x, y): returns x - n*y where n is the nearest integer
/// to x/y (ties to even), matching Go's `math.Remainder`.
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
/// Returns the next representable IEEE-754 binary64 value after `x` toward `y`.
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
      return 0x8000000000000001UL.reinterpret_as_double()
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
fn round_to_int(val : Double) -> Int32 {
  if val < 0.0 {
    (val - 0.5).to_int()
  } else {
    (val + 0.5).to_int()
  }
}

///|
/// Represents a 1D angle stored internally in radians.
#derive(Eq, Compare, Debug)
pub(all) struct Angle(Double)

///|
/// Constructs an Angle from radians.
pub fn Angle::from_radians(rad : Double) -> Angle {
  Angle(rad)
}

///|
/// Constructs an Angle from degrees.
pub fn Angle::from_degrees(deg : Double) -> Angle {
  Angle(deg * DEGREE)
}

///|
/// Constructs an Angle from hundred-thousandths of a degree (E5).
pub fn Angle::from_e5(e5 : Int32) -> Angle {
  Angle(e5.to_double() * E5)
}

///|
/// Constructs an Angle from millionths of a degree (E6).
pub fn Angle::from_e6(e6 : Int32) -> Angle {
  Angle(e6.to_double() * E6)
}

///|
/// Constructs an Angle from ten-millionths of a degree (E7).
pub fn Angle::from_e7(e7 : Int32) -> Angle {
  Angle(e7.to_double() * E7)
}

///|
/// Returns an infinite angle larger than any finite angle.
pub fn Angle::inf() -> Angle {
  Angle(@double.infinity)
}

///|
/// Returns the angle in radians.
pub fn Angle::radians(self : Angle) -> Double {
  self.0
}

///|
/// Returns the angle in degrees.
pub fn Angle::degrees(self : Angle) -> Double {
  self.0 / DEGREE
}

///|
/// Reports whether this angle is infinite.
pub fn Angle::is_inf(self : Angle) -> Bool {
  self.0.is_inf()
}

///|
/// Returns the angle in hundred-thousandths of degrees.
pub fn Angle::e5(self : Angle) -> Int32 {
  round_to_int(self.degrees() * 1.0e5)
}

///|
/// Returns the angle in millionths of degrees.
pub fn Angle::e6(self : Angle) -> Int32 {
  round_to_int(self.degrees() * 1.0e6)
}

///|
/// Returns the angle in ten-millionths of degrees.
pub fn Angle::e7(self : Angle) -> Int32 {
  round_to_int(self.degrees() * 1.0e7)
}

///|
/// Returns the absolute value of the angle.
pub fn Angle::abs(self : Angle) -> Angle {
  Angle(self.0.abs())
}

///|
/// Returns an equivalent angle normalized to (-pi, pi].
pub fn Angle::normalized(self : Angle) -> Angle {
  let mut rad = ieee_remainder(self.0, 2.0 * @math.PI)
  if rad <= -@math.PI {
    rad = @math.PI
  }
  Angle(rad)
}

///|
/// Reports whether two angles are equal within `EPSILON` radians.
pub fn Angle::approx_equal(
  self : Angle,
  other : Angle,
  max_error~ : Double = EPSILON,
) -> Bool {
  (self.0 - other.0).abs() <= max_error
}

///|
pub impl Add for Angle with fn add(self, other) {
  Angle(self.0 + other.0)
}

///|
pub impl Sub for Angle with fn sub(self, other) {
  Angle(self.0 - other.0)
}

///|
pub impl Neg for Angle with fn neg(self) {
  Angle(-self.0)
}

///|
pub impl Show for Angle with fn output(self, logger) {
  logger.write_string("\{self.degrees()} deg")
}
