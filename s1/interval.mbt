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
// Ported and adapted from github.com/golang/geo/s1/interval.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// Closed interval on the unit circle S^1 with endpoints in [-pi, pi].
/// Full interval is [-pi, pi], empty interval is [pi, -pi].
/// When `lo > hi` (and not empty), the interval wraps across +-pi.
#derive(Eq, Debug)
pub(all) struct Interval {
  lo : Double
  hi : Double
}

///|
/// Constructs a circular interval from endpoints in [-pi, pi], normalizing -pi to pi
/// unless representing the full interval [-pi, pi] or empty interval [pi, -pi].
pub fn Interval::from_endpoints(lo : Double, hi : Double) -> Interval {
  let norm_lo = if lo == -@math.PI && hi != @math.PI { @math.PI } else { lo }
  let norm_hi = if hi == -@math.PI && lo != @math.PI { @math.PI } else { hi }
  { lo: norm_lo, hi: norm_hi, }
}

///|
/// Computes positive angular distance from `a` to `b` in [0, 2*pi].
fn positive_distance(a : Double, b : Double) -> Double {
  let d = b - a
  if d >= 0.0 {
    return d
  }
  b + @math.PI - (a - @math.PI)
}

///|
/// Returns the minimal circular interval containing points `a` and `b` in [-pi, pi].
pub fn Interval::from_point_pair(a : Double, b : Double) -> Interval {
  let na = if a == -@math.PI { @math.PI } else { a }
  let nb = if b == -@math.PI { @math.PI } else { b }
  if positive_distance(na, nb) <= @math.PI {
    { lo: na, hi: nb, }
  } else {
    { lo: nb, hi: na, }
  }
}

///|
/// Returns the canonical empty S1 interval [pi, -pi].
pub fn Interval::empty() -> Interval {
  { lo: @math.PI, hi: -@math.PI, }
}

///|
/// Returns the canonical full S1 interval [-pi, pi].
pub fn Interval::full() -> Interval {
  { lo: -@math.PI, hi: @math.PI, }
}

///|
/// Reports whether the interval satisfies S1 invariants.
pub fn Interval::is_valid(self : Interval) -> Bool {
  self.lo.abs() <= @math.PI &&
  self.hi.abs() <= @math.PI &&
  !(self.lo == -@math.PI && self.hi != @math.PI) &&
  !(self.hi == -@math.PI && self.lo != @math.PI)
}

///|
/// Reports whether the interval covers the entire circle [-pi, pi].
pub fn Interval::is_full(self : Interval) -> Bool {
  self.lo == -@math.PI && self.hi == @math.PI
}

///|
/// Reports whether the interval is empty [pi, -pi].
pub fn Interval::is_empty(self : Interval) -> Bool {
  self.lo == @math.PI && self.hi == -@math.PI
}

///|
/// Reports whether the interval wraps across +-pi (`lo > hi`).
pub fn Interval::is_inverted(self : Interval) -> Bool {
  self.lo > self.hi
}

///|
/// Returns the interval with endpoints swapped.
pub fn Interval::invert(self : Interval) -> Interval {
  { lo: self.hi, hi: self.lo, }
}

///|
/// Returns the midpoint of the circular interval (undefined for full/empty).
pub fn Interval::center(self : Interval) -> Double {
  let c = 0.5 * (self.lo + self.hi)
  if !self.is_inverted() {
    return c
  }
  if c <= 0.0 {
    c + @math.PI
  } else {
    c - @math.PI
  }
}

///|
/// Returns the length of the interval in radians (negative for empty intervals).
pub fn Interval::length(self : Interval) -> Double {
  let l = self.hi - self.lo
  if l >= 0.0 {
    return l
  }
  let wrapped = l + 2.0 * @math.PI
  if wrapped > 0.0 {
    wrapped
  } else {
    -1.0
  }
}

///|
fn Interval::fast_contains(self : Interval, p : Double) -> Bool {
  if self.is_inverted() {
    return (p >= self.lo || p <= self.hi) && !self.is_empty()
  }
  p >= self.lo && p <= self.hi
}

