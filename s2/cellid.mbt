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
// Ported and adapted from github.com/golang/geo/s2/cellid.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
pub const FACE_BITS : Int32 = 3

///|
pub const NUM_FACES : Int32 = 6

///|
pub const MAX_LEVEL : Int32 = 30

///|
pub const POS_BITS : Int32 = 2 * MAX_LEVEL + 1

///|
pub const MAX_SIZE : Int32 = 1 << MAX_LEVEL

///|
const WRAP_OFFSET : UInt64 = 6UL << 61

///|
const LOOKUP_BITS : Int32 = 4

///|
const SWAP_MASK : Int32 = 0x01

///|
const INVERT_MASK : Int32 = 0x02

///|
let pos_to_ij : FixedArray[FixedArray[Int32]] = [
  [0, 1, 3, 2],
  [0, 2, 3, 1],
  [3, 2, 0, 1],
  [3, 1, 0, 2],
]

///|
let pos_to_orientation : FixedArray[Int32] = [
  SWAP_MASK,
  0,
  0,
  INVERT_MASK | SWAP_MASK,
]

///|
fn init_lookup_cell(
  lookup_pos : FixedArray[Int32],
  lookup_ij : FixedArray[Int32],
  level : Int32,
  i : Int32,
  j : Int32,
  orig_orientation : Int32,
  pos : Int32,
  orientation : Int32,
) -> Unit {
  if level == LOOKUP_BITS {
    let ij = (i << LOOKUP_BITS) + j
    lookup_pos[(ij << 2) + orig_orientation] = (pos << 2) + orientation
    lookup_ij[(pos << 2) + orig_orientation] = (ij << 2) + orientation
    return
  }
  let nlevel = level + 1
  let ni = i << 1
  let nj = j << 1
  let npos = pos << 2
  let r = pos_to_ij[orientation]
  init_lookup_cell(
    lookup_pos,
    lookup_ij,
    nlevel,
    ni + (r[0] >> 1),
    nj + (r[0] & 1),
    orig_orientation,
    npos,
    orientation ^ pos_to_orientation[0],
  )
  init_lookup_cell(
    lookup_pos,
    lookup_ij,
    nlevel,
    ni + (r[1] >> 1),
    nj + (r[1] & 1),
    orig_orientation,
    npos + 1,
    orientation ^ pos_to_orientation[1],
  )
  init_lookup_cell(
    lookup_pos,
    lookup_ij,
    nlevel,
    ni + (r[2] >> 1),
    nj + (r[2] & 1),
    orig_orientation,
    npos + 2,
    orientation ^ pos_to_orientation[2],
  )
  init_lookup_cell(
    lookup_pos,
    lookup_ij,
    nlevel,
    ni + (r[3] >> 1),
    nj + (r[3] & 1),
    orig_orientation,
    npos + 3,
    orientation ^ pos_to_orientation[3],
  )
}

///|
fn build_lookup_tables() -> (FixedArray[Int32], FixedArray[Int32]) {
  let size = 1 << (2 * LOOKUP_BITS + 2)
  let lp = FixedArray::make(size, 0)
  let lij = FixedArray::make(size, 0)
  init_lookup_cell(lp, lij, 0, 0, 0, 0, 0, 0)
  init_lookup_cell(lp, lij, 0, 0, 0, SWAP_MASK, 0, SWAP_MASK)
  init_lookup_cell(lp, lij, 0, 0, 0, INVERT_MASK, 0, INVERT_MASK)
  init_lookup_cell(
    lp,
    lij,
    0,
    0,
    0,
    SWAP_MASK | INVERT_MASK,
    0,
    SWAP_MASK | INVERT_MASK,
  )
  (lp, lij)
}

///|
let lookup_tables : (FixedArray[Int32], FixedArray[Int32]) = build_lookup_tables()

///|
/// 64-bit Hilbert-curve S2 Cell identifier (3 face bits + 61 Hilbert position bits).
#derive(Eq, Compare, Hash, Debug)
pub(all) struct CellID(UInt64)

