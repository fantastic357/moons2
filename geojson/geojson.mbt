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
// Original MoonS2 RFC 7946 GeoJSON interoperability module.

///|
/// Structured error type for RFC 7946 GeoJSON parsing and conversion.
#derive(Eq, Debug)
pub suberror GeoJsonError {
  InvalidJson(String)
  MissingField(String)
  InvalidType(String)
  UnsupportedGeometry(String)
  InvalidCoordinates(String)
  InvalidRing(String)
}

///|
pub impl Show for GeoJsonError with fn output(self, logger) {
  match self {
    InvalidJson(m) => logger.write_string("InvalidJson: \{m}")
    MissingField(f) => logger.write_string("MissingField: \{f}")
    InvalidType(m) => logger.write_string("InvalidType: \{m}")
    UnsupportedGeometry(t) => logger.write_string("UnsupportedGeometry: \{t}")
    InvalidCoordinates(m) => logger.write_string("InvalidCoordinates: \{m}")
    InvalidRing(m) => logger.write_string("InvalidRing: \{m}")
  }
}

///|
pub fn GeoJsonError::to_string(self : GeoJsonError) -> String {
  Show::to_string(self)
}

///|
/// Decoded S2 geometry from a GeoJSON Geometry object.
pub enum GeoGeometry {
  Point(@s2.LatLng)
  LineString(@s2.Polyline)
  Polygon(@s2.Polygon)
  MultiPolygon(Array[@s2.Polygon])
  GeometryCollection(Array[GeoGeometry])
}

///|
/// Decoded GeoJSON Feature containing S2 geometry and JSON properties.
pub(all) struct GeoFeature {
  geometry : GeoGeometry
  properties : Map[String, Json]
  id : String?
}

///|
/// Top-level GeoJSON document representation.
pub enum GeoDocument {
  Geometry(GeoGeometry)
  Feature(GeoFeature)
  FeatureCollection(Array[GeoFeature])
}

///|
fn get_string_field(
  obj : Map[String, Json],
  key : String,
) -> String raise GeoJsonError {
  match obj.get(key) {
    None => raise MissingField(key)
    Some(Json::String(s)) => s
    Some(_) => raise InvalidType("field '\{key}' must be a string")
  }
}

///|
fn parse_position(j : Json) -> @s2.LatLng raise GeoJsonError {
  match j {
    Json::Array(arr) => {
      if arr.length() < 2 {
        raise InvalidCoordinates(
          "position must have at least [lng, lat], got \{arr.length()}",
        )
      }
      let lng = match arr[0] {
        Json::Number(v, ..) => v
        _ => raise InvalidCoordinates("longitude must be a number")
      }
      let lat = match arr[1] {
        Json::Number(v, ..) => v
        _ => raise InvalidCoordinates("latitude must be a number")
      }
      if lng.is_nan() ||
        lat.is_nan() ||
        lng.is_inf() ||
        lat.is_inf() ||
        lat < -90.0 ||
        lat > 90.0 ||
        lng < -180.0 ||
        lng > 180.0 {
        raise InvalidCoordinates(
          "coordinates out of valid WGS84 range: lng=\{lng}, lat=\{lat}",
        )
      }
      @s2.LatLng::from_degrees(lat, lng)
    }
    _ => raise InvalidCoordinates("position must be a JSON array")
  }
}

///|
fn parse_position_array(j : Json) -> Array[@s2.LatLng] raise GeoJsonError {
  match j {
    Json::Array(arr) => {
      let out : Array[@s2.LatLng] = Array(capacity=arr.length())
      for item in arr {
        out.push(parse_position(item))
      }
      out
    }
    _ => raise InvalidCoordinates("coordinate sequence must be an array")
  }
}

