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
// Ported and adapted from github.com/golang/geo/s2/metric.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// Level-dependent size metric (1D length or 2D area) for S2 cells under the
/// quadratic projection.
#derive(Eq, Debug)
pub(all) struct Metric {
  dim : Int32
  deriv : Double
}

///|
pub let min_angle_span_metric : Metric = { dim: 1, deriv: 4.0 / 3.0, }

///|
pub let avg_angle_span_metric : Metric = { dim: 1, deriv: @math.PI / 2.0, }

///|
pub let max_angle_span_metric : Metric = {
  dim: 1,
  deriv: 1.704897179199218452,
}

///|
pub let min_width_metric : Metric = { dim: 1, deriv: 2.0 * SQRT2 / 3.0, }

///|
pub let avg_width_metric : Metric = { dim: 1, deriv: 1.434523672886099389, }

///|
pub let max_width_metric : Metric = { dim: 1, deriv: 1.704897179199218452, }

///|
pub let min_edge_metric : Metric = { dim: 1, deriv: 2.0 * SQRT2 / 3.0, }

///|
pub let avg_edge_metric : Metric = { dim: 1, deriv: 1.459213746386106062, }

///|
pub let max_edge_metric : Metric = { dim: 1, deriv: 1.704897179199218452, }

///|
pub let min_area_metric : Metric = { dim: 2, deriv: 8.0 * SQRT2 / 9.0, }

///|
pub let avg_area_metric : Metric = { dim: 2, deriv: 4.0 * @math.PI / 6.0, }

///|
pub let max_area_metric : Metric = { dim: 2, deriv: 2.635799256963161491, }

///|
pub let min_diag_metric : Metric = { dim: 1, deriv: 8.0 * SQRT2 / 9.0, }

///|
pub let avg_diag_metric : Metric = { dim: 1, deriv: 2.060422738998471683, }

///|
pub let max_diag_metric : Metric = { dim: 1, deriv: 2.438654594434021032, }

///|
/// Maximum edge aspect ratio across all S2 cells.
pub const MAX_EDGE_ASPECT : Double = 1.442615274452682920

///|
/// Maximum diagonal aspect ratio across all S2 cells (sqrt(3)).
pub const MAX_DIAG_ASPECT : Double = SQRT3

///|
/// Returns the metric value at `level` (0..30).
pub fn Metric::value(self : Metric, level : Int32) -> Double {
  @math.scalbn(self.deriv, -self.dim * level)
}

///|
/// Minimum level such that `self.value(level) <= val` (clamped to [0, 30]).
pub fn Metric::min_level(self : Metric, val : Double) -> Int32 {
  if val <= 0.0 {
    return MAX_LEVEL
  }
  let shift = self.dim - 1
  let lvl = -(ilogb_pos(val / self.deriv) >> shift)
  clamp_int(lvl, 0, MAX_LEVEL)
}

///|
/// Maximum level such that `self.value(level) >= val` (clamped to [0, 30]).
pub fn Metric::max_level(self : Metric, val : Double) -> Int32 {
  if val <= 0.0 {
    return MAX_LEVEL
  }
  let shift = self.dim - 1
  let lvl = ilogb_pos(self.deriv / val) >> shift
  clamp_int(lvl, 0, MAX_LEVEL)
}

///|
/// Level whose metric value is closest to `val`.
pub fn Metric::closest_level(self : Metric, val : Double) -> Int32 {
  let x = if self.dim == 2 { 2.0 } else { SQRT2 }
  self.min_level(x * val)
}