///|
/// Invalid sentinel CellID guaranteed greater than any valid CellID.
pub let sentinel_cell_id : CellID = CellID(0xFFFF_FFFF_FFFF_FFFFUL)

///|
/// Returns the raw 64-bit unsigned integer value.
pub fn CellID::raw(self : CellID) -> UInt64 {
  self.0
}

///|
/// Lowest set bit for cells at `level` (0..30).
pub fn lsb_for_level(level : Int32) -> UInt64 {
  1UL << (2 * (MAX_LEVEL - level))
}

///|
/// Edge length of a cell at `level` in discrete (i, j)-space.
pub fn size_ij(level : Int32) -> Int32 {
  1 << (MAX_LEVEL - level)
}

///|
/// Constructs a `CellID` from face [0..5], 61-bit Hilbert position, and level [0..30].
pub fn CellID::from_face_pos_level(
  face : Int32,
  pos : UInt64,
  level : Int32,
) -> CellID {
  CellID(((face.to_uint64() << POS_BITS) + pos) | 1UL).parent(level)
}

///|
/// Constructs the level-0 face `CellID` for `face` in [0..5].
pub fn CellID::from_face(face : Int32) -> CellID {
  CellID((face.to_uint64() << POS_BITS) + lsb_for_level(0))
}

///|
/// Constructs the leaf `CellID` (level 30) containing `p`.
pub fn CellID::from_point(p : Point) -> CellID {
  let (f, u, v) = xyz_to_face_uv(p.vec)
  let i = st_to_ij(uv_to_st(u))
  let j = st_to_ij(uv_to_st(v))
  cell_id_from_face_ij(f, i, j)
}

///|
/// Constructs the leaf `CellID` (level 30) containing `ll`.
pub fn CellID::from_lat_lng(ll : LatLng) -> CellID {
  CellID::from_point(ll.to_point())
}

///|
/// Parses a canonical S2 hex token (up to 16 hex digits, trailing zeros stripped).
/// Returns invalid `CellID(0)` on malformed tokens or `"X"`.
pub fn CellID::from_token(s : String) -> CellID {
  let len = s.length()
  if len == 0 || len > 16 {
    return CellID(0UL)
  }
  let mut acc = 0UL
  for idx in 0..<len {
    let ch = s[idx]
    let digit : UInt64 = if ch >= '0' && ch <= '9' {
      (ch - '0').to_uint64()
    } else if ch >= 'a' && ch <= 'f' {
      (ch - 'a' + 10).to_uint64()
    } else if ch >= 'A' && ch <= 'F' {
      (ch - 'A' + 10).to_uint64()
    } else {
      return CellID(0UL)
    }
    acc = (acc << 4) | digit
  }
  if len < 16 {
    acc = acc << (4 * (16 - len))
  }
  CellID(acc)
}

///|
/// Encodes this `CellID` as a canonical lowercase hex token with trailing zeros stripped.
/// Invalid zero `CellID(0)` encodes as `"X"`.
pub fn CellID::to_token(self : CellID) -> String {
  if self.0 == 0UL {
    return "X"
  }
  let hex_chars : FixedArray[Char] = [
    '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd', 'e', 'f',
  ]
  let buf : FixedArray[Char] = FixedArray::make(16, '0')
  let mut v = self.0
  for k = 15; k >= 0; k = k - 1 {
    buf[k] = hex_chars[(v & 0xFUL).to_int()]
    v = v >> 4
  }
  let mut end = 16
  while end > 0 && buf[end - 1] == '0' {
    end -= 1
  }
  let sb = StringBuilder()
  for k in 0..<end {
    sb.write_char(buf[k])
  }
  sb.to_string()
}

