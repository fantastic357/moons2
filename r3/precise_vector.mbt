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
// Ported and adapted from github.com/golang/geo/r3/precisevector.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).
// Uses exact dyadic rationals `mantissa * 2^exp` backed by `@bigint.BigInt`
// for zero-rounding IEEE-754 arbitrary-precision geometric predicates.

///|
/// Exact dyadic rational number representing `mant * 2^exp`.
#derive(Eq, Debug)
pub struct Dyadic {
  mant : @bigint.BigInt
  exp : Int32
}

///|
/// Zero dyadic value.
pub fn Dyadic::zero() -> Dyadic {
  { mant: @bigint.BigInt::from_int(0), exp: 0, }
}

///|
/// Exact conversion from any finite IEEE-754 `Double` to a dyadic rational.
pub fn Dyadic::from_double(x : Double) -> Dyadic {
  if x == 0.0 || x.is_nan() || x.is_inf() {
    return Dyadic::zero()
  }
  let bits = x.reinterpret_as_uint64()
  let neg = bits >> 63 != 0UL
  let raw_exp = ((bits >> 52) & 0x7FFUL).to_int()
  let frac = bits & 0x000F_FFFF_FFFF_FFFFUL
  let (u_mant, exp) = if raw_exp == 0 {
    (frac, -1074)
  } else {
    (frac | (1UL << 52), raw_exp - 1075)
  }
  let m = @bigint.BigInt::from_uint64(u_mant)
  let signed = if neg { -m } else { m }
  { mant: signed, exp, }
}

///|
/// Reports whether this dyadic value is identically zero.
pub fn Dyadic::is_zero(self : Dyadic) -> Bool {
  self.mant.is_zero()
}

///|
/// Returns -1, 0, or 1 according to the exact sign of `self`.
pub fn Dyadic::sign(self : Dyadic) -> Int32 {
  let zero = @bigint.BigInt::from_int(0)
  self.mant.compare(zero)
}

///|
/// Exact negation.
pub fn Dyadic::neg(self : Dyadic) -> Dyadic {
  { mant: -self.mant, exp: self.exp, }
}

///|
/// Exact dyadic addition.
pub fn Dyadic::add(self : Dyadic, other : Dyadic) -> Dyadic {
  if self.is_zero() {
    return other
  }
  if other.is_zero() {
    return self
  }
  if self.exp == other.exp {
    let s = self.mant + other.mant
    if s.is_zero() {
      Dyadic::zero()
    } else {
      { mant: s, exp: self.exp, }
    }
  } else if self.exp > other.exp {
    let shift = self.exp - other.exp
    let s = (self.mant << shift) + other.mant
    if s.is_zero() {
      Dyadic::zero()
    } else {
      { mant: s, exp: other.exp, }
    }
  } else {
    let shift = other.exp - self.exp
    let s = self.mant + (other.mant << shift)
    if s.is_zero() {
      Dyadic::zero()
    } else {
      { mant: s, exp: self.exp, }
    }
  }
}

///|
/// Exact dyadic subtraction.
pub fn Dyadic::sub(self : Dyadic, other : Dyadic) -> Dyadic {
  self.add(other.neg())
}

///|
/// Exact dyadic multiplication.
pub fn Dyadic::mul(self : Dyadic, other : Dyadic) -> Dyadic {
  if self.is_zero() || other.is_zero() {
    return Dyadic::zero()
  }
  { mant: self.mant * other.mant, exp: self.exp + other.exp, }
}

///|
/// Exact dyadic comparison returning -1, 0, or 1.
pub fn Dyadic::cmp(self : Dyadic, other : Dyadic) -> Int32 {
  self.sub(other).sign()
}

///|
/// Approximate conversion back to `Double` (used for recovering largest/normalized direction).
pub fn Dyadic::to_double(self : Dyadic) -> Double {
  if self.is_zero() {
    return 0.0
  }
  let neg = self.sign() < 0
  let mag = self.mant.abs()
  let bl = mag.bit_length()
  // Extract top 53 bits to prevent Double overflow on huge BigInts.
  let (top_bits, extra_exp) = if bl > 53 {
    let shift = bl - 53
    (mag >> shift, shift)
  } else {
    (mag, 0)
  }
  let scaled = @math.scalbn(top_bits.to_double(), self.exp + extra_exp)
  if neg {
    -scaled
  } else {
    scaled
  }
}

///|
/// Exact arbitrary-precision 3D vector backed by exact dyadic rationals.
/// Used by S2's `expensive_sign` predicate when floating-point triage is indeterminate.
#derive(Eq, Debug)
pub struct PreciseVector {
  x : Dyadic
  y : Dyadic
  z : Dyadic
}

///|
/// Converts a floating-point `Vector` into an exact `PreciseVector`.
pub fn PreciseVector::from_vector(v : Vector) -> PreciseVector {
  {
    x: Dyadic::from_double(v.x),
    y: Dyadic::from_double(v.y),
    z: Dyadic::from_double(v.z),
  }
}

///|
/// Exact vector addition.
pub fn PreciseVector::add(
  self : PreciseVector,
  other : PreciseVector,
) -> PreciseVector {
  { x: self.x.add(other.x), y: self.y.add(other.y), z: self.z.add(other.z), }
}

///|
/// Exact vector subtraction.
pub fn PreciseVector::sub(
  self : PreciseVector,
  other : PreciseVector,
) -> PreciseVector {
  { x: self.x.sub(other.x), y: self.y.sub(other.y), z: self.z.sub(other.z), }
}

///|
/// Exact dot product.
pub fn PreciseVector::dot(
  self : PreciseVector,
  other : PreciseVector,
) -> Dyadic {
  self.x.mul(other.x).add(self.y.mul(other.y)).add(self.z.mul(other.z))
}

///|
/// Exact cross product.
pub fn PreciseVector::cross(
  self : PreciseVector,
  other : PreciseVector,
) -> PreciseVector {
  {
    x: self.y.mul(other.z).sub(self.z.mul(other.y)),
    y: self.z.mul(other.x).sub(self.x.mul(other.z)),
    z: self.x.mul(other.y).sub(self.y.mul(other.x)),
  }
}

///|
/// Exact squared norm.
pub fn PreciseVector::norm2(self : PreciseVector) -> Dyadic {
  self.dot(self)
}

///|
/// Reports whether all three components are identically zero.
pub fn PreciseVector::is_zero(self : PreciseVector) -> Bool {
  self.x.is_zero() && self.y.is_zero() && self.z.is_zero()
}

///|
/// Converts this `PreciseVector` into a floating-point `Vector` scaled to avoid
/// underflow/overflow when the exact vector has extreme exponent magnitude.
pub fn PreciseVector::to_vector(self : PreciseVector) -> Vector {
  if self.is_zero() {
    return Vector::zero()
  }
  Vector::new(self.x.to_double(), self.y.to_double(), self.z.to_double())
}