///|
fn parse_linear_ring(j : Json) -> @s2.Loop raise GeoJsonError {
  let coords = parse_position_array(j)
  // RFC 7946 Section 3.1.6: linear ring must have >= 4 positions with first == last.
  if coords.length() < 4 {
    raise InvalidRing(
      "GeoJSON linear ring requires at least 4 positions (got \{coords.length()})",
    )
  }
  let first = coords[0]
  let last = coords[coords.length() - 1]
  let limit = if first.approx_equal(last, max_error=1.0e-12) {
    coords.length() - 1
  } else {
    raise InvalidRing("GeoJSON linear ring must be closed (first == last)")
  }
  if limit < 3 {
    raise InvalidRing("linear ring must have at least 3 distinct vertices")
  }
  let pts : Array[@s2.Point] = Array(capacity=limit)
  for i in 0..<limit {
    let p = coords[i].to_point()
    if !pts.is_empty() && pts[pts.length() - 1] == p {
      continue
    }
    pts.push(p)
  }
  if pts.length() < 3 {
    raise InvalidRing("linear ring collapsed to fewer than 3 distinct vertices")
  }
  @s2.Loop::from_points(pts)
}

///|
fn parse_polygon_coords(j : Json) -> @s2.Polygon raise GeoJsonError {
  match j {
    Json::Array(rings) => {
      if rings.is_empty() {
        return @s2.Polygon::empty()
      }
      let loops : Array[@s2.Loop] = Array(capacity=rings.length())
      for r in rings {
        loops.push(parse_linear_ring(r))
      }
      @s2.Polygon::from_oriented_loops(loops)
    }
    _ =>
      raise InvalidCoordinates("Polygon coordinates must be an array of rings")
  }
}

///|
/// Decodes a GeoJSON Geometry `Json` value into a `GeoGeometry`.
pub fn geometry_from_json(j : Json) -> GeoGeometry raise GeoJsonError {
  let obj = match j {
    Json::Object(m) => m
    _ => raise InvalidType("GeoJSON geometry must be a JSON object")
  }
  let gtype = get_string_field(obj, "type")
  match gtype {
    "Point" =>
      match obj.get("coordinates") {
        None => raise MissingField("coordinates")
        Some(c) => Point(parse_position(c))
      }
    "LineString" =>
      match obj.get("coordinates") {
        None => raise MissingField("coordinates")
        Some(c) => {
          let lls = parse_position_array(c)
          if lls.length() < 2 {
            raise InvalidCoordinates("LineString requires at least 2 positions")
          }
          LineString(@s2.Polyline::from_lat_lngs(lls))
        }
      }
    "Polygon" =>
      match obj.get("coordinates") {
        None => raise MissingField("coordinates")
        Some(c) => Polygon(parse_polygon_coords(c))
      }
    "MultiPolygon" =>
      match obj.get("coordinates") {
        None => raise MissingField("coordinates")
        Some(Json::Array(poly_arr)) => {
          let polys : Array[@s2.Polygon] = Array(capacity=poly_arr.length())
          for p_json in poly_arr {
            polys.push(parse_polygon_coords(p_json))
          }
          MultiPolygon(polys)
        }
        Some(_) =>
          raise InvalidCoordinates(
            "MultiPolygon coordinates must be an array of polygons",
          )
      }
    "GeometryCollection" =>
      match obj.get("geometries") {
        None => raise MissingField("geometries")
        Some(Json::Array(arr)) => {
          let out : Array[GeoGeometry] = Array(capacity=arr.length())
          for item in arr {
            out.push(geometry_from_json(item))
          }
          GeometryCollection(out)
        }
        Some(_) => raise InvalidType("geometries must be a JSON array")
      }
    _ => raise UnsupportedGeometry(gtype)
  }
}

///|
fn feature_from_json(j : Json) -> GeoFeature raise GeoJsonError {
  let obj = match j {
    Json::Object(m) => m
    _ => raise InvalidType("Feature must be a JSON object")
  }
  let ftype = get_string_field(obj, "type")
  if ftype != "Feature" {
    raise InvalidType("expected type 'Feature', got '\{ftype}'")
  }
  let geom = match obj.get("geometry") {
    None | Some(Json::Null) => raise MissingField("geometry")
    Some(g) => geometry_from_json(g)
  }
  let props : Map[String, Json] = match obj.get("properties") {
    Some(Json::Object(m)) => m
    _ => Map([])
  }
  let id : String? = match obj.get("id") {
    Some(Json::String(s)) => Some(s)
    Some(Json::Number(n, ..)) => Some(n.to_string())
    _ => None
  }
  { geometry: geom, properties: props, id, }
}