///|
/// Parses the hierarchical string representation `"face/child1child2..."` (e.g. `"1/3210"`).
pub fn CellID::from_string(s : String) -> CellID {
  let level = s.length() - 2
  if level < 0 || level > MAX_LEVEL {
    return CellID(0UL)
  }
  let f_ch = s[0]
  if f_ch < '0' || f_ch > '5' || s[1] != '/' {
    return CellID(0UL)
  }
  let mut id = CellID::from_face((f_ch - '0').to_int())
  for idx in 2..<s.length() {
    let ch = s[idx]
    if ch < '0' || ch > '3' {
      return CellID(0UL)
    }
    id = id.children()[(ch - '0').to_int()]
  }
  id
}

///|
/// Formats this `CellID` in hierarchical `"face/child1child2..."` form.
pub fn CellID::to_string(self : CellID) -> String {
  Show::to_string(self)
}

///|
/// Reports whether this `CellID` is valid (face in 0..5 and sentinel bit at even position).
pub fn CellID::is_valid(self : CellID) -> Bool {
  self.face() < NUM_FACES && (self.lsb() & 0x1555_5555_5555_5555UL) != 0UL
}

///|
/// Returns the cube face index in [0..5] (or >= 6 for invalid IDs).
pub fn CellID::face(self : CellID) -> Int32 {
  (self.0 >> POS_BITS).to_int()
}

///|
/// Returns the 61-bit Hilbert curve position on the cell's face.
pub fn CellID::pos(self : CellID) -> UInt64 {
  self.0 & (0xFFFF_FFFF_FFFF_FFFFUL >> FACE_BITS)
}

///|
/// Returns the subdivision level in [0..30].
pub fn CellID::level(self : CellID) -> Int32 {
  MAX_LEVEL - (self.0.ctz() >> 1)
}

///|
/// Reports whether this `CellID` is a level-30 leaf cell.
pub fn CellID::is_leaf(self : CellID) -> Bool {
  (self.0 & 1UL) != 0UL
}

///|
/// Reports whether this `CellID` is a level-0 face cell.
pub fn CellID::is_face(self : CellID) -> Bool {
  (self.0 & (lsb_for_level(0) - 1UL)) == 0UL
}

///|
/// Returns the lowest set bit of `self`.
pub fn CellID::lsb(self : CellID) -> UInt64 {
  self.0 & (0UL - self.0)
}

///|
/// Returns the child position (0..3) of this cell's ancestor at `level` (1..30).
pub fn CellID::child_position(self : CellID, level : Int32) -> Int32 {
  ((self.0 >> (2 * (MAX_LEVEL - level) + 1)) & 3UL).to_int()
}

///|
/// Returns the ancestor `CellID` at `level` (0 <= level <= self.level()).
pub fn CellID::parent(self : CellID, level : Int32) -> CellID {
  let lsb = lsb_for_level(level)
  CellID((self.0 & (0UL - lsb)) | lsb)
}

///|
/// Returns the direct parent (assumes `!self.is_face()`).
pub fn CellID::immediate_parent(self : CellID) -> CellID {
  let nlsb = self.lsb() << 2
  CellID((self.0 & (0UL - nlsb)) | nlsb)
}

///|
/// Returns the four immediate child `CellID`s in Hilbert curve order.
pub fn CellID::children(self : CellID) -> FixedArray[CellID] {
  let lsb = self.lsb()
  let c0 = self.0 - lsb + (lsb >> 2)
  let step = lsb >> 1
  let c1 = c0 + step
  let c2 = c1 + step
  let c3 = c2 + step
  [CellID(c0), CellID(c1), CellID(c2), CellID(c3)]
}

///|
/// Returns the `pos`-th immediate child (0..3).
pub fn CellID::child(self : CellID, pos : Int32) -> CellID {
  self.children()[pos]
}

///|
/// First leaf `CellID` contained within `self`.
pub fn CellID::range_min(self : CellID) -> CellID {
  CellID(self.0 - (self.lsb() - 1UL))
}

///|
/// Last leaf `CellID` contained within `self`.
pub fn CellID::range_max(self : CellID) -> CellID {
  CellID(self.0 + (self.lsb() - 1UL))
}

///|
/// Reports whether `self` contains `other`.
pub fn CellID::contains(self : CellID, other : CellID) -> Bool {
  self.range_min().0 <= other.0 && other.0 <= self.range_max().0
}

