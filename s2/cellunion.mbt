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
// Ported and adapted from github.com/golang/geo/s2/cellunion.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// A collection of S2 `CellID`s representing a region on the sphere.
#derive(Eq, Debug)
pub struct CellUnion {
  mut cell_ids : Array[CellID]
}

///|
/// Constructs an empty `CellUnion`.
pub fn CellUnion::empty() -> CellUnion {
  { cell_ids: [], }
}

///|
/// Constructs a `CellUnion` from raw IDs (copies the array) and normalizes it.
pub fn CellUnion::from_ids(ids : Array[CellID]) -> CellUnion {
  let cu : CellUnion = { cell_ids: ids.copy(), }
  cu.normalize()
  cu
}

///|
/// Constructs a `CellUnion` without normalizing (preserves exact input IDs).
pub fn CellUnion::from_raw(ids : Array[CellID]) -> CellUnion {
  { cell_ids: ids.copy(), }
}

///|
/// Creates a normalized `CellUnion` covering half-open leaf range `[begin, end)`.
pub fn CellUnion::from_range(begin : CellID, end : CellID) -> CellUnion {
  let out : Array[CellID] = []
  let mut id = begin.max_tile(end)
  while id != end {
    out.push(id)
    id = id.next().max_tile(end)
  }
  { cell_ids: out, }
}

///|
/// Returns the underlying `CellID` array (copy).
pub fn CellUnion::ids(self : CellUnion) -> Array[CellID] {
  self.cell_ids.copy()
}

///|
pub fn CellUnion::length(self : CellUnion) -> Int32 {
  self.cell_ids.length()
}

///|
pub fn CellUnion::is_empty(self : CellUnion) -> Bool {
  self.cell_ids.is_empty()
}

///|
fn are_siblings(a : CellID, b : CellID, c : CellID, d : CellID) -> Bool {
  if (a.0 ^ b.0 ^ c.0) != d.0 {
    return false
  }
  let m = d.lsb() << 1
  let mask = (m + (m << 1)).lnot()
  let id_masked = d.0 & mask
  (a.0 & mask) == id_masked &&
  (b.0 & mask) == id_masked &&
  (c.0 & mask) == id_masked &&
  !d.is_face()
}

///|
/// Reports whether all IDs are valid, sorted, and non-overlapping.
pub fn CellUnion::is_valid(self : CellUnion) -> Bool {
  for i in 0..<self.cell_ids.length() {
    let cid = self.cell_ids[i]
    if !cid.is_valid() {
      return false
    }
    if i > 0 && self.cell_ids[i - 1].range_max() >= cid.range_min() {
      return false
    }
  }
  true
}

///|
/// Reports whether this `CellUnion` is valid and has no 4-sibling groups that can merge.
pub fn CellUnion::is_normalized(self : CellUnion) -> Bool {
  for i in 0..<self.cell_ids.length() {
    let cid = self.cell_ids[i]
    if !cid.is_valid() {
      return false
    }
    if i > 0 && self.cell_ids[i - 1].range_max() >= cid.range_min() {
      return false
    }
    if i >= 3 &&
      are_siblings(
        self.cell_ids[i - 3],
        self.cell_ids[i - 2],
        self.cell_ids[i - 1],
        cid,
      ) {
      return false
    }
  }
  true
}

///|
/// Sorts, deduplicates, discards contained sub-cells, and recursively merges sibling quads.
pub fn CellUnion::normalize(self : CellUnion) -> Unit {
  self.cell_ids.sort()
  let output : Array[CellID] = Array(capacity=self.cell_ids.length())
  for cid_in in self.cell_ids {
    let mut ci = cid_in
    if !output.is_empty() && output[output.length() - 1].contains(ci) {
      continue
    }
    while !output.is_empty() && ci.contains(output[output.length() - 1]) {
      let _ = output.pop()
    }
    while output.length() >= 3 &&
          are_siblings(
            output[output.length() - 3],
            output[output.length() - 2],
            output[output.length() - 1],
            ci,
          ) {
      let _ = output.pop()
      let _ = output.pop()
      let _ = output.pop()
      ci = ci.immediate_parent()
    }
    output.push(ci)
  }
  self.cell_ids = output
}

///|
/// Binary search for first index where `self.cell_ids[i] > id`.
fn CellUnion::upper_bound(self : CellUnion, id : CellID) -> Int32 {
  let mut lo = 0
  let mut hi = self.cell_ids.length()
  while lo < hi {
    let mid = lo + ((hi - lo) >> 1)
    if id < self.cell_ids[mid] {
      hi = mid
    } else {
      lo = mid + 1
    }
  }
  lo
}

///|
fn CellUnion::lower_bound(
  self : CellUnion,
  begin : Int32,
  end : Int32,
  id : CellID,
) -> Int32 {
  let mut lo = begin
  let mut hi = end
  while lo < hi {
    let mid = lo + ((hi - lo) >> 1)
    if self.cell_ids[mid] >= id {
      hi = mid
    } else {
      lo = mid + 1
    }
  }
  lo
}