///|
/// Reports whether the interval contains point `p` in [-pi, pi].
pub fn Interval::contains(self : Interval, p : Double) -> Bool {
  let np = if p == -@math.PI { @math.PI } else { p }
  self.fast_contains(np)
}

///|
/// Reports whether `self` contains `other`.
pub fn Interval::contains_interval(self : Interval, other : Interval) -> Bool {
  if self.is_inverted() {
    if other.is_inverted() {
      return other.lo >= self.lo && other.hi <= self.hi
    }
    return (other.lo >= self.lo || other.hi <= self.hi) && !self.is_empty()
  }
  if other.is_inverted() {
    return self.is_full() || other.is_empty()
  }
  other.lo >= self.lo && other.hi <= self.hi
}

///|
/// Reports whether the open interior contains `p` in [-pi, pi].
pub fn Interval::interior_contains(self : Interval, p : Double) -> Bool {
  let np = if p == -@math.PI { @math.PI } else { p }
  if self.is_inverted() {
    return np > self.lo || np < self.hi
  }
  (np > self.lo && np < self.hi) || self.is_full()
}

///|
/// Reports whether the open interior contains `other`.
pub fn Interval::interior_contains_interval(
  self : Interval,
  other : Interval,
) -> Bool {
  if self.is_inverted() {
    if other.is_inverted() {
      return (other.lo > self.lo && other.hi < self.hi) || other.is_empty()
    }
    return other.lo > self.lo || other.hi < self.hi
  }
  if other.is_inverted() {
    return self.is_full() || other.is_empty()
  }
  (other.lo > self.lo && other.hi < self.hi) || self.is_full()
}

///|
/// Reports whether `self` and `other` share at least one point.
pub fn Interval::intersects(self : Interval, other : Interval) -> Bool {
  if self.is_empty() || other.is_empty() {
    return false
  }
  if self.is_inverted() {
    return other.is_inverted() || other.lo <= self.hi || other.hi >= self.lo
  }
  if other.is_inverted() {
    return other.lo <= self.hi || other.hi >= self.lo
  }
  other.lo <= self.hi && other.hi >= self.lo
}

///|
/// Reports whether the interior of `self` intersects `other`.
pub fn Interval::interior_intersects(self : Interval, other : Interval) -> Bool {
  if self.is_empty() || other.is_empty() || self.lo == self.hi {
    return false
  }
  if self.is_inverted() {
    return other.is_inverted() || other.lo < self.hi || other.hi > self.lo
  }
  if other.is_inverted() {
    return other.lo < self.hi || other.hi > self.lo
  }
  (other.lo < self.hi && other.hi > self.lo) || self.is_full()
}

///|
/// Returns the smallest circular interval containing both `self` and `other`.
pub fn Interval::union(self : Interval, other : Interval) -> Interval {
  if other.is_empty() {
    return self
  }
  if self.fast_contains(other.lo) {
    if self.fast_contains(other.hi) {
      if self.contains_interval(other) {
        return self
      }
      return Interval::full()
    }
    return { lo: self.lo, hi: other.hi, }
  }
  if self.fast_contains(other.hi) {
    return { lo: other.lo, hi: self.hi, }
  }
  if self.is_empty() || other.fast_contains(self.lo) {
    return other
  }
  if positive_distance(other.hi, self.lo) < positive_distance(self.hi, other.lo) {
    { lo: other.lo, hi: self.hi, }
  } else {
    { lo: self.lo, hi: other.hi, }
  }
}

///|
/// Returns the smallest circular interval containing the intersection of `self` and `other`.
pub fn Interval::intersection(self : Interval, other : Interval) -> Interval {
  if other.is_empty() {
    return Interval::empty()
  }
  if self.fast_contains(other.lo) {
    if self.fast_contains(other.hi) {
      if other.length() < self.length() {
        return other
      }
      return self
    }
    return { lo: other.lo, hi: self.hi, }
  }
  if self.fast_contains(other.hi) {
    return { lo: self.lo, hi: other.hi, }
  }
  if other.fast_contains(self.lo) {
    return self
  }
  Interval::empty()
}