///|
/// Reports whether `self` and `other` intersect.
pub fn CellID::intersects(self : CellID, other : CellID) -> Bool {
  other.range_min().0 <= self.range_max().0 &&
  other.range_max().0 >= self.range_min().0
}

///|
/// First immediate child in Hilbert order.
pub fn CellID::child_begin(self : CellID) -> CellID {
  let ol = self.lsb()
  CellID(self.0 - ol + (ol >> 2))
}

///|
/// First descendant at `level` (>= self.level()) in Hilbert order.
pub fn CellID::child_begin_at_level(self : CellID, level : Int32) -> CellID {
  CellID(self.0 - self.lsb() + lsb_for_level(level))
}

///|
/// One past the last immediate child in Hilbert order.
pub fn CellID::child_end(self : CellID) -> CellID {
  let ol = self.lsb()
  CellID(self.0 + ol + (ol >> 2))
}

///|
/// One past the last descendant at `level` (>= self.level()) in Hilbert order.
pub fn CellID::child_end_at_level(self : CellID, level : Int32) -> CellID {
  CellID(self.0 + self.lsb() + lsb_for_level(level))
}

///|
/// Next `CellID` at the same level along the Hilbert curve.
pub fn CellID::next(self : CellID) -> CellID {
  CellID(self.0 + (self.lsb() << 1))
}

///|
/// Previous `CellID` at the same level along the Hilbert curve.
pub fn CellID::prev(self : CellID) -> CellID {
  CellID(self.0 - (self.lsb() << 1))
}

///|
/// Next `CellID` at the same level wrapping around face 5 -> face 0.
pub fn CellID::next_wrap(self : CellID) -> CellID {
  let n = self.next()
  if n.0 < WRAP_OFFSET {
    n
  } else {
    CellID(n.0 - WRAP_OFFSET)
  }
}

///|
/// Previous `CellID` at the same level wrapping around face 0 -> face 5.
pub fn CellID::prev_wrap(self : CellID) -> CellID {
  let p = self.prev()
  if p.0 < WRAP_OFFSET {
    p
  } else {
    CellID(p.0 + WRAP_OFFSET)
  }
}

///|
/// Advances or retreats by `steps` along the Hilbert curve at the current level,
/// clamped to `[begin(level), end(level)]`.
pub fn CellID::advance(self : CellID, steps : Int64) -> CellID {
  if steps == 0L {
    return self
  }
  let shift = 2 * (MAX_LEVEL - self.level()) + 1
  let clamped = if steps < 0L {
    let min_steps = -(self.0 >> shift).reinterpret_as_int64()
    if steps < min_steps {
      min_steps
    } else {
      steps
    }
  } else {
    let max_steps = ((WRAP_OFFSET + self.lsb() - self.0) >> shift).reinterpret_as_int64()
    if steps > max_steps {
      max_steps
    } else {
      steps
    }
  }
  CellID(self.0 + (clamped.reinterpret_as_uint64() << shift))
}

///|
/// Advances or retreats by `steps` along the Hilbert curve wrapping around the sphere.
pub fn CellID::advance_wrap(self : CellID, steps : Int64) -> CellID {
  if steps == 0L {
    return self
  }
  let shift = 2 * (MAX_LEVEL - self.level()) + 1
  let mut s = steps
  if s < 0L {
    let min_s = -(self.0 >> shift).reinterpret_as_int64()
    if s < min_s {
      let wrap = (WRAP_OFFSET >> shift).reinterpret_as_int64()
      s = s % wrap
      if s < min_s {
        s = s + wrap
      }
    }
  } else {
    let max_s = ((WRAP_OFFSET - self.0) >> shift).reinterpret_as_int64()
    if s > max_s {
      let wrap = (WRAP_OFFSET >> shift).reinterpret_as_int64()
      s = s % wrap
      if s > max_s {
        s = s - wrap
      }
    }
  }
  CellID(self.0 + (s.reinterpret_as_uint64() << shift))
}

