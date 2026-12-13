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
// Ported and adapted from github.com/golang/geo/s2/regioncoverer.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// Approximates arbitrary spherical `Region`s as compact unions of S2 `CellID`s.
#derive(Eq, Debug)
pub(all) struct RegionCoverer {
  min_level : Int32
  max_level : Int32
  level_mod : Int32
  max_cells : Int32
}

///|
/// Constructs a `RegionCoverer` with defaults `min_level=0`, `max_level=30`,
/// `level_mod=1`, `max_cells=8`.
pub fn RegionCoverer::new(
  min_level~ : Int32 = 0,
  max_level~ : Int32 = MAX_LEVEL,
  level_mod~ : Int32 = 1,
  max_cells~ : Int32 = 8,
) -> RegionCoverer {
  { min_level, max_level, level_mod, max_cells, }
}

///|
priv struct Candidate {
  cell : Cell
  mut terminal : Bool
  mut num_children : Int32
  children : Array[Candidate]
  mut priority : Int32
}

///|
/// Binary max-heap ordered by `Candidate::priority` (highest priority pops first).
priv struct CandidateHeap {
  items : Array[Candidate]
}

///|
fn CandidateHeap::new() -> CandidateHeap {
  { items: [], }
}

///|
fn CandidateHeap::length(self : CandidateHeap) -> Int32 {
  self.items.length()
}

///|
fn CandidateHeap::push(self : CandidateHeap, cand : Candidate) -> Unit {
  self.items.push(cand)
  let mut idx = self.items.length() - 1
  while idx > 0 {
    let parent = (idx - 1) >> 1
    if self.items[idx].priority > self.items[parent].priority {
      let tmp = self.items[idx]
      self.items[idx] = self.items[parent]
      self.items[parent] = tmp
      idx = parent
    } else {
      break
    }
  }
}

///|
fn CandidateHeap::pop(self : CandidateHeap) -> Candidate {
  let n = self.items.length()
  let top = self.items[0]
  let last = self.items.pop().unwrap()
  if n > 1 {
    self.items[0] = last
    let mut idx = 0
    let len = n - 1
    while true {
      let left = (idx << 1) + 1
      let right = left + 1
      let mut best = idx
      if left < len && self.items[left].priority > self.items[best].priority {
        best = left
      }
      if right < len && self.items[right].priority > self.items[best].priority {
        best = right
      }
      if best == idx {
        break
      }
      let tmp = self.items[idx]
      self.items[idx] = self.items[best]
      self.items[best] = tmp
      idx = best
    }
  }
  top
}

///|
priv struct CovererState {
  min_level : Int32
  max_level : Int32
  level_mod : Int32
  max_cells : Int32
  interior_covering : Bool
  result : Array[CellID]
  pq : CandidateHeap
}

///|
fn RegionCoverer::new_state(
  self : RegionCoverer,
  interior_covering : Bool,
) -> CovererState {
  let min_l = clamp_int(self.min_level, 0, MAX_LEVEL)
  let max_l = clamp_int(self.max_level, 0, MAX_LEVEL)
  let mod_l = clamp_int(self.level_mod, 1, 3)
  let mc = if self.max_cells < 0 { 0 } else { self.max_cells }
  {
    min_level: min_l,
    max_level: if max_l < min_l {
      min_l
    } else {
      max_l
    },
    level_mod: mod_l,
    max_cells: mc,
    interior_covering,
    result: [],
    pq: CandidateHeap::new(),
  }
}

///|
fn CovererState::adjust_level(self : CovererState, level : Int32) -> Int32 {
  if self.level_mod > 1 && level > self.min_level {
    level - (level - self.min_level) % self.level_mod
  } else {
    level
  }
}

///|
fn CovererState::adjust_cell_levels(
  self : CovererState,
  cells : Array[CellID],
) -> Array[CellID] {
  if self.level_mod == 1 {
    return cells
  }
  let out : Array[CellID] = []
  for ci_in in cells {
    let mut ci = ci_in
    let level = ci.level()
    let new_level = self.adjust_level(level)
    if new_level != level {
      ci = ci.parent(new_level)
    }
    if !out.is_empty() && out[out.length() - 1].contains(ci) {
      continue
    }
    while !out.is_empty() && ci.contains(out[out.length() - 1]) {
      let _ = out.pop()
    }
    out.push(ci)
  }
  out
}

