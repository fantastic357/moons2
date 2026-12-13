// Copyright 2026 fantastic357. All rights reserved.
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
// MoonS2 root facade package: re-exports core S2 spherical geometry,
// 64-bit Hilbert spatial indexing, and RFC 7946 GeoJSON interop.

///|
pub using @s1 {type Angle, type ChordAngle}

///|
pub using @s2 {
  type Point,
  type LatLng,
  type CellID,
  type Cell,
  type Cap,
  type Rect,
  type CellUnion,
  type Loop,
  type Polyline,
  type Polygon,
  type RegionCoverer,
  type CellIndex,
  type Direction,
  type Crossing,
  type Metric,
  type S2Error,
  trait Region,
}

///|
pub using @geojson {
  type GeoJsonError,
  type GeoGeometry,
  type GeoFeature,
  type GeoDocument,
}

///|
/// Mean radius of Earth in kilometers used by S2 (`6371.01 km`).
pub const EARTH_RADIUS_KM : Double = @s2.EARTH_RADIUS_KM

///|
/// Maximum S2 Hilbert subdivision level (`30`, sub-centimeter resolution on Earth).
pub const MAX_LEVEL : Int32 = @s2.MAX_LEVEL

///|
/// Constructs a `LatLng` from latitude and longitude in degrees.
pub fn lat_lng_degrees(lat_deg : Double, lng_deg : Double) -> LatLng {
  @s2.LatLng::from_degrees(lat_deg, lng_deg)
}

///|
/// Constructs a unit sphere `Point` from latitude and longitude in degrees.
pub fn point_from_degrees(lat_deg : Double, lng_deg : Double) -> Point {
  @s2.LatLng::from_degrees(lat_deg, lng_deg).to_point()
}

///|
/// Computes the S2 `CellID` containing `(lat_deg, lng_deg)` at `level` (default `30`).
pub fn cell_id_from_degrees(
  lat_deg : Double,
  lng_deg : Double,
  level~ : Int32 = MAX_LEVEL,
) -> CellID {
  let leaf = @s2.CellID::from_lat_lng(
    @s2.LatLng::from_degrees(lat_deg, lng_deg),
  )
  let clamped = if level < 0 {
    0
  } else if level > MAX_LEVEL {
    MAX_LEVEL
  } else {
    level
  }
  leaf.parent(clamped)
}

///|
/// Decodes a canonical S2 hex token (e.g. `"8085809e8e8d8c61"`) into a `CellID`.
pub fn cell_id_from_token(token : String) -> CellID {
  @s2.CellID::from_token(token)
}

///|
/// Constructs a spherical `Cap` centered at `(lat_deg, lng_deg)` with radius in kilometers.
pub fn cap_from_degrees_km(
  lat_deg : Double,
  lng_deg : Double,
  radius_km : Double,
) -> Cap {
  let center = point_from_degrees(lat_deg, lng_deg)
  let angle = @s1.Angle::from_radians(radius_km / EARTH_RADIUS_KM)
  @s2.Cap::from_center_angle(center, angle)
}

///|
/// Constructs an antimeridian-safe geographic `Rect` from degree bounds.
pub fn rect_from_degrees(
  lo_lat : Double,
  lo_lng : Double,
  hi_lat : Double,
  hi_lng : Double,
) -> Rect {
  @s2.Rect::from_degrees(lo_lat, lo_lng, hi_lat, hi_lng)
}

///|
/// Computes the great-circle surface distance in kilometers between two `(lat, lng)` points.
pub fn distance_km(
  lat1 : Double,
  lng1 : Double,
  lat2 : Double,
  lng2 : Double,
) -> Double {
  lat_lng_degrees(lat1, lng1).distance_km(lat_lng_degrees(lat2, lng2))
}

///|
/// Computes an outer S2 `CellUnion` covering any `Region` (`Cap`, `Rect`, `Loop`, `Polygon`, ...).
pub fn[R : Region] cover_region(
  region : R,
  min_level~ : Int32 = 0,
  max_level~ : Int32 = MAX_LEVEL,
  level_mod~ : Int32 = 1,
  max_cells~ : Int32 = 8,
) -> CellUnion {
  @s2.RegionCoverer::new(min_level~, max_level~, level_mod~, max_cells~).covering(
    region,
  )
}

///|
/// Computes an interior S2 `CellUnion` strictly contained inside any `Region`.
pub fn[R : Region] interior_cover_region(
  region : R,
  min_level~ : Int32 = 0,
  max_level~ : Int32 = MAX_LEVEL,
  level_mod~ : Int32 = 1,
  max_cells~ : Int32 = 8,
) -> CellUnion {
  @s2.RegionCoverer::new(min_level~, max_level~, level_mod~, max_cells~).interior_covering(
    region,
  )
}

///|
/// Parses any RFC 7946 GeoJSON document string (`Geometry`, `Feature`, or `FeatureCollection`).
pub fn parse_geojson(text : String) -> GeoDocument raise GeoJsonError {
  @geojson.parse(text)
}

///|
/// Parses an RFC 7946 GeoJSON `Polygon` or `Feature` into an S2 `Polygon`.
pub fn parse_geojson_polygon(text : String) -> Polygon raise GeoJsonError {
  @geojson.parse_polygon(text)
}

///|
/// Exports an S2 `CellUnion` as an RFC 7946 GeoJSON `FeatureCollection` string.
pub fn cell_union_to_geojson(cu : CellUnion) -> String {
  @geojson.to_geojson_string(@geojson.cell_union_to_feature_collection(cu))
}

///|
/// Re-exports `r1.Interval::new` helper touchpoint for workspace package completeness.
pub fn r1_interval(lo : Double, hi : Double) -> @r1.Interval {
  @r1.Interval::new(lo, hi)
}

///|
/// Re-exports `r2.Point::new` helper touchpoint.
pub fn r2_point(x : Double, y : Double) -> @r2.Point {
  @r2.Point::new(x, y)
}

///|
/// Re-exports `r3.Vector::new` helper touchpoint.
pub fn r3_vector(x : Double, y : Double, z : Double) -> @r3.Vector {
  @r3.Vector::new(x, y, z)
}