///|
/// Number of steps along the Hilbert curve from the first cell at this level.
pub fn CellID::distance_from_begin(self : CellID) -> Int64 {
  (self.0 >> (2 * (MAX_LEVEL - self.level()) + 1)).reinterpret_as_int64()
}

///|
/// Returns the deepest level of a common ancestor of `self` and `other`, or `None`
/// if they lie on different cube faces.
pub fn CellID::common_ancestor_level(self : CellID, other : CellID) -> Int32? {
  let diff_bits = (self.0 ^ other.0).max(self.lsb().max(other.lsb()))
  if diff_bits == 0UL {
    return Some(MAX_LEVEL)
  }
  let msb_pos = 63 - diff_bits.clz()
  if msb_pos > 60 {
    return None
  }
  Some((60 - msb_pos) >> 1)
}

///|
/// Decodes `(face, i, j, orientation)` using the 4-bit Hilbert lookup table.
pub fn CellID::face_ij_orientation(
  self : CellID,
) -> (Int32, Int32, Int32, Int32) {
  let (_, lookup_ij) = lookup_tables
  let f = self.face()
  let mut orientation = f & SWAP_MASK
  let mut nbits = MAX_LEVEL - 7 * LOOKUP_BITS
  let mut i = 0
  let mut j = 0
  for k = 7; k >= 0; k = k - 1 {
    let shift = k * 2 * LOOKUP_BITS + 1
    let mask = (1 << (2 * nbits)) - 1
    orientation += ((self.0 >> shift).to_int() & mask) << 2
    orientation = lookup_ij[orientation]
    i += orientation >> (LOOKUP_BITS + 2) << (k * LOOKUP_BITS)
    j += ((orientation >> 2) & ((1 << LOOKUP_BITS) - 1)) << (k * LOOKUP_BITS)
    orientation = orientation & (SWAP_MASK | INVERT_MASK)
    nbits = LOOKUP_BITS
  }
  if (self.lsb() & 0x1111_1111_1111_1110UL) != 0UL {
    orientation = orientation ^ SWAP_MASK
  }
  (f, i, j, orientation)
}

///|
/// Encodes `(face, i, j)` into a level-30 leaf `CellID`.
pub fn cell_id_from_face_ij(f : Int32, i : Int32, j : Int32) -> CellID {
  let (lookup_pos, _) = lookup_tables
  let mut n = f.to_uint64() << (POS_BITS - 1)
  let mut bits = f & SWAP_MASK
  let mask = (1 << LOOKUP_BITS) - 1
  for k = 7; k >= 0; k = k - 1 {
    bits += ((i >> (k * LOOKUP_BITS)) & mask) << (LOOKUP_BITS + 2)
    bits += ((j >> (k * LOOKUP_BITS)) & mask) << 2
    bits = lookup_pos[bits]
    n = n | ((bits >> 2).to_uint64() << (k * 2 * LOOKUP_BITS))
    bits = bits & (SWAP_MASK | INVERT_MASK)
  }
  CellID(n * 2UL + 1UL)
}

///|
fn cell_id_from_face_ij_wrap(f : Int32, i : Int32, j : Int32) -> CellID {
  let ci = clamp_int(i, -1, MAX_SIZE)
  let cj = clamp_int(j, -1, MAX_SIZE)
  let scale = 1.0 / MAX_SIZE.to_double()
  let limit = nextafter(1.0, 2.0)
  let u = (-limit).max(
    limit.min(scale * ((ci << 1) + 1 - MAX_SIZE).to_double()),
  )
  let v = (-limit).max(
    limit.min(scale * ((cj << 1) + 1 - MAX_SIZE).to_double()),
  )
  let (nf, nu, nv) = xyz_to_face_uv(face_uv_to_xyz(f, u, v))
  cell_id_from_face_ij(
    nf,
    st_to_ij(0.5 * (nu + 1.0)),
    st_to_ij(0.5 * (nv + 1.0)),
  )
}

