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
test "GeoJSON Point, LineString, and Polygon with hole round-trip" {
  // RFC 7946 Point: [lng, lat]
  let pt_json = "{\"type\":\"Point\",\"coordinates\":[-122.4194,37.7749]}"
  let ll = @geojson.parse_lat_lng(pt_json)
  assert_true((ll.lat.degrees() - 37.7749).abs() < 1.0e-12)
  assert_true((ll.lng.degrees() - -122.4194).abs() < 1.0e-12)
  let pt_out = @geojson.to_geojson_string(@geojson.lat_lng_to_json(ll))
  let ll2 = @geojson.parse_lat_lng(pt_out)
  assert_true(ll.approx_equal(ll2, max_error=1.0e-12))
  // LineString
  let ls_json = "{\"type\":\"LineString\",\"coordinates\":[[0,0],[5,0],[10,0]]}"
  let pl = @geojson.parse_polyline(ls_json)
  assert_eq(pl.num_vertices(), 3)
  assert_true((pl.length().degrees() - 10.0).abs() < 1.0e-11)
  // Polygon with CCW outer shell and CW inner hole (RFC 7946 winding)
  let poly_json = "{\"type\":\"Feature\",\"id\":\"zone-1\",\"properties\":{\"name\":\"square-hole\"},\"geometry\":{\"type\":\"Polygon\",\"coordinates\":[[[0,0],[10,0],[10,10],[0,10],[0,0]],[[3,3],[3,7],[7,7],[7,3],[3,3]]]}}"
  let poly = @geojson.parse_polygon(poly_json)
  poly.validate()
  assert_eq(poly.num_loops(), 2)
  assert_false(poly.loop_at(0).is_hole())
  assert_true(poly.loop_at(1).is_hole())
  // Inside shell, outside hole -> true; inside hole -> false
  assert_true(
    poly.contains_point(@s2.LatLng::from_degrees(1.5, 1.5).to_point()),
  )
  assert_false(
    poly.contains_point(@s2.LatLng::from_degrees(5.0, 5.0).to_point()),
  )
  // Serialize back to GeoJSON and re-parse -> preserves containment and area!
  let re_str = @geojson.to_geojson_string(@geojson.polygon_to_json(poly))
  let poly2 = @geojson.parse_polygon(re_str)
  assert_true((poly.area() - poly2.area()).abs() < 1.0e-11)
  assert_true(
    poly2.contains_point(@s2.LatLng::from_degrees(1.5, 1.5).to_point()),
  )
  assert_false(
    poly2.contains_point(@s2.LatLng::from_degrees(5.0, 5.0).to_point()),
  )
}

///|
test "GeoJSON FeatureCollection, CellUnion export, and antimeridian Rect split" {
  // CellUnion -> FeatureCollection
  let sf = @s2.LatLng::from_degrees(37.7749, -122.4194).to_point()
  let cap = @s2.Cap::from_center_angle(sf, @s1.Angle::from_degrees(0.2))
  let cu = @s2.RegionCoverer::new(min_level=8, max_level=12, max_cells=6).covering(
    cap,
  )
  let fc_str = @geojson.to_geojson_string(
    @geojson.cell_union_to_feature_collection(cu),
  )
  match @geojson.parse(fc_str) {
    @geojson.FeatureCollection(feats) => {
      assert_eq(feats.length(), cu.length())
      assert_true(feats[0].properties.contains("token"))
      assert_true(feats[0].properties.contains("level"))
    }
    _ => fail("expected FeatureCollection")
  }
  // Antimeridian Rect exports as MultiPolygon Feature
  let pacific = @s2.Rect::from_degrees(-10.0, 170.0, 10.0, -170.0)
  let rect_str = @geojson.to_geojson_string(
    @geojson.rect_to_feature_json(pacific),
  )
  match @geojson.parse_geometry(rect_str) {
    @geojson.MultiPolygon(polys) => assert_eq(polys.length(), 2)
    _ => fail("expected MultiPolygon split for antimeridian rect")
  }
}

///|
test "GeoJSON rejects malformed JSON, out-of-range coords, and unclosed rings" {
  let mut err_count = 0
  // Bad JSON
  try {
    let _ = @geojson.parse("{not json")
  } catch {
    @geojson.InvalidJson(_) => err_count += 1
    _ => ()
  }
  // Out-of-range latitude (95 deg)
  try {
    let _ = @geojson.parse_lat_lng(
      "{\"type\":\"Point\",\"coordinates\":[0,95]}",
    )
  } catch {
    @geojson.InvalidCoordinates(_) => err_count += 1
    _ => ()
  }
  // Unclosed ring
  try {
    let _ = @geojson.parse_polygon(
      "{\"type\":\"Polygon\",\"coordinates\":[[[0,0],[1,0],[1,1],[0,1]]]}",
    )
  } catch {
    @geojson.InvalidRing(_) => err_count += 1
    _ => ()
  }
  assert_eq(err_count, 3)
}