///|
fn[R : Region] CovererState::new_candidate(
  self : CovererState,
  region : R,
  cell : Cell,
) -> Candidate? {
  if !region.intersects_cell(cell) {
    return None
  }
  let level = cell.level()
  let mut terminal = false
  if level >= self.min_level {
    if self.interior_covering {
      if region.contains_cell(cell) {
        terminal = true
      } else if level + self.level_mod > self.max_level {
        return None
      }
    } else if level + self.level_mod > self.max_level ||
      region.contains_cell(cell) {
      terminal = true
    }
  }
  Some({ cell, terminal, num_children: 0, children: [], priority: 0, })
}

///|
fn[R : Region] CovererState::expand_children(
  self : CovererState,
  region : R,
  cand : Candidate,
  cell : Cell,
  num_levels_in : Int32,
) -> Int32 {
  let num_levels = num_levels_in - 1
  let mut num_terminals = 0
  let last = cell.id().child_end()
  let mut ci = cell.id().child_begin()
  while ci != last {
    let child_cell = Cell::from_cell_id(ci)
    if num_levels > 0 {
      if region.intersects_cell(child_cell) {
        num_terminals += self.expand_children(
          region, cand, child_cell, num_levels,
        )
      }
    } else {
      match self.new_candidate(region, child_cell) {
        Some(child) => {
          cand.children.push(child)
          cand.num_children += 1
          if child.terminal {
            num_terminals += 1
          }
        }
        None => ()
      }
    }
    ci = ci.next()
  }
  num_terminals
}

///|
fn[R : Region] CovererState::add_candidate(
  self : CovererState,
  region : R,
  cand_opt : Candidate?,
) -> Unit {
  match cand_opt {
    None => ()
    Some(cand) => {
      if cand.terminal {
        self.result.push(cand.cell.id())
        return
      }
      let level = cand.cell.level()
      let num_levels = if level < self.min_level { 1 } else { self.level_mod }
      let num_terminals = self.expand_children(
        region,
        cand,
        cand.cell,
        num_levels,
      )
      let max_children_shift = 2 * self.level_mod
      if cand.num_children == 0 {
        return
      } else if !self.interior_covering &&
        num_terminals == 1 << max_children_shift &&
        level >= self.min_level {
        cand.terminal = true
        self.add_candidate(region, Some(cand))
      } else {
        cand.priority = -((
            ((level << max_children_shift) + cand.num_children) <<
            max_children_shift
          ) +
          num_terminals)
        self.pq.push(cand)
      }
    }
  }
}

///|
fn[R : Region] CovererState::initial_candidates(
  self : CovererState,
  region : R,
) -> Unit {
  let init_max = if self.max_cells < 4 { self.max_cells } else { 4 }
  let temp = RegionCoverer::new(
    min_level=0,
    max_level=self.max_level,
    level_mod=1,
    max_cells=init_max,
  )
  let fast = temp.fast_covering(region)
  let cells = self.adjust_cell_levels(fast.ids())
  for ci in cells {
    self.add_candidate(
      region,
      self.new_candidate(region, Cell::from_cell_id(ci)),
    )
  }
}

///|
fn[R : Region] CovererState::covering_internal(
  self : CovererState,
  region : R,
) -> CellUnion {
  self.initial_candidates(region)
  while self.pq.length() > 0 &&
        (!self.interior_covering || self.result.length() < self.max_cells) {
    let cand = self.pq.pop()
    if self.interior_covering ||
      cand.cell.level() < self.min_level ||
      cand.num_children == 1 ||
      self.result.length() + self.pq.length() + cand.num_children <=
      self.max_cells {
      for child in cand.children {
        if !self.interior_covering || self.result.length() < self.max_cells {
          self.add_candidate(region, Some(child))
        }
      }
    } else {
      cand.terminal = true
      self.add_candidate(region, Some(cand))
    }
  }
  let cu = CellUnion::from_ids(self.result)
  if self.min_level > 0 || self.level_mod > 1 {
    cu.denormalize(self.min_level, self.level_mod)
  }
  cu
}