///|
fn cell_id_from_face_ij_same(
  f : Int32,
  i : Int32,
  j : Int32,
  same_face : Bool,
) -> CellID {
  if same_face {
    cell_id_from_face_ij(f, i, j)
  } else {
    cell_id_from_face_ij_wrap(f, i, j)
  }
}

///|
/// Returns the `(face, si, ti)` discrete center coordinates of `self`.
pub fn CellID::face_si_ti(self : CellID) -> (Int32, UInt32, UInt32) {
  let (face, i, j, _) = self.face_ij_orientation()
  let delta = if self.is_leaf() {
    1
  } else if ((i ^ (self.0 >> 2).to_int()) & 1) != 0 {
    2
  } else {
    0
  }
  (
    face,
    (2 * i + delta).reinterpret_as_uint(),
    (2 * j + delta).reinterpret_as_uint(),
  )
}

///|
/// Returns the unnormalized direction vector through the center of this cell.
pub fn CellID::raw_point(self : CellID) -> @r3.Vector {
  let (face, si, ti) = self.face_si_ti()
  face_uv_to_xyz(
    face,
    st_to_uv(0.5 / MAX_SIZE.to_double() * si.to_double()),
    st_to_uv(0.5 / MAX_SIZE.to_double() * ti.to_double()),
  )
}

///|
/// Returns the normalized center `Point` on S^2.
pub fn CellID::point(self : CellID) -> Point {
  Point::from_vec(self.raw_point().normalize())
}

///|
/// Returns the center `LatLng` on S^2.
pub fn CellID::lat_lng(self : CellID) -> LatLng {
  LatLng::from_point(Point::from_vec(self.raw_point()))
}

///|
/// Returns the center of this cell in (s, t)-space.
pub fn CellID::center_st(self : CellID) -> @r2.Point {
  let (_, si, ti) = self.face_si_ti()
  @r2.Point::new(si_ti_to_st(si), si_ti_to_st(ti))
}

///|
/// Edge length of a cell at `level` in (s, t)-space.
pub fn CellID::size_st(self : CellID, level : Int32) -> Double {
  let _ = self
  ij_to_st_min(size_ij(level))
}

///|
/// Bounds of this cell in (s, t)-space.
pub fn CellID::bound_st(self : CellID) -> @r2.Rect {
  let s = self.size_st(self.level())
  @r2.Rect::from_center_size(self.center_st(), @r2.Point::new(s, s))
}

///|
/// Center of this cell in (u, v)-space.
pub fn CellID::center_uv(self : CellID) -> @r2.Point {
  let (_, si, ti) = self.face_si_ti()
  @r2.Point::new(st_to_uv(si_ti_to_st(si)), st_to_uv(si_ti_to_st(ti)))
}

///|
fn ij_level_to_bound_uv(i : Int32, j : Int32, level : Int32) -> @r2.Rect {
  let cell_size = size_ij(level)
  let x_lo = i & -cell_size
  let y_lo = j & -cell_size
  @r2.Rect::new(
    @r1.Interval::new(
      st_to_uv(ij_to_st_min(x_lo)),
      st_to_uv(ij_to_st_min(x_lo + cell_size)),
    ),
    @r1.Interval::new(
      st_to_uv(ij_to_st_min(y_lo)),
      st_to_uv(ij_to_st_min(y_lo + cell_size)),
    ),
  )
}

///|
/// Bounds of this cell in (u, v)-space.
pub fn CellID::bound_uv(self : CellID) -> @r2.Rect {
  let (_, i, j, _) = self.face_ij_orientation()
  ij_level_to_bound_uv(i, j, self.level())
}

///|
/// Returns the 4 distinct edge-adjacent neighbors at the same level
/// (down, right, up, left in face UV space).
pub fn CellID::edge_neighbors(self : CellID) -> FixedArray[CellID] {
  let level = self.level()
  let size = size_ij(level)
  let (f, i, j, _) = self.face_ij_orientation()
  [
    cell_id_from_face_ij_wrap(f, i, j - size).parent(level),
    cell_id_from_face_ij_wrap(f, i + size, j).parent(level),
    cell_id_from_face_ij_wrap(f, i, j + size).parent(level),
    cell_id_from_face_ij_wrap(f, i - size, j).parent(level),
  ]
}

