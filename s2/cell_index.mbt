// Copyright 2020 Google Inc. All rights reserved.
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
// Ported and adapted from github.com/golang/geo/s2/cell_index.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
const CELL_INDEX_DONE : Int32 = -1

///|
priv struct CellIndexNode {
  cell_id : CellID
  label : Int32
  parent : Int32
}

///|
priv struct RangeNode {
  start_id : CellID
  contents : Int32
}

///|
priv struct IndexDelta {
  start_id : CellID
  cell_id : CellID
  label : Int32
}

///|
/// In-memory sorted S2 cell range index storing `(CellID, label)` pairs
/// (potentially overlapping or duplicated) for fast spatial intersection queries.
pub struct CellIndex {
  priv mut cell_tree : Array[CellIndexNode]
  priv mut range_nodes : Array[RangeNode]
  priv mut built : Bool
}

///|
/// Constructs an empty `CellIndex`. Add entries via `add` / `add_cell_union`,
/// then call `build` once before querying.
pub fn CellIndex::new() -> CellIndex {
  { cell_tree: [], range_nodes: [], built: false, }
}

///|
/// Clears all indexed cells and ranges, resetting the index to empty.
pub fn CellIndex::clear(self : CellIndex) -> Unit {
  self.cell_tree = []
  self.range_nodes = []
  self.built = false
}

///|
/// Returns the number of `(CellID, label)` entries currently stored.
pub fn CellIndex::num_cells(self : CellIndex) -> Int32 {
  self.cell_tree.length()
}

///|
/// Adds a `(CellID, label)` pair to the index (requires `label >= 0` and valid `id`).
pub fn CellIndex::add(self : CellIndex, id : CellID, label : Int32) -> Unit {
  if label < 0 || !id.is_valid() {
    return
  }
  self.cell_tree.push({ cell_id: id, label, parent: -1, })
  self.built = false
}

///|
/// Adds every `CellID` in `cu` to the index associated with `label`.
pub fn CellIndex::add_cell_union(
  self : CellIndex,
  cu : CellUnion,
  label : Int32,
) -> Unit {
  if label < 0 {
    return
  }
  for cid in cu.ids() {
    self.add(cid, label)
  }
}

///|
/// Compiles all added `(CellID, label)` entries into non-overlapping leaf cell
/// ranges and a preorder ancestor tree for O(log N + K) spatial queries.
pub fn CellIndex::build(self : CellIndex) -> Unit {
  let deltas : Array[IndexDelta] = Array(
    capacity=2 * self.cell_tree.length() + 2,
  )
  for node in self.cell_tree {
    deltas.push({
      start_id: node.cell_id.range_min(),
      cell_id: node.cell_id,
      label: node.label,
    })
    deltas.push({
      start_id: node.cell_id.range_max().next(),
      cell_id: sentinel_cell_id,
      label: -1,
    })
  }
  // Sentinel range boundaries covering the full Hilbert space.
  deltas.push({
    start_id: CellID::from_face(0).child_begin_at_level(MAX_LEVEL),
    cell_id: CellID(0UL),
    label: -1,
  })
  deltas.push({
    start_id: CellID::from_face(5).child_end_at_level(MAX_LEVEL),
    cell_id: CellID(0UL),
    label: -1,
  })
  deltas.sort_by(fn(a, b) {
    if a.start_id != b.start_id {
      return if a.start_id < b.start_id { -1 } else { 1 }
    }
    if a.cell_id != b.cell_id {
      return if a.cell_id > b.cell_id { -1 } else { 1 }
    }
    if a.label < b.label {
      -1
    } else if a.label > b.label {
      1
    } else {
      0
    }
  })
  let new_tree : Array[CellIndexNode] = Array(capacity=self.cell_tree.length())
  let new_ranges : Array[RangeNode] = []
  let mut contents = CELL_INDEX_DONE
  let mut i = 0
  while i < deltas.length() {
    let start_id = deltas[i].start_id
    while i < deltas.length() && deltas[i].start_id == start_id {
      let d = deltas[i]
      if d.label >= 0 {
        new_tree.push({ cell_id: d.cell_id, label: d.label, parent: contents, })
        contents = new_tree.length() - 1
      } else if d.cell_id == sentinel_cell_id {
        contents = new_tree[contents].parent
      }
      i += 1
    }
    new_ranges.push({ start_id, contents, })
  }
  self.cell_tree = new_tree
  self.range_nodes = new_ranges
  self.built = true
}