///|
/// Expands the interval minimally to contain `p` in [-pi, pi].
pub fn Interval::add_point(self : Interval, p : Double) -> Interval {
  if p.abs() > @math.PI {
    return self
  }
  let np = if p == -@math.PI { @math.PI } else { p }
  if self.fast_contains(np) {
    return self
  }
  if self.is_empty() {
    return { lo: np, hi: np, }
  }
  if positive_distance(np, self.lo) < positive_distance(self.hi, np) {
    { lo: np, hi: self.hi, }
  } else {
    { lo: self.lo, hi: np, }
  }
}

///|
/// Expands the interval on both sides by `margin` (negative shrinks).
pub fn Interval::expanded(self : Interval, margin : Double) -> Interval {
  if margin >= 0.0 {
    if self.is_empty() {
      return self
    }
    if self.length() + 2.0 * margin + 2.0 * MACHINE_EPSILON64 >= 2.0 * @math.PI {
      return Interval::full()
    }
  } else {
    if self.is_full() {
      return self
    }
    if self.length() + 2.0 * margin - 2.0 * MACHINE_EPSILON64 <= 0.0 {
      return Interval::empty()
    }
  }
  let res = Interval::from_endpoints(
    ieee_remainder(self.lo - margin, 2.0 * @math.PI),
    ieee_remainder(self.hi + margin, 2.0 * @math.PI),
  )
  if res.lo <= -@math.PI {
    { lo: @math.PI, hi: res.hi, }
  } else {
    res
  }
}

///|
/// Reports whether two circular intervals are equal within `EPSILON`.
pub fn Interval::approx_equal(
  self : Interval,
  other : Interval,
  max_error~ : Double = EPSILON,
) -> Bool {
  if self.is_empty() {
    return other.length() <= 2.0 * max_error
  }
  if other.is_empty() {
    return self.length() <= 2.0 * max_error
  }
  if self.is_full() {
    return other.length() >= 2.0 * (@math.PI - max_error)
  }
  if other.is_full() {
    return self.length() >= 2.0 * (@math.PI - max_error)
  }
  ieee_remainder(other.lo - self.lo, 2.0 * @math.PI).abs() <= max_error &&
  ieee_remainder(other.hi - self.hi, 2.0 * @math.PI).abs() <= max_error &&
  (self.length() - other.length()).abs() <= 2.0 * max_error
}

///|
/// Returns the complement of the interior of `self`.
pub fn Interval::complement(self : Interval) -> Interval {
  if self.lo == self.hi {
    return Interval::full()
  }
  { lo: self.hi, hi: self.lo, }
}

///|
/// Returns the midpoint of the complement of `self`.
pub fn Interval::complement_center(self : Interval) -> Double {
  if self.lo != self.hi {
    return self.complement().center()
  }
  if self.hi <= 0.0 {
    self.hi + @math.PI
  } else {
    self.hi - @math.PI
  }
}

///|
/// Returns the directed Hausdorff distance h(self, y) on S^1.
pub fn Interval::directed_hausdorff_distance(
  self : Interval,
  y : Interval,
) -> Angle {
  if y.contains_interval(self) {
    return Angle(0.0)
  }
  if y.is_empty() {
    return Angle(@math.PI)
  }
  let y_comp_center = y.complement_center()
  if self.contains(y_comp_center) {
    return Angle(positive_distance(y.hi, y_comp_center))
  }
  let hi_hi = if Interval::from_endpoints(y.hi, y_comp_center).contains(self.hi) {
    positive_distance(y.hi, self.hi)
  } else {
    0.0
  }
  let lo_lo = if Interval::from_endpoints(y_comp_center, y.lo).contains(self.lo) {
    positive_distance(self.lo, y.lo)
  } else {
    0.0
  }
  Angle(hi_hi.max(lo_lo))
}

///|
/// Projects `p` onto the closest point in a non-empty circular interval.
pub fn Interval::project(self : Interval, p : Double) -> Double {
  let np = if p == -@math.PI { @math.PI } else { p }
  if self.fast_contains(np) {
    return np
  }
  let dlo = positive_distance(np, self.lo)
  let dhi = positive_distance(self.hi, np)
  if dlo < dhi {
    self.lo
  } else {
    self.hi
  }
}

///|
pub impl Show for Interval with fn output(self, logger) {
  logger.write_string("[\{self.lo}, \{self.hi}]")
}
