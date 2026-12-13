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
// Ported and adapted from github.com/golang/geo/s1/chordangle.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
const MAX_LENGTH2 : Double = 4.0

///|
/// Represents an angle in [0, pi] by the squared length of the chord on the
/// unit sphere: length2 = 4 * sin^2(angle / 2).
#derive(Eq, Compare, Debug)
pub(all) struct ChordAngle(Double)

///|
/// Chord angle strictly smaller than zero.
pub fn ChordAngle::negative() -> ChordAngle {
  ChordAngle(-1.0)
}

///|
/// Zero chord angle (0 degrees).
pub fn ChordAngle::zero() -> ChordAngle {
  ChordAngle(0.0)
}

///|
/// Right chord angle (90 degrees, squared chord length = 2).
pub fn ChordAngle::right() -> ChordAngle {
  ChordAngle(2.0)
}

///|
/// Straight chord angle (180 degrees, squared chord length = 4).
pub fn ChordAngle::straight() -> ChordAngle {
  ChordAngle(4.0)
}

///|
/// Infinite chord angle larger than any finite chord angle.
pub fn ChordAngle::inf() -> ChordAngle {
  ChordAngle(@double.infinity)
}

///|
/// Converts an `Angle` into a `ChordAngle`.
pub fn ChordAngle::from_angle(a : Angle) -> ChordAngle {
  if a.0 < 0.0 {
    return ChordAngle::negative()
  }
  if a.is_inf() {
    return ChordAngle::inf()
  }
  let l = 2.0 * @math.sin(0.5 * @math.PI.min(a.radians()))
  ChordAngle(l * l)
}

///|
/// Constructs a `ChordAngle` from a squared chord length (clamped to 4.0).
pub fn ChordAngle::from_squared_length(length2 : Double) -> ChordAngle {
  if length2 > MAX_LENGTH2 {
    return ChordAngle::straight()
  }
  ChordAngle(length2)
}

///|
/// Returns the underlying squared chord length.
pub fn ChordAngle::length2(self : ChordAngle) -> Double {
  self.0
}

///|
/// Reports whether this chord angle is infinite.
pub fn ChordAngle::is_infinity(self : ChordAngle) -> Bool {
  self.0.is_pos_inf()
}

///|
/// Reports whether this chord angle is special (negative or infinite).
pub fn ChordAngle::is_special(self : ChordAngle) -> Bool {
  self.0 < 0.0 || self.is_infinity()
}

///|
/// Reports whether this chord angle is valid.
pub fn ChordAngle::is_valid(self : ChordAngle) -> Bool {
  (self.0 >= 0.0 && self.0 <= MAX_LENGTH2) || self.is_special()
}

///|
/// Adjusts this chord angle by error bound `e`, clamping non-special values to [0, 4].
pub fn ChordAngle::expanded(self : ChordAngle, e : Double) -> ChordAngle {
  if self.is_special() {
    return self
  }
  ChordAngle(0.0.max(MAX_LENGTH2.min(self.0 + e)))
}

///|
/// Converts this `ChordAngle` to an `Angle`.
pub fn ChordAngle::angle(self : ChordAngle) -> Angle {
  if self.0 < 0.0 {
    return Angle(-1.0)
  }
  if self.is_infinity() {
    return Angle::inf()
  }
  Angle(2.0 * @math.asin(0.5 * self.0.sqrt()))
}

///|
/// Returns the smallest representable `ChordAngle` strictly greater than `self`.
pub fn ChordAngle::successor(self : ChordAngle) -> ChordAngle {
  if self.0 >= MAX_LENGTH2 {
    return ChordAngle::inf()
  }
  if self.0 < 0.0 {
    return ChordAngle::zero()
  }
  ChordAngle(nextafter(self.0, 10.0))
}

///|
/// Returns the largest representable `ChordAngle` strictly less than `self`.
pub fn ChordAngle::predecessor(self : ChordAngle) -> ChordAngle {
  if self.0 <= 0.0 {
    return ChordAngle::negative()
  }
  if self.0 > MAX_LENGTH2 {
    return ChordAngle::straight()
  }
  ChordAngle(nextafter(self.0, -10.0))
}

///|
/// Maximum error for a `ChordAngle` constructed from two unit points.
pub fn ChordAngle::max_point_error(self : ChordAngle) -> Double {
  4.5 * MACHINE_EPSILON64 * self.0 +
  16.0 * MACHINE_EPSILON64 * MACHINE_EPSILON64
}

///|
/// Maximum error for a `ChordAngle` constructed from an `Angle`.
pub fn ChordAngle::max_angle_error(self : ChordAngle) -> Double {
  MACHINE_EPSILON64 * self.0
}

///|
/// Adds two non-special chord angles (clamped at 180 degrees).
pub fn ChordAngle::add_chord(
  self : ChordAngle,
  other : ChordAngle,
) -> ChordAngle {
  if other.0 == 0.0 {
    return self
  }
  if self.0 + other.0 >= MAX_LENGTH2 {
    return ChordAngle::straight()
  }
  let x = self.0 * (1.0 - 0.25 * other.0)
  let y = other.0 * (1.0 - 0.25 * self.0)
  ChordAngle(MAX_LENGTH2.min(x + y + 2.0 * (x * y).sqrt()))
}

///|
/// Subtracts `other` from `self` for non-special chord angles (clamped at 0).
pub fn ChordAngle::sub_chord(
  self : ChordAngle,
  other : ChordAngle,
) -> ChordAngle {
  if other.0 == 0.0 {
    return self
  }
  if self.0 <= other.0 {
    return ChordAngle::zero()
  }
  let x = self.0 * (1.0 - 0.25 * other.0)
  let y = other.0 * (1.0 - 0.25 * self.0)
  ChordAngle(0.0.max(x + y - 2.0 * (x * y).sqrt()))
}

///|
/// Returns sin^2(angle).
pub fn ChordAngle::sin2(self : ChordAngle) -> Double {
  self.0 * (1.0 - 0.25 * self.0)
}

///|
/// Returns sin(angle).
pub fn ChordAngle::sin(self : ChordAngle) -> Double {
  self.sin2().sqrt()
}

///|
/// Returns cos(angle).
pub fn ChordAngle::cos(self : ChordAngle) -> Double {
  1.0 - 0.5 * self.0
}

///|
/// Returns tan(angle).
pub fn ChordAngle::tan(self : ChordAngle) -> Double {
  self.sin() / self.cos()
}

///|
/// Returns the smaller of two chord angles.
pub fn ChordAngle::min(self : ChordAngle, other : ChordAngle) -> ChordAngle {
  if self.0 < other.0 {
    self
  } else {
    other
  }
}

///|
/// Returns the larger of two chord angles.
pub fn ChordAngle::max(self : ChordAngle, other : ChordAngle) -> ChordAngle {
  if self.0 > other.0 {
    self
  } else {
    other
  }
}

///|
pub impl Add for ChordAngle with fn add(self, other) {
  self.add_chord(other)
}

///|
pub impl Sub for ChordAngle with fn sub(self, other) {
  self.sub_chord(other)
}

///|
pub impl Show for ChordAngle with fn output(self, logger) {
  logger.write_string("ChordAngle(\{self.0})")
}