///|
/// Iterator over non-overlapping leaf cell ranges partitioning the sphere in a `CellIndex`.
pub struct CellIndexRangeIterator {
  priv range_nodes : Array[RangeNode]
  priv mut pos : Int32
  priv non_empty : Bool
}

///|
/// Creates a range iterator over all ranges (including empty gaps) of `index`.
pub fn CellIndex::range_iterator(self : CellIndex) -> CellIndexRangeIterator {
  { range_nodes: self.range_nodes, pos: 0, non_empty: false, }
}

///|
/// Creates a range iterator visiting only non-empty ranges of `index`.
pub fn CellIndex::non_empty_range_iterator(
  self : CellIndex,
) -> CellIndexRangeIterator {
  { range_nodes: self.range_nodes, pos: 0, non_empty: true, }
}

///|
pub fn CellIndexRangeIterator::done(self : CellIndexRangeIterator) -> Bool {
  self.pos >= self.range_nodes.length() - 1
}

///|
pub fn CellIndexRangeIterator::is_empty(self : CellIndexRangeIterator) -> Bool {
  self.range_nodes[self.pos].contents == CELL_INDEX_DONE
}

///|
pub fn CellIndexRangeIterator::start_id(
  self : CellIndexRangeIterator,
) -> CellID {
  self.range_nodes[self.pos].start_id
}

///|
pub fn CellIndexRangeIterator::limit_id(
  self : CellIndexRangeIterator,
) -> CellID {
  self.range_nodes[self.pos + 1].start_id
}

///|
pub fn CellIndexRangeIterator::begin(self : CellIndexRangeIterator) -> Unit {
  self.pos = 0
  while self.non_empty && self.is_empty() && !self.done() {
    self.pos += 1
  }
}

///|
pub fn CellIndexRangeIterator::next(self : CellIndexRangeIterator) -> Unit {
  self.pos += 1
  while self.non_empty && self.is_empty() && !self.done() {
    self.pos += 1
  }
}

