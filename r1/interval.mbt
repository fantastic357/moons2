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
// Ported and adapted from github.com/golang/geo/r1/interval.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// Default comparison tolerance matching upstream golang/geo r1.
pub const EPSILON : Double = 1.0e-15

///|
/// IEEE-754 binary64 machine epsilon (2^-52).
pub const MACHINE_EPSILON64 : Double = 2.220446049250313080847263336181640625e-16

///|
/// Closed interval [lo, hi] on the real line.
/// If `lo > hi`, the interval is empty.
#derive(Eq, Debug)
pub(all) struct Interval {
  lo : Double
  hi : Double
}

///|
/// Constructs a closed interval [lo, hi].
pub fn Interval::new(lo : Double, hi : Double) -> Interval {
  { lo, hi, }
}

///|
/// Returns the canonical empty interval [1, 0].
pub fn Interval::empty() -> Interval {
  { lo: 1.0, hi: 0.0, }
}

///|
/// Returns a zero-length interval containing the single point `p`.
pub fn Interval::from_point(p : Double) -> Interval {
  { lo: p, hi: p, }
}

///|
/// Returns the minimal closed interval containing points `a` and `b`.
pub fn Interval::from_point_pair(a : Double, b : Double) -> Interval {
  if a <= b {
    { lo: a, hi: b, }
  } else {
    { lo: b, hi: a, }
  }
}

///|
/// Reports whether the interval is empty.
pub fn Interval::is_empty(self : Interval) -> Bool {
  self.lo > self.hi
}

///|
/// Reports whether two intervals contain the exact same set of points.
pub fn Interval::equal(self : Interval, other : Interval) -> Bool {
  (self.lo == other.lo && self.hi == other.hi) ||
  (self.is_empty() && other.is_empty())
}

///|
/// Returns the midpoint of the interval (undefined for empty intervals).
pub fn Interval::center(self : Interval) -> Double {
  0.5 * (self.lo + self.hi)
}

///|
/// Returns the length of the interval (negative for empty intervals).
pub fn Interval::length(self : Interval) -> Double {
  self.hi - self.lo
}

///|
/// Reports whether the closed interval contains `p`.
pub fn Interval::contains(self : Interval, p : Double) -> Bool {
  self.lo <= p && p <= self.hi
}

///|
/// Reports whether the closed interval contains `other`.
pub fn Interval::contains_interval(self : Interval, other : Interval) -> Bool {
  if other.is_empty() {
    return true
  }
  self.lo <= other.lo && other.hi <= self.hi
}

///|
/// Reports whether the interior of the interval strictly contains `p`.
pub fn Interval::interior_contains(self : Interval, p : Double) -> Bool {
  self.lo < p && p < self.hi
}

///|
/// Reports whether the interior of this interval strictly contains `other`.
pub fn Interval::interior_contains_interval(
  self : Interval,
  other : Interval,
) -> Bool {
  if other.is_empty() {
    return true
  }
  self.lo < other.lo && other.hi < self.hi
}

///|
/// Reports whether this interval and `other` share at least one point.
pub fn Interval::intersects(self : Interval, other : Interval) -> Bool {
  if self.lo <= other.lo {
    other.lo <= self.hi && other.lo <= other.hi
  } else {
    self.lo <= other.hi && self.lo <= self.hi
  }
}

///|
/// Reports whether the interior of this interval intersects `other` (including boundary).
pub fn Interval::interior_intersects(self : Interval, other : Interval) -> Bool {
  other.lo < self.hi &&
  self.lo < other.hi &&
  self.lo < self.hi &&
  other.lo <= other.hi
}

///|
/// Returns the intersection of `self` and `other`.
pub fn Interval::intersection(self : Interval, other : Interval) -> Interval {
  { lo: self.lo.max(other.lo), hi: self.hi.min(other.hi), }
}

///|
/// Returns the smallest interval containing `self` and `p`.
pub fn Interval::add_point(self : Interval, p : Double) -> Interval {
  if self.is_empty() {
    return { lo: p, hi: p, }
  }
  if p < self.lo {
    return { lo: p, hi: self.hi, }
  }
  if p > self.hi {
    return { lo: self.lo, hi: p, }
  }
  self
}

///|
/// Clamps `p` to the closest point inside a non-empty interval.
pub fn Interval::clamp_point(self : Interval, p : Double) -> Double {
  self.lo.max(self.hi.min(p))
}

///|
/// Returns an interval expanded on both ends by `margin` (negative shrinks).
pub fn Interval::expanded(self : Interval, margin : Double) -> Interval {
  if self.is_empty() {
    return self
  }
  { lo: self.lo - margin, hi: self.hi + margin, }
}

///|
/// Returns the smallest interval containing both `self` and `other`.
pub fn Interval::union(self : Interval, other : Interval) -> Interval {
  if self.is_empty() {
    return other
  }
  if other.is_empty() {
    return self
  }
  { lo: self.lo.min(other.lo), hi: self.hi.max(other.hi), }
}

///|
/// Reports whether `self` and `other` are equal within `EPSILON`.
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
  (other.lo - self.lo).abs() <= max_error &&
  (other.hi - self.hi).abs() <= max_error
}

///|
/// Returns the directed Hausdorff distance h(self, other).
pub fn Interval::directed_hausdorff_distance(
  self : Interval,
  other : Interval,
) -> Double {
  if self.is_empty() {
    return 0.0
  }
  if other.is_empty() {
    return @double.infinity
  }
  0.0.max((self.hi - other.hi).max(other.lo - self.lo))
}

///|
pub impl Show for Interval with fn output(self, logger) {
  logger.write_string("[\{self.lo}, \{self.hi}]")
}