///|
/// Decodes any RFC 7946 GeoJSON `Json` value (`Geometry`, `Feature`, or `FeatureCollection`).
pub fn document_from_json(j : Json) -> GeoDocument raise GeoJsonError {
  let obj = match j {
    Json::Object(m) => m
    _ => raise InvalidType("GeoJSON document must be a JSON object")
  }
  let dtype = get_string_field(obj, "type")
  match dtype {
    "Feature" => Feature(feature_from_json(j))
    "FeatureCollection" =>
      match obj.get("features") {
        None => raise MissingField("features")
        Some(Json::Array(arr)) => {
          let out : Array[GeoFeature] = Array(capacity=arr.length())
          for item in arr {
            out.push(feature_from_json(item))
          }
          FeatureCollection(out)
        }
        Some(_) => raise InvalidType("features must be a JSON array")
      }
    _ => Geometry(geometry_from_json(j))
  }
}

///|
/// Parses a GeoJSON string into a `GeoDocument`.
pub fn parse(text : String) -> GeoDocument raise GeoJsonError {
  let j = @json.parse(text) catch { e => raise InvalidJson(e.to_string()) }
  document_from_json(j)
}

///|
/// Parses a GeoJSON string as a `GeoGeometry` (unwrapping a `Feature` if given).
pub fn parse_geometry(text : String) -> GeoGeometry raise GeoJsonError {
  match parse(text) {
    Geometry(g) => g
    Feature(f) => f.geometry
    FeatureCollection(_) =>
      raise InvalidType("expected Geometry or Feature, got FeatureCollection")
  }
}

///|
/// Parses a GeoJSON string representing a `Polygon` (or `Feature` wrapping a `Polygon`)
/// into an S2 `@s2.Polygon`.
pub fn parse_polygon(text : String) -> @s2.Polygon raise GeoJsonError {
  match parse_geometry(text) {
    Polygon(p) => p
    MultiPolygon(ps) =>
      if ps.length() == 1 {
        ps[0]
      } else {
        let all_loops : Array[@s2.Loop] = []
        for poly in ps {
          for l in poly.loops() {
            all_loops.push(l)
          }
        }
        @s2.Polygon::from_loops(all_loops)
      }
    _ => raise InvalidType("expected GeoJSON Polygon or MultiPolygon")
  }
}

///|
/// Parses a GeoJSON string representing a `LineString` into an S2 `@s2.Polyline`.
pub fn parse_polyline(text : String) -> @s2.Polyline raise GeoJsonError {
  match parse_geometry(text) {
    LineString(pl) => pl
    _ => raise InvalidType("expected GeoJSON LineString")
  }
}

///|
/// Parses a GeoJSON string representing a `Point` into an S2 `@s2.LatLng`.
pub fn parse_lat_lng(text : String) -> @s2.LatLng raise GeoJsonError {
  match parse_geometry(text) {
    Point(ll) => ll
    _ => raise InvalidType("expected GeoJSON Point")
  }
}

///|
fn pos_json(ll : @s2.LatLng) -> Json {
  Json::array([Json::number(ll.lng.degrees()), Json::number(ll.lat.degrees())])
}

///|
/// Serializes a `@s2.LatLng` as an RFC 7946 GeoJSON `Point` object.
pub fn lat_lng_to_json(ll : @s2.LatLng) -> Json {
  let m : Map[String, Json] = Map([])
  m["type"] = Json::string("Point")
  m["coordinates"] = pos_json(ll)
  Json::object(m)
}

///|
/// Serializes a unit `@s2.Point` as an RFC 7946 GeoJSON `Point` object.
pub fn point_to_json(p : @s2.Point) -> Json {
  lat_lng_to_json(@s2.LatLng::from_point(p))
}