///|
/// Reports whether this normalized `CellUnion` contains `id`.
pub fn CellUnion::contains_cell_id(self : CellUnion, id : CellID) -> Bool {
  let i = self.upper_bound(id)
  if i != self.cell_ids.length() && self.cell_ids[i].range_min() <= id {
    return true
  }
  i != 0 && self.cell_ids[i - 1].range_max() >= id
}

///|
/// Reports whether this normalized `CellUnion` intersects `id`.
pub fn CellUnion::intersects_cell_id(self : CellUnion, id : CellID) -> Bool {
  let i = self.upper_bound(id)
  if i != self.cell_ids.length() &&
    self.cell_ids[i].range_min() <= id.range_max() {
    return true
  }
  i != 0 && self.cell_ids[i - 1].range_max() >= id.range_min()
}

///|
pub fn CellUnion::contains_cell(self : CellUnion, c : Cell) -> Bool {
  self.contains_cell_id(c.id)
}

///|
pub fn CellUnion::intersects_cell(self : CellUnion, c : Cell) -> Bool {
  self.intersects_cell_id(c.id)
}

///|
pub fn CellUnion::contains_point(self : CellUnion, p : Point) -> Bool {
  self.contains_cell_id(CellID::from_point(p))
}

///|
pub fn CellUnion::contains(self : CellUnion, other : CellUnion) -> Bool {
  for id in other.cell_ids {
    if !self.contains_cell_id(id) {
      return false
    }
  }
  true
}

///|
pub fn CellUnion::intersects(self : CellUnion, other : CellUnion) -> Bool {
  for id in self.cell_ids {
    if other.intersects_cell_id(id) {
      return true
    }
  }
  false
}

///|
/// Normalized union of two `CellUnion`s.
pub fn CellUnion::union(self : CellUnion, other : CellUnion) -> CellUnion {
  let combined : Array[CellID] = Array(
    capacity=self.cell_ids.length() + other.cell_ids.length(),
  )
  for id in self.cell_ids {
    combined.push(id)
  }
  for id in other.cell_ids {
    combined.push(id)
  }
  CellUnion::from_ids(combined)
}

///|
/// Normalized intersection of two normalized `CellUnion`s.
pub fn CellUnion::intersection(
  self : CellUnion,
  other : CellUnion,
) -> CellUnion {
  let x = self.cell_ids
  let y = other.cell_ids
  let out : Array[CellID] = []
  let mut i = 0
  let mut j = 0
  while i < x.length() && j < y.length() {
    let i_min = x[i].range_min()
    let j_min = y[j].range_min()
    if i_min > j_min {
      if x[i] <= y[j].range_max() {
        out.push(x[i])
        i += 1
      } else {
        j = other.lower_bound(j + 1, y.length(), i_min)
        if j > 0 && x[i] <= y[j - 1].range_max() {
          j -= 1
        }
      }
    } else if j_min > i_min {
      if y[j] <= x[i].range_max() {
        out.push(y[j])
        j += 1
      } else {
        i = self.lower_bound(i + 1, x.length(), j_min)
        if i > 0 && y[j] <= x[i - 1].range_max() {
          i -= 1
        }
      }
    } else if x[i] < y[j] {
      out.push(x[i])
      i += 1
    } else {
      out.push(y[j])
      j += 1
    }
  }
  CellUnion::from_ids(out)
}

///|
/// Intersection of a normalized `CellUnion` with a single `CellID`.
pub fn CellUnion::intersection_with_cell_id(
  self : CellUnion,
  id : CellID,
) -> CellUnion {
  if self.contains_cell_id(id) {
    return CellUnion::from_ids([id])
  }
  let out : Array[CellID] = []
  let id_max = id.range_max()
  let mut i = self.lower_bound(0, self.cell_ids.length(), id.range_min())
  while i < self.cell_ids.length() && self.cell_ids[i] <= id_max {
    out.push(self.cell_ids[i])
    i += 1
  }
  CellUnion::from_ids(out)
}

///|
fn diff_internal(out : Array[CellID], xid : CellID, y : CellUnion) -> Unit {
  if y.is_empty() {
    out.push(xid)
    return
  }
  let id_min = xid.range_min()
  let id_max = xid.range_max()
  let mut lo = 0
  let mut hi = y.cell_ids.length()
  while lo < hi {
    let mid = lo + ((hi - lo) >> 1)
    if y.cell_ids[mid].range_max() >= id_min {
      hi = mid
    } else {
      lo = mid + 1
    }
  }
  let start = lo
  let mut end_lo = start
  let mut end_hi = y.cell_ids.length()
  while end_lo < end_hi {
    let mid = end_lo + ((end_hi - end_lo) >> 1)
    if y.cell_ids[mid].range_min() > id_max {
      end_hi = mid
    } else {
      end_lo = mid + 1
    }
  }
  let end = end_lo
  if start >= end {
    out.push(xid)
    return
  }
  let sub_ids : Array[CellID] = Array(capacity=end - start)
  for k in start..<end {
    sub_ids.push(y.cell_ids[k])
  }
  let sub_y = CellUnion::from_raw(sub_ids)
  if sub_y.contains_cell_id(xid) {
    return
  }
  for child in xid.children() {
    diff_internal(out, child, sub_y)
  }
}