///|
pub fn CellIndexRangeIterator::seek(
  self : CellIndexRangeIterator,
  target : CellID,
) -> Unit {
  // Binary search for first range_node with start_id > target, then step back 1.
  let mut lo = 0
  let mut hi = self.range_nodes.length()
  while lo < hi {
    let mid = lo + ((hi - lo) >> 1)
    if self.range_nodes[mid].start_id <= target {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  self.pos = if lo > 0 { lo - 1 } else { 0 }
  while self.non_empty && self.is_empty() && !self.done() {
    self.pos += 1
  }
}

///|
/// Iterator over the `(CellID, label)` pairs covering one or more leaf cell ranges,
/// deduplicating ancestors across monotonically increasing ranges in O(1) per entry.
pub struct CellIndexContentsIterator {
  priv cell_tree : Array[CellIndexNode]
  priv mut node_cutoff : Int32
  priv mut next_node_cutoff : Int32
  priv mut prev_start_id : CellID
  priv mut node : CellIndexNode
}

///|
pub fn CellIndex::contents_iterator(
  self : CellIndex,
) -> CellIndexContentsIterator {
  {
    cell_tree: self.cell_tree,
    node_cutoff: -1,
    next_node_cutoff: -1,
    prev_start_id: CellID(0UL),
    node: { cell_id: CellID(0UL), label: CELL_INDEX_DONE, parent: -1, },
  }
}

///|
pub fn CellIndexContentsIterator::clear(
  self : CellIndexContentsIterator,
) -> Unit {
  self.prev_start_id = CellID(0UL)
  self.node_cutoff = -1
  self.next_node_cutoff = -1
  self.node = { cell_id: CellID(0UL), label: CELL_INDEX_DONE, parent: -1, }
}

///|
pub fn CellIndexContentsIterator::done(
  self : CellIndexContentsIterator,
) -> Bool {
  self.node.label == CELL_INDEX_DONE
}

///|
pub fn CellIndexContentsIterator::cell_id(
  self : CellIndexContentsIterator,
) -> CellID {
  self.node.cell_id
}

///|
pub fn CellIndexContentsIterator::label(
  self : CellIndexContentsIterator,
) -> Int32 {
  self.node.label
}

///|
pub fn CellIndexContentsIterator::start_union(
  self : CellIndexContentsIterator,
  r : CellIndexRangeIterator,
) -> Unit {
  if r.start_id() < self.prev_start_id {
    self.node_cutoff = -1
  }
  self.prev_start_id = r.start_id()
  let contents = r.range_nodes[r.pos].contents
  if contents <= self.node_cutoff {
    self.node = { cell_id: CellID(0UL), label: CELL_INDEX_DONE, parent: -1, }
  } else {
    self.node = self.cell_tree[contents]
  }
  self.next_node_cutoff = contents
}

///|
pub fn CellIndexContentsIterator::next(
  self : CellIndexContentsIterator,
) -> Unit {
  if self.node.parent <= self.node_cutoff {
    self.node_cutoff = self.next_node_cutoff
    self.node = { cell_id: CellID(0UL), label: CELL_INDEX_DONE, parent: -1, }
  } else {
    self.node = self.cell_tree[self.node.parent]
  }
}

///|
/// Visits every indexed `(CellID, label)` pair intersecting the normalized `target`
/// `CellUnion` exactly once, invoking `visitor(cell_id, label)`.
/// Stops early if `visitor` returns `false`.
pub fn CellIndex::visit_intersecting_cells(
  self : CellIndex,
  target : CellUnion,
  visitor : (CellID, Int32) -> Bool,
) -> Unit {
  if !self.built || self.range_nodes.length() < 2 || target.is_empty() {
    return
  }
  let norm = if target.is_normalized() {
    target
  } else {
    CellUnion::from_ids(target.ids())
  }
  let r_iter = self.non_empty_range_iterator()
  let c_iter = self.contents_iterator()
  for tid in norm.ids() {
    let t_min = tid.range_min()
    let t_max = tid.range_max()
    r_iter.seek(t_min)
    while !r_iter.done() && r_iter.start_id() <= t_max {
      c_iter.start_union(r_iter)
      while !c_iter.done() {
        if !visitor(c_iter.cell_id(), c_iter.label()) {
          return
        }
        c_iter.next()
      }
      r_iter.next()
    }
  }
}

///|
/// Returns the sorted, deduplicated list of all labels whose indexed cells
/// intersect `target`.
pub fn CellIndex::intersecting_labels(
  self : CellIndex,
  target : CellUnion,
) -> Array[Int32] {
  let labels : Array[Int32] = []
  self.visit_intersecting_cells(target, fn(_cid, label) {
    labels.push(label)
    true
  })
  labels.sort()
  let unique : Array[Int32] = []
  for lbl in labels {
    if unique.is_empty() || unique[unique.length() - 1] != lbl {
      unique.push(lbl)
    }
  }
  unique
}

///|
/// Convenience query returning sorted unique labels intersecting a single `CellID`.
pub fn CellIndex::intersecting_labels_for_cell(
  self : CellIndex,
  id : CellID,
) -> Array[Int32] {
  self.intersecting_labels(CellUnion::from_ids([id]))
}

///|
/// Convenience query returning sorted unique labels whose indexed cells contain `p`.
pub fn CellIndex::intersecting_labels_for_point(
  self : CellIndex,
  p : Point,
) -> Array[Int32] {
  self.intersecting_labels_for_cell(CellID::from_point(p))
}