///|
fn lower_bound_cell_id(cells : Array[CellID], target : CellID) -> Int32 {
  let mut lo = 0
  let mut hi = cells.length()
  while lo < hi {
    let mid = lo + ((hi - lo) >> 1)
    if cells[mid] < target {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  lo
}

///|
fn upper_bound_cell_id(cells : Array[CellID], target : CellID) -> Int32 {
  let mut lo = 0
  let mut hi = cells.length()
  while lo < hi {
    let mid = lo + ((hi - lo) >> 1)
    if cells[mid] <= target {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  lo
}

///|
fn CovererState::contains_all_children(
  self : CovererState,
  covering : Array[CellID],
  id : CellID,
) -> Bool {
  let mut pos = lower_bound_cell_id(covering, id.range_min())
  let level = id.level() + self.level_mod
  let end = id.child_end_at_level(level)
  let mut child = id.child_begin_at_level(level)
  while child != end {
    if pos == covering.length() || covering[pos] != child {
      return false
    }
    pos += 1
    child = child.next()
  }
  true
}

///|
fn replace_cells_with_ancestor(
  covering : Array[CellID],
  id : CellID,
) -> Array[CellID] {
  let begin = upper_bound_cell_id(covering, id.range_min())
  let end = upper_bound_cell_id(covering, id.range_max())
  let out : Array[CellID] = Array(
    capacity=covering.length() - (end - begin) + 1,
  )
  for i in 0..<begin {
    out.push(covering[i])
  }
  out.push(id)
  for i in end..<covering.length() {
    out.push(covering[i])
  }
  out
}

///|
fn CovererState::is_canonical(
  self : CovererState,
  covering : CellUnion,
) -> Bool {
  let true_max = if self.level_mod != 1 {
    self.max_level - (self.max_level - self.min_level) % self.level_mod
  } else {
    self.max_level
  }
  let ids = covering.ids()
  let too_many_cells = ids.length() > self.max_cells
  let mut same_parent_count = 1
  let mut prev_id = CellID(0UL)
  for id in ids {
    if !id.is_valid() {
      return false
    }
    let level = id.level()
    if level < self.min_level || level > true_max {
      return false
    }
    if self.level_mod > 1 && (level - self.min_level) % self.level_mod != 0 {
      return false
    }
    if prev_id.raw() != 0UL {
      if prev_id.range_max() >= id.range_min() {
        return false
      }
      match id.common_ancestor_level(prev_id) {
        Some(lev) => if too_many_cells && lev >= self.min_level { return false }
        None => ()
      }
      let p_level = level - self.level_mod
      if p_level < self.min_level ||
        level != prev_id.level() ||
        id.parent(p_level) != prev_id.parent(p_level) {
        same_parent_count = 1
      } else {
        same_parent_count += 1
        if same_parent_count == 1 << (2 * self.level_mod) {
          return false
        }
      }
    }
    prev_id = id
  }
  true
}

///|
fn CovererState::normalize_covering(
  self : CovererState,
  covering : CellUnion,
) -> CellUnion {
  let ids = covering.ids()
  if self.max_level < MAX_LEVEL || self.level_mod > 1 {
    for i in 0..<ids.length() {
      let ci = ids[i]
      let level = ci.level()
      let capped = if level < self.max_level { level } else { self.max_level }
      let new_level = self.adjust_level(capped)
      if new_level != level {
        ids[i] = ci.parent(new_level)
      }
    }
  }
  let cu = CellUnion::from_ids(ids)
  if self.min_level > 0 || self.level_mod > 1 {
    cu.denormalize(self.min_level, self.level_mod)
  }
  let mut cur = cu.ids()
  let excess = cur.length() - self.max_cells
  if excess <= 0 || self.is_canonical(cu) {
    return cu
  }
  if excess * cur.length() > 10000 {
    let rc = RegionCoverer::new(
      min_level=self.min_level,
      max_level=self.max_level,
      level_mod=self.level_mod,
      max_cells=self.max_cells,
    )
    return rc.covering(cu)
  }
  while cur.length() > self.max_cells {
    let mut best_index = -1
    let mut best_level = -1
    for i in 0..<(cur.length() - 1) {
      match cur[i].common_ancestor_level(cur[i + 1]) {
        None => continue
        Some(raw_lvl) => {
          let level = self.adjust_level(raw_lvl)
          if level > best_level {
            best_level = level
            best_index = i
          }
        }
      }
    }
    if best_level < self.min_level {
      break
    }
    let mut id = cur[best_index].parent(best_level)
    cur = replace_cells_with_ancestor(cur, id)
    while best_level > self.min_level {
      best_level -= self.level_mod
      id = id.parent(best_level)
      if !self.contains_all_children(cur, id) {
        break
      }
      cur = replace_cells_with_ancestor(cur, id)
    }
  }
  CellUnion::from_raw(cur)
}

///|
/// Computes a normalized `CellUnion` covering `region` (subject to `max_cells`,
/// `max_level`, and normalization).
pub fn[R : Region] RegionCoverer::cell_union(
  self : RegionCoverer,
  region : R,
) -> CellUnion {
  let state = self.new_state(false)
  let cu = state.covering_internal(region)
  cu.normalize()
  cu
}

///|
/// Computes a normalized `CellUnion` strictly contained within `region`.
pub fn[R : Region] RegionCoverer::interior_cell_union(
  self : RegionCoverer,
  region : R,
) -> CellUnion {
  let state = self.new_state(true)
  let cu = state.covering_internal(region)
  cu.normalize()
  cu
}

///|
/// Computes a covering of `region` satisfying `min_level`, `max_level`, `level_mod`,
/// and `max_cells`.
pub fn[R : Region] RegionCoverer::covering(
  self : RegionCoverer,
  region : R,
) -> CellUnion {
  let cu = self.cell_union(region)
  cu.denormalize(
    clamp_int(self.min_level, 0, MAX_LEVEL),
    clamp_int(self.level_mod, 1, 3),
  )
  cu
}

///|
/// Computes an interior covering strictly contained inside `region`.
pub fn[R : Region] RegionCoverer::interior_covering(
  self : RegionCoverer,
  region : R,
) -> CellUnion {
  let cu = self.interior_cell_union(region)
  cu.denormalize(
    clamp_int(self.min_level, 0, MAX_LEVEL),
    clamp_int(self.level_mod, 1, 3),
  )
  cu
}

///|
/// Computes a fast, coarser covering of `region` from its `cell_union_bound`.
pub fn[R : Region] RegionCoverer::fast_covering(
  self : RegionCoverer,
  region : R,
) -> CellUnion {
  let state = self.new_state(false)
  let cu = CellUnion::from_raw(region.cell_union_bound())
  state.normalize_covering(cu)
}

///|
/// Reports whether `covering` conforms to all constraints of `self`.
pub fn RegionCoverer::is_canonical(
  self : RegionCoverer,
  covering : CellUnion,
) -> Bool {
  self.new_state(false).is_canonical(covering)
}

///|
/// Normalizes an arbitrary `CellUnion` so that it satisfies `self`'s covering parameters.
pub fn RegionCoverer::canonicalize_covering(
  self : RegionCoverer,
  covering : CellUnion,
) -> CellUnion {
  self.new_state(false).normalize_covering(covering)
}

///|
/// Returns all edge-connected cells at the level of `start` intersecting `region`.
pub fn[R : Region] flood_fill_region_covering(
  region : R,
  start : CellID,
) -> Array[CellID] {
  let output : Array[CellID] = []
  let seen : Map[CellID, Bool] = Map([])
  seen[start] = true
  let frontier : Array[CellID] = [start]
  while !frontier.is_empty() {
    let id = frontier.pop().unwrap()
    if !region.intersects_cell(Cell::from_cell_id(id)) {
      continue
    }
    output.push(id)
    for nbr in id.edge_neighbors() {
      if !seen.contains(nbr) {
        seen[nbr] = true
        frontier.push(nbr)
      }
    }
  }
  output
}

///|
/// Flood-fill covering of a connected `region` at `level` starting from `start`.
pub fn[R : Region] simple_region_covering(
  region : R,
  start : Point,
  level : Int32,
) -> Array[CellID] {
  flood_fill_region_covering(region, CellID::from_point(start).parent(level))
}
