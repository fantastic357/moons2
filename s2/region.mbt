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
// Ported and adapted from github.com/golang/geo/s2/region.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
/// A two-dimensional (or lower-dimensional) region on the unit sphere S^2
/// that supports conservative bounds and cell containment/intersection tests.
pub(open) trait Region {
  fn cap_bound(Self) -> Cap
  fn rect_bound(Self) -> Rect
  fn contains_cell(Self, Cell) -> Bool
  fn intersects_cell(Self, Cell) -> Bool
  fn contains_point(Self, Point) -> Bool
  fn cell_union_bound(Self) -> Array[CellID]
}

///|
pub fn Point::cap_bound(self : Point) -> Cap {
  Cap::from_point(self)
}

///|
pub fn Point::rect_bound(self : Point) -> Rect {
  Rect::from_lat_lng(LatLng::from_point(self))
}

///|
pub fn Point::contains_cell(self : Point, cell : Cell) -> Bool {
  ignore(self)
  ignore(cell)
  false
}

///|
pub fn Point::intersects_cell(self : Point, cell : Cell) -> Bool {
  cell.contains_point(self)
}

///|
pub fn Point::contains_point(self : Point, other : Point) -> Bool {
  self == other
}

///|
pub fn Point::cell_union_bound(self : Point) -> Array[CellID] {
  self.cap_bound().cell_union_bound()
}

///|
pub impl Region for Point with fn cap_bound(self) {
  self.cap_bound()
}

///|
pub impl Region for Point with fn rect_bound(self) {
  self.rect_bound()
}

///|
pub impl Region for Point with fn contains_cell(self, cell) {
  self.contains_cell(cell)
}

///|
pub impl Region for Point with fn intersects_cell(self, cell) {
  self.intersects_cell(cell)
}

///|
pub impl Region for Point with fn contains_point(self, p) {
  self.contains_point(p)
}

///|
pub impl Region for Point with fn cell_union_bound(self) {
  self.cell_union_bound()
}

///|
pub impl Region for Cell with fn cap_bound(self) {
  self.cap_bound()
}

///|
pub impl Region for Cell with fn rect_bound(self) {
  self.rect_bound()
}

///|
pub impl Region for Cell with fn contains_cell(self, cell) {
  self.contains_cell(cell)
}

///|
pub impl Region for Cell with fn intersects_cell(self, cell) {
  self.intersects_cell(cell)
}

///|
pub impl Region for Cell with fn contains_point(self, p) {
  self.contains_point(p)
}

///|
pub impl Region for Cell with fn cell_union_bound(self) {
  self.cell_union_bound()
}

///|
pub impl Region for Cap with fn cap_bound(self) {
  self.cap_bound()
}

///|
pub impl Region for Cap with fn rect_bound(self) {
  self.rect_bound()
}

///|
pub impl Region for Cap with fn contains_cell(self, cell) {
  self.contains_cell(cell)
}

///|
pub impl Region for Cap with fn intersects_cell(self, cell) {
  self.intersects_cell(cell)
}

///|
pub impl Region for Cap with fn contains_point(self, p) {
  self.contains_point(p)
}

///|
pub impl Region for Cap with fn cell_union_bound(self) {
  self.cell_union_bound()
}

///|
pub impl Region for Rect with fn cap_bound(self) {
  self.cap_bound()
}

///|
pub impl Region for Rect with fn rect_bound(self) {
  self.rect_bound()
}

///|
pub impl Region for Rect with fn contains_cell(self, cell) {
  self.contains_cell(cell)
}

///|
pub impl Region for Rect with fn intersects_cell(self, cell) {
  self.intersects_cell(cell)
}

///|
pub impl Region for Rect with fn contains_point(self, p) {
  self.contains_point(p)
}

///|
pub impl Region for Rect with fn cell_union_bound(self) {
  self.cell_union_bound()
}

///|
pub impl Region for CellUnion with fn cap_bound(self) {
  self.cap_bound()
}

///|
pub impl Region for CellUnion with fn rect_bound(self) {
  self.rect_bound()
}

///|
pub impl Region for CellUnion with fn contains_cell(self, cell) {
  self.contains_cell(cell)
}

///|
pub impl Region for CellUnion with fn intersects_cell(self, cell) {
  self.intersects_cell(cell)
}

///|
pub impl Region for CellUnion with fn contains_point(self, p) {
  self.contains_point(p)
}

///|
pub impl Region for CellUnion with fn cell_union_bound(self) {
  self.cell_union_bound()
}

///|
pub impl Region for Loop with fn cap_bound(self) {
  self.cap_bound()
}

///|
pub impl Region for Loop with fn rect_bound(self) {
  self.rect_bound()
}

///|
pub impl Region for Loop with fn contains_cell(self, cell) {
  self.contains_cell(cell)
}

///|
pub impl Region for Loop with fn intersects_cell(self, cell) {
  self.intersects_cell(cell)
}

///|
pub impl Region for Loop with fn contains_point(self, p) {
  self.contains_point(p)
}

///|
pub impl Region for Loop with fn cell_union_bound(self) {
  self.cell_union_bound()
}

///|
pub impl Region for Polyline with fn cap_bound(self) {
  self.cap_bound()
}

///|
pub impl Region for Polyline with fn rect_bound(self) {
  self.rect_bound()
}

///|
pub impl Region for Polyline with fn contains_cell(self, cell) {
  self.contains_cell(cell)
}

///|
pub impl Region for Polyline with fn intersects_cell(self, cell) {
  self.intersects_cell(cell)
}

///|
pub impl Region for Polyline with fn contains_point(self, p) {
  self.contains_point(p)
}

///|
pub impl Region for Polyline with fn cell_union_bound(self) {
  self.cell_union_bound()
}

///|
pub impl Region for Polygon with fn cap_bound(self) {
  self.cap_bound()
}

///|
pub impl Region for Polygon with fn rect_bound(self) {
  self.rect_bound()
}

///|
pub impl Region for Polygon with fn contains_cell(self, cell) {
  self.contains_cell(cell)
}

///|
pub impl Region for Polygon with fn intersects_cell(self, cell) {
  self.intersects_cell(cell)
}

///|
pub impl Region for Polygon with fn contains_point(self, p) {
  self.contains_point(p)
}

///|
pub impl Region for Polygon with fn cell_union_bound(self) {
  self.cell_union_bound()
}