///|
/// Returns the 3 or 4 cells at `level` sharing the closest vertex to this cell.
pub fn CellID::vertex_neighbors(self : CellID, level : Int32) -> Array[CellID] {
  let half_size = size_ij(level + 1)
  let size = half_size << 1
  let (f, i, j, _) = self.face_ij_orientation()
  let (ioffset, isame) = if (i & half_size) != 0 {
    (size, i + size < MAX_SIZE)
  } else {
    (-size, i - size >= 0)
  }
  let (joffset, jsame) = if (j & half_size) != 0 {
    (size, j + size < MAX_SIZE)
  } else {
    (-size, j - size >= 0)
  }
  let results : Array[CellID] = [
    self.parent(level),
    cell_id_from_face_ij_same(f, i + ioffset, j, isame).parent(level),
    cell_id_from_face_ij_same(f, i, j + joffset, jsame).parent(level),
  ]
  if isame || jsame {
    results.push(
      cell_id_from_face_ij_same(f, i + ioffset, j + joffset, isame && jsame).parent(
        level,
      ),
    )
  }
  results
}

///|
/// Returns all cells at `level` (>= self.level()) whose boundaries touch `self`.
pub fn CellID::all_neighbors(self : CellID, level : Int32) -> Array[CellID] {
  if level < self.level() || level > MAX_LEVEL {
    return []
  }
  let (face, ri, rj, _) = self.face_ij_orientation()
  let size = size_ij(self.level())
  let i = ri & -size
  let j = rj & -size
  let nbr_size = size_ij(level)
  let neighbors : Array[CellID] = []
  let mut k = -nbr_size
  for ;; {
    let same_face = if k < 0 {
      j + k >= 0
    } else if k >= size {
      j + k < MAX_SIZE
    } else {
      neighbors.push(
        cell_id_from_face_ij_same(face, i + k, j - nbr_size, j - size >= 0).parent(
          level,
        ),
      )
      neighbors.push(
        cell_id_from_face_ij_same(face, i + k, j + size, j + size < MAX_SIZE).parent(
          level,
        ),
      )
      true
    }
    neighbors.push(
      cell_id_from_face_ij_same(
        face,
        i - nbr_size,
        j + k,
        same_face && i - size >= 0,
      ).parent(level),
    )
    neighbors.push(
      cell_id_from_face_ij_same(
        face,
        i + size,
        j + k,
        same_face && i + size < MAX_SIZE,
      ).parent(level),
    )
    if k >= size {
      break
    }
    k += nbr_size
  }
  neighbors
}

///|
/// Returns the largest cell with the same `range_min` such that `range_max < limit.range_min`.
pub fn CellID::max_tile(self : CellID, limit : CellID) -> CellID {
  let start = self.range_min()
  if start >= limit.range_min() {
    return limit
  }
  let mut ci = self
  if ci.range_max() >= limit {
    for ;; {
      ci = ci.children()[0]
      if ci.range_max() < limit {
        break
      }
    }
    return ci
  }
  while !ci.is_face() {
    let parent = ci.immediate_parent()
    if parent.range_min() != start || parent.range_max() >= limit {
      break
    }
    ci = parent
  }
  ci
}

///|
/// Formats the cell as `"face/child1child2..."` (e.g. `"4/0123"`).
pub impl Show for CellID with fn output(self, logger) {
  if !self.is_valid() {
    logger.write_string("Invalid: \{self.to_token()}")
    return
  }
  let digits : FixedArray[Char] = ['0', '1', '2', '3', '4', '5']
  logger.write_char(digits[self.face()])
  logger.write_char('/')
  let lvl = self.level()
  for k = 1; k <= lvl; k = k + 1 {
    logger.write_char(digits[self.child_position(k)])
  }
}
