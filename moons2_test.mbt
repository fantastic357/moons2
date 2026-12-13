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

///|
test "Root facade LBS radius search, antimeridian geofence, and GeoJSON export" {
  // Scenario 1: San Francisco 5 km radius search
  let sf_cid = @moons2.cell_id_from_degrees(37.7749, -122.4194)
  assert_eq(sf_cid.to_token(), "8085809e8e8d8c61")
  assert_eq(@moons2.cell_id_from_token("8085809e8e8d8c61"), sf_cid)
  let cap = @moons2.cap_from_degrees_km(37.7749, -122.4194, 5.0)
  let cov = @moons2.cover_region(cap, min_level=10, max_level=15, max_cells=12)
  assert_true(cov.length() > 0 && cov.length() <= 12)
  assert_true(cov.contains_cell_id(sf_cid))
  let geo = @moons2.cell_union_to_geojson(cov)
  assert_true(geo.contains("FeatureCollection"))
  assert_true(geo.contains("\"token\""))
  // Scenario 2: Antimeridian geofence across 180 deg meridian
  let pacific = @moons2.rect_from_degrees(-18.5, 177.0, -16.0, -178.0)
  let pac_cov = @moons2.cover_region(
    pacific,
    min_level=6,
    max_level=11,
    max_cells=10,
  )
  assert_true(pac_cov.contains_point(@moons2.point_from_degrees(-17.7, 179.9)))
  assert_true(pac_cov.contains_point(@moons2.point_from_degrees(-17.7, -179.5)))
  // Scenario 3: GeoJSON Polygon with hole -> CellIndex query
  let zone_json = "{\"type\":\"Polygon\",\"coordinates\":[[[120,30],[122,30],[122,32],[120,32],[120,30]],[[120.7,30.7],[120.7,31.3],[121.3,31.3],[121.3,30.7],[120.7,30.7]]]}"
  let poly = @moons2.parse_geojson_polygon(zone_json)
  let poly_cov = @moons2.cover_region(
    poly,
    min_level=6,
    max_level=12,
    max_cells=16,
  )
  let idx = @moons2.CellIndex::new()
  idx.add_cell_union(poly_cov, 42)
  idx.build()
  let inside_ring = @moons2.point_from_degrees(30.2, 120.2)
  assert_true(poly.contains_point(inside_ring))
  assert_eq(idx.intersecting_labels_for_point(inside_ring), [42])
  // Distance check SF -> Oakland (~13.4 km)
  let d = @moons2.distance_km(37.7749, -122.4194, 37.8044, -122.2712)
  assert_true(d > 12.0 && d < 15.0)
}