///|
/// Serializes a `@s2.Polyline` as an RFC 7946 GeoJSON `LineString` object.
pub fn polyline_to_json(pl : @s2.Polyline) -> Json {
  let coords : Array[Json] = Array(capacity=pl.num_vertices())
  for v in pl.vertices() {
    coords.push(pos_json(@s2.LatLng::from_point(v)))
  }
  let m : Map[String, Json] = Map([])
  m["type"] = Json::string("LineString")
  m["coordinates"] = Json::array(coords)
  Json::object(m)
}

///|
fn loop_ring_json(l : @s2.Loop, reverse : Bool) -> Json {
  let n = l.num_vertices()
  if l.is_empty_or_full() || n < 3 {
    return Json::array([])
  }
  let coords : Array[Json] = Array(capacity=n + 1)
  if reverse {
    for i = n - 1; i >= 0; i = i - 1 {
      coords.push(pos_json(@s2.LatLng::from_point(l.vertex(i))))
    }
    coords.push(pos_json(@s2.LatLng::from_point(l.vertex(n - 1))))
  } else {
    for i in 0..<n {
      coords.push(pos_json(@s2.LatLng::from_point(l.vertex(i))))
    }
    coords.push(pos_json(@s2.LatLng::from_point(l.vertex(0))))
  }
  Json::array(coords)
}

///|
/// Serializes a single `@s2.Loop` as an RFC 7946 GeoJSON `Polygon` object.
pub fn loop_to_json(l : @s2.Loop) -> Json {
  let m : Map[String, Json] = Map([])
  m["type"] = Json::string("Polygon")
  m["coordinates"] = if l.is_empty_or_full() {
    Json::array([])
  } else {
    Json::array([loop_ring_json(l, false)])
  }
  Json::object(m)
}

///|
/// Serializes a `@s2.Polygon` as an RFC 7946 GeoJSON `Polygon` (or `MultiPolygon`
/// if multiple shells exist), obeying RFC 7946 winding (CCW shells, CW holes).
pub fn polygon_to_json(poly : @s2.Polygon) -> Json {
  let shells : Array[Array[Json]] = []
  let n = poly.num_loops()
  for i in 0..<n {
    let l = poly.loop_at(i)
    if !l.is_hole() {
      let rings : Array[Json] = [loop_ring_json(l, false)]
      let last = poly.last_descendant(i)
      for j in (i + 1)..<=last {
        let child = poly.loop_at(j)
        if child.depth() == l.depth() + 1 {
          // Holes in RFC 7946 must be clockwise; S2 loops are stored CCW.
          rings.push(loop_ring_json(child, true))
        }
      }
      shells.push(rings)
    }
  }
  let m : Map[String, Json] = Map([])
  if shells.length() <= 1 {
    m["type"] = Json::string("Polygon")
    m["coordinates"] = if shells.is_empty() {
      Json::array([])
    } else {
      Json::array(shells[0])
    }
  } else {
    m["type"] = Json::string("MultiPolygon")
    let multi : Array[Json] = Array(capacity=shells.length())
    for s in shells {
      multi.push(Json::array(s))
    }
    m["coordinates"] = Json::array(multi)
  }
  Json::object(m)
}

///|
/// Serializes an S2 `@s2.Cell` as a GeoJSON `Feature` with cell metadata properties.
pub fn cell_to_feature_json(cell : @s2.Cell) -> Json {
  let ring : Array[Json] = Array(capacity=5)
  for k in 0..<4 {
    ring.push(pos_json(@s2.LatLng::from_point(cell.vertex(k))))
  }
  ring.push(pos_json(@s2.LatLng::from_point(cell.vertex(0))))
  let geom : Map[String, Json] = Map([])
  geom["type"] = Json::string("Polygon")
  geom["coordinates"] = Json::array([Json::array(ring)])
  let props : Map[String, Json] = Map([])
  props["token"] = Json::string(cell.id().to_token())
  props["cell_id"] = Json::string(cell.id().raw().to_string())
  props["face"] = Json::number(cell.face().to_double())
  props["level"] = Json::number(cell.level().to_double())
  props["area_sr"] = Json::number(cell.exact_area())
  let feat : Map[String, Json] = Map([])
  feat["type"] = Json::string("Feature")
  feat["geometry"] = Json::object(geom)
  feat["properties"] = Json::object(props)
  Json::object(feat)
}