///|
/// Set difference `self - other` for normalized `CellUnion`s.
pub fn CellUnion::difference(self : CellUnion, other : CellUnion) -> CellUnion {
  let out : Array[CellID] = []
  for xid in self.cell_ids {
    diff_internal(out, xid, other)
  }
  { cell_ids: out, }
}

///|
/// Subdivides cells finer until level >= `min_level` and `(level - min_level) % level_mod == 0`.
pub fn CellUnion::denormalize(
  self : CellUnion,
  min_level : Int32,
  level_mod : Int32,
) -> Unit {
  let denorm : Array[CellID] = []
  for id in self.cell_ids {
    let level = id.level()
    let mut new_level = level.max(min_level)
    if level_mod > 1 {
      new_level += (MAX_LEVEL - (new_level - min_level)) % level_mod
      if new_level > MAX_LEVEL {
        new_level = MAX_LEVEL
      }
    }
    if new_level == level {
      denorm.push(id)
    } else {
      let end = id.child_end_at_level(new_level)
      let mut ci = id.child_begin_at_level(new_level)
      while ci != end {
        denorm.push(ci)
        ci = ci.next()
      }
    }
  }
  self.cell_ids = denorm
}

///|
/// Expands the `CellUnion` by adding a rim of adjacent cells at `level`.
pub fn CellUnion::expand_at_level(self : CellUnion, level : Int32) -> Unit {
  let output : Array[CellID] = []
  let level_lsb = lsb_for_level(level)
  let mut i = self.cell_ids.length() - 1
  while i >= 0 {
    let mut id = self.cell_ids[i]
    if id.lsb() < level_lsb {
      id = id.parent(level)
      while i > 0 && id.contains(self.cell_ids[i - 1]) {
        i -= 1
      }
    }
    output.push(id)
    for nbr in id.all_neighbors(level) {
      output.push(nbr)
    }
    i -= 1
  }
  self.cell_ids = output
  self.normalize()
}

///|
/// Expands the `CellUnion` to cover all points within `min_radius`, limiting cell
/// level to at most `min_level + max_level_diff`.
pub fn CellUnion::expand_by_radius(
  self : CellUnion,
  min_radius : @s1.Angle,
  max_level_diff : Int32,
) -> Unit {
  let mut min_level = MAX_LEVEL
  for cid in self.cell_ids {
    let lvl = cid.level()
    if lvl < min_level {
      min_level = lvl
    }
  }
  let radius_level = min_width_metric.max_level(min_radius.radians())
  if radius_level == 0 && min_radius.radians() > min_width_metric.value(0) {
    self.expand_at_level(0)
  }
  self.expand_at_level((min_level + max_level_diff).min(radius_level))
}

///|
/// Total number of level-30 leaf cells covered by this `CellUnion`.
pub fn CellUnion::leaf_cells_covered(self : CellUnion) -> Int64 {
  let mut num = 0L
  for c in self.cell_ids {
    num += 1L << ((MAX_LEVEL - c.level()) << 1)
  }
  num
}

///|
pub fn CellUnion::average_area(self : CellUnion) -> Double {
  avg_area_metric.value(MAX_LEVEL) * self.leaf_cells_covered().to_double()
}

///|
pub fn CellUnion::approx_area(self : CellUnion) -> Double {
  let mut area = 0.0
  for id in self.cell_ids {
    area += Cell::from_cell_id(id).approx_area()
  }
  area
}

///|
pub fn CellUnion::exact_area(self : CellUnion) -> Double {
  let mut area = 0.0
  for id in self.cell_ids {
    area += Cell::from_cell_id(id).exact_area()
  }
  area
}

///|
pub fn CellUnion::rect_bound(self : CellUnion) -> Rect {
  let mut bound = Rect::empty()
  for id in self.cell_ids {
    bound = bound.union(Cell::from_cell_id(id).rect_bound())
  }
  bound
}

///|
pub fn CellUnion::cap_bound(self : CellUnion) -> Cap {
  if self.cell_ids.is_empty() {
    return Cap::empty()
  }
  let mut centroid = @r3.Vector::zero()
  for ci in self.cell_ids {
    let area = avg_area_metric.value(ci.level())
    centroid = centroid.add(ci.point().vec.mul(area))
  }
  let axis = if centroid == @r3.Vector::zero() {
    Point::from_coords(1.0, 0.0, 0.0)
  } else {
    Point::from_vec(centroid.normalize())
  }
  let mut c = Cap::from_point(axis)
  for ci in self.cell_ids {
    c = c.add_cap(Cell::from_cell_id(ci).cap_bound())
  }
  c
}

///|
pub fn CellUnion::cell_union_bound(self : CellUnion) -> Array[CellID] {
  self.cap_bound().cell_union_bound()
}