///|
/// Serializes a `@s2.CellUnion` as an RFC 7946 GeoJSON `FeatureCollection` of cell features.
pub fn cell_union_to_feature_collection(cu : @s2.CellUnion) -> Json {
  let ids = cu.ids()
  let feats : Array[Json] = Array(capacity=ids.length())
  for cid in ids {
    feats.push(cell_to_feature_json(@s2.Cell::from_cell_id(cid)))
  }
  let fc : Map[String, Json] = Map([])
  fc["type"] = Json::string("FeatureCollection")
  fc["features"] = Json::array(feats)
  Json::object(fc)
}

///|
fn rect_ring(
  lat_lo : Double,
  lng_lo : Double,
  lat_hi : Double,
  lng_hi : Double,
) -> Json {
  Json::array([
    Json::array([Json::number(lng_lo), Json::number(lat_lo)]),
    Json::array([Json::number(lng_hi), Json::number(lat_lo)]),
    Json::array([Json::number(lng_hi), Json::number(lat_hi)]),
    Json::array([Json::number(lng_lo), Json::number(lat_hi)]),
    Json::array([Json::number(lng_lo), Json::number(lat_lo)]),
  ])
}

///|
/// Serializes an S2 `@s2.Rect` as a GeoJSON `Feature`, automatically splitting
/// antimeridian-crossing rectangles into an RFC 7946 compliant `MultiPolygon`.
pub fn rect_to_feature_json(r : @s2.Rect) -> Json {
  let lat_lo = @s1.Angle::from_radians(r.lat.lo).degrees()
  let lat_hi = @s1.Angle::from_radians(r.lat.hi).degrees()
  let lng_lo = @s1.Angle::from_radians(r.lng.lo).degrees()
  let lng_hi = @s1.Angle::from_radians(r.lng.hi).degrees()
  let geom : Map[String, Json] = Map([])
  if r.lng.is_inverted() {
    geom["type"] = Json::string("MultiPolygon")
    geom["coordinates"] = Json::array([
      Json::array([rect_ring(lat_lo, lng_lo, lat_hi, 180.0)]),
      Json::array([rect_ring(lat_lo, -180.0, lat_hi, lng_hi)]),
    ])
  } else {
    geom["type"] = Json::string("Polygon")
    geom["coordinates"] = Json::array([
      rect_ring(lat_lo, lng_lo, lat_hi, lng_hi),
    ])
  }
  let props : Map[String, Json] = Map([])
  props["area_sr"] = Json::number(r.area())
  props["antimeridian"] = Json::boolean(r.lng.is_inverted())
  let feat : Map[String, Json] = Map([])
  feat["type"] = Json::string("Feature")
  feat["geometry"] = Json::object(geom)
  feat["properties"] = Json::object(props)
  Json::object(feat)
}

///|
/// Serializes an S2 `@s2.Cap` as an approximated GeoJSON `Feature` polygon.
pub fn cap_to_feature_json(cap : @s2.Cap, segments~ : Int32 = 48) -> Json {
  let n = if segments < 8 { 8 } else { segments }
  let approx_loop = @s2.Loop::regular_loop(cap.center(), cap.radius(), n)
  let props : Map[String, Json] = Map([])
  props["radius_deg"] = Json::number(cap.radius().degrees())
  props["area_sr"] = Json::number(cap.area())
  let feat : Map[String, Json] = Map([])
  feat["type"] = Json::string("Feature")
  feat["geometry"] = loop_to_json(approx_loop)
  feat["properties"] = Json::object(props)
  Json::object(feat)
}

///|
/// Encodes a GeoJSON `Json` value to a compact JSON string.
pub fn to_geojson_string(j : Json) -> String {
  j.stringify()
}
