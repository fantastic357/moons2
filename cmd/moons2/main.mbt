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
// Original MoonS2 CLI executable and differential oracle evaluation entrypoint.

///|
fn print_usage() -> Unit {
  println(
    "MoonS2 CLI — Pure MoonBit Google S2 Spherical Geometry & Spatial Indexing",
  )
  println("Usage:")
  println(
    "  moons2 cell <lat> <lng> [level]          Compute S2 CellID & geometry metadata",
  )
  println("  moons2 token <hex_token>                 Decode an S2 hex token")
  println(
    "  moons2 neighbors <token> [level]         List edge and vertex neighbors",
  )
  println("  moons2 distance <lat1> <lng1> <lat2> <lng2>")
  println(
    "                                           Great-circle distance between two points",
  )
  println(
    "  moons2 cover <json_spec>                 Compute outer/interior covering for Cap/Rect/Polygon",
  )
  println("  moons2 contains <polygon_geojson> <lat> <lng>")
  println(
    "                                           Test point-in-polygon & boundary distance",
  )
  println(
    "  moons2 geojson <tokens_csv>              Export S2 cell tokens as GeoJSON FeatureCollection",
  )
  println(
    "  moons2 demo                              Run 3 end-to-end spherical indexing scenarios",
  )
  println(
    "  moons2 bench [count]                     Run CellID & RegionCoverer benchmark",
  )
  println(
    "  moons2 oracle-eval <json_batch>          Evaluate batch queries for differential testing",
  )
}

///|
fn parse_double(s : String) -> Double? {
  try {
    match @json.parse(s) {
      Json::Number(v, ..) => Some(v)
      _ => None
    }
  } catch {
    _ => None
  }
}

///|
fn parse_int(s : String, fallback : Int32) -> Int32 {
  match parse_double(s) {
    Some(v) => v.to_int()
    None => fallback
  }
}

///|
fn json_num_field(
  obj : Map[String, Json],
  key : String,
  fallback : Double,
) -> Double {
  match obj.get(key) {
    Some(Json::Number(v, ..)) => v
    _ => fallback
  }
}

///|
fn json_int_field(
  obj : Map[String, Json],
  key : String,
  fallback : Int32,
) -> Int32 {
  match obj.get(key) {
    Some(Json::Number(v, ..)) => v.to_int()
    _ => fallback
  }
}

///|
fn json_bool_field(
  obj : Map[String, Json],
  key : String,
  fallback : Bool,
) -> Bool {
  match obj.get(key) {
    Some(Json::True) => true
    Some(Json::False) => false
    _ => fallback
  }
}

///|
fn json_str_field(
  obj : Map[String, Json],
  key : String,
  fallback : String,
) -> String {
  match obj.get(key) {
    Some(Json::String(s)) => s
    _ => fallback
  }
}

///|
fn cell_info_json(cid : @s2.CellID) -> Json {
  let m : Map[String, Json] = Map([])
  m["valid"] = Json::boolean(cid.is_valid())
  m["token"] = Json::string(cid.to_token())
  m["cell_id"] = Json::string(cid.raw().to_string())
  if cid.is_valid() {
    let cell = @s2.Cell::from_cell_id(cid)
    let center = cid.lat_lng()
    m["string"] = Json::string(cid.to_string())
    m["face"] = Json::number(cid.face().to_double())
    m["level"] = Json::number(cid.level().to_double())
    m["center_lat"] = Json::number(center.lat.degrees())
    m["center_lng"] = Json::number(center.lng.degrees())
    m["range_min"] = Json::string(cid.range_min().raw().to_string())
    m["range_max"] = Json::string(cid.range_max().raw().to_string())
    m["exact_area_sr"] = Json::number(cell.exact_area())
    m["approx_area_sr"] = Json::number(cell.approx_area())
  }
  Json::object(m)
}

///|
fn tokens_json(ids : Array[@s2.CellID]) -> Json {
  let arr : Array[Json] = Array(capacity=ids.length())
  for id in ids {
    arr.push(Json::string(id.to_token()))
  }
  Json::array(arr)
}

///|
fn cell_ids_str_json(ids : Array[@s2.CellID]) -> Json {
  let arr : Array[Json] = Array(capacity=ids.length())
  for id in ids {
    arr.push(Json::string(id.raw().to_string()))
  }
  Json::array(arr)
}

///|
fn run_cell(args : Array[String]) -> Unit {
  if args.length() < 4 {
    println("{\"error\":\"usage: moons2 cell <lat> <lng> [level]\"}")
    return
  }
  match (parse_double(args[2]), parse_double(args[3])) {
    (Some(lat), Some(lng)) => {
      let level = if args.length() >= 5 {
        parse_int(args[4], @lib.MAX_LEVEL)
      } else {
        @lib.MAX_LEVEL
      }
      let cid = @lib.cell_id_from_degrees(lat, lng, level~)
      println(cell_info_json(cid).stringify())
    }
    _ => println("{\"error\":\"invalid latitude or longitude\"}")
  }
}

///|
fn run_token(args : Array[String]) -> Unit {
  if args.length() < 3 {
    println("{\"error\":\"usage: moons2 token <hex_token>\"}")
    return
  }
  let cid = @lib.cell_id_from_token(args[2])
  println(cell_info_json(cid).stringify())
}

///|
fn run_neighbors(args : Array[String]) -> Unit {
  if args.length() < 3 {
    println("{\"error\":\"usage: moons2 neighbors <token> [level]\"}")
    return
  }
  let cid = @lib.cell_id_from_token(args[2])
  if !cid.is_valid() {
    println("{\"error\":\"invalid S2 token\"}")
    return
  }
  let level = if args.length() >= 4 {
    parse_int(args[3], cid.level())
  } else {
    cid.level()
  }
  let edge_nbrs = cid.edge_neighbors()
  let edge_arr : Array[@s2.CellID] = [
    edge_nbrs[0],
    edge_nbrs[1],
    edge_nbrs[2],
    edge_nbrs[3],
  ]
  let all_nbrs = cid.all_neighbors(level)
  let m : Map[String, Json] = Map([])
  m["token"] = Json::string(cid.to_token())
  m["level"] = Json::number(cid.level().to_double())
  m["query_level"] = Json::number(level.to_double())
  m["edge_neighbors"] = tokens_json(edge_arr)
  m["all_neighbors"] = tokens_json(all_nbrs)
  println(Json::object(m).stringify())
}

///|
fn run_distance(args : Array[String]) -> Unit {
  if args.length() < 6 {
    println(
      "{\"error\":\"usage: moons2 distance <lat1> <lng1> <lat2> <lng2>\"}",
    )
    return
  }
  match
    (
      parse_double(args[2]),
      parse_double(args[3]),
      parse_double(args[4]),
      parse_double(args[5]),
    ) {
    (Some(lat1), Some(lng1), Some(lat2), Some(lng2)) => {
      let a = @lib.lat_lng_degrees(lat1, lng1)
      let b = @lib.lat_lng_degrees(lat2, lng2)
      let ang = a.distance(b)
      let m : Map[String, Json] = Map([])
      m["radians"] = Json::number(ang.radians())
      m["degrees"] = Json::number(ang.degrees())
      m["km"] = Json::number(ang.radians() * @lib.EARTH_RADIUS_KM)
      println(Json::object(m).stringify())
    }
    _ => println("{\"error\":\"invalid numeric coordinates\"}")
  }
}

///|
fn cover_output_json(cu : @s2.CellUnion, include_geojson : Bool) -> Json {
  let ids = cu.ids()
  let m : Map[String, Json] = Map([])
  m["count"] = Json::number(ids.length().to_double())
  m["tokens"] = tokens_json(ids)
  m["cell_ids"] = cell_ids_str_json(ids)
  m["exact_area_sr"] = Json::number(cu.exact_area())
  if include_geojson {
    m["geojson"] = @geojson.cell_union_to_feature_collection(cu)
  }
  Json::object(m)
}

///|
fn run_cover(args : Array[String]) -> Unit {
  if args.length() < 3 {
    println("{\"error\":\"usage: moons2 cover <json_spec>\"}")
    return
  }
  let j = @json.parse(args[2]) catch {
    e => {
      println("{\"error\":\"invalid JSON: \{e.to_string()}\"}")
      return
    }
  }
  let obj = match j {
    Json::Object(m) => m
    _ => {
      println("{\"error\":\"cover spec must be a JSON object\"}")
      return
    }
  }
  let min_level = json_int_field(obj, "min_level", 0)
  let max_level = json_int_field(obj, "max_level", @lib.MAX_LEVEL)
  let level_mod = json_int_field(obj, "level_mod", 1)
  let max_cells = json_int_field(obj, "max_cells", 8)
  let interior = json_bool_field(obj, "interior", false)
  let include_geojson = json_bool_field(obj, "include_geojson", false)
  let rc = @s2.RegionCoverer::new(
    min_level~,
    max_level~,
    level_mod~,
    max_cells~,
  )
  let kind = json_str_field(obj, "kind", "")
  if kind == "cap" {
    let lat = json_num_field(obj, "lat", 0.0)
    let lng = json_num_field(obj, "lng", 0.0)
    let radius = match obj.get("radius_deg") {
      Some(Json::Number(deg, ..)) => @s1.Angle::from_degrees(deg)
      _ => {
        let km = json_num_field(obj, "radius_km", 1.0)
        @s1.Angle::from_radians(km / @lib.EARTH_RADIUS_KM)
      }
    }
    let cap = @s2.Cap::from_center_angle(
      @lib.point_from_degrees(lat, lng),
      radius,
    )
    let cu = if interior { rc.interior_covering(cap) } else { rc.covering(cap) }
    println(cover_output_json(cu, include_geojson).stringify())
  } else if kind == "rect" {
    let rect = @lib.rect_from_degrees(
      json_num_field(obj, "lo_lat", 0.0),
      json_num_field(obj, "lo_lng", 0.0),
      json_num_field(obj, "hi_lat", 0.0),
      json_num_field(obj, "hi_lng", 0.0),
    )
    let cu = if interior {
      rc.interior_covering(rect)
    } else {
      rc.covering(rect)
    }
    println(cover_output_json(cu, include_geojson).stringify())
  } else {
    let poly_json = match obj.get("geojson") {
      Some(g) => g.stringify()
      None => args[2]
    }
    try {
      let poly = @geojson.parse_polygon(poly_json)
      let cu = if interior {
        rc.interior_covering(poly)
      } else {
        rc.covering(poly)
      }
      println(cover_output_json(cu, include_geojson).stringify())
    } catch {
      e => println("{\"error\":\"\{e.to_string()}\"}")
    }
  }
}

///|
fn run_contains(args : Array[String]) -> Unit {
  if args.length() < 5 {
    println(
      "{\"error\":\"usage: moons2 contains <polygon_geojson> <lat> <lng>\"}",
    )
    return
  }
  match (parse_double(args[3]), parse_double(args[4])) {
    (Some(lat), Some(lng)) =>
      try {
        let poly = @geojson.parse_polygon(args[2])
        let pt = @lib.point_from_degrees(lat, lng)
        let inside = poly.contains_point(pt)
        let dist_km = poly.distance(pt).radians() * @lib.EARTH_RADIUS_KM
        let m : Map[String, Json] = Map([])
        m["contains"] = Json::boolean(inside)
        m["distance_km"] = Json::number(dist_km)
        println(Json::object(m).stringify())
      } catch {
        e => println("{\"error\":\"\{e.to_string()}\"}")
      }
    _ => println("{\"error\":\"invalid latitude or longitude\"}")
  }
}

///|
fn split_csv(s : String) -> Array[String] {
  let out : Array[String] = []
  let mut sb = StringBuilder()
  for i in 0..<s.length() {
    let ch = s[i]
    if ch == ',' || ch == ' ' {
      let part = sb.to_string()
      if part.length() > 0 {
        out.push(part)
        sb = StringBuilder()
      }
    } else {
      sb.write_char(Int32::unsafe_to_char(ch.to_int()))
    }
  }
  let tail = sb.to_string()
  if tail.length() > 0 {
    out.push(tail)
  }
  out
}

///|
fn run_geojson(args : Array[String]) -> Unit {
  if args.length() < 3 {
    println("{\"error\":\"usage: moons2 geojson <tokens_csv>\"}")
    return
  }
  let parts = split_csv(args[2])
  let ids : Array[@s2.CellID] = []
  for tok in parts {
    let cid = @lib.cell_id_from_token(tok)
    if cid.is_valid() {
      ids.push(cid)
    }
  }
  let cu = @s2.CellUnion::from_ids(ids)
  println(@lib.cell_union_to_geojson(cu))
}

///|
fn run_demo() -> Unit {
  println("=== MoonS2 Demo 1: San Francisco 5 km LBS Radius Search ===")
  let sf_cid = @lib.cell_id_from_degrees(37.7749, -122.4194)
  let sf_cap = @lib.cap_from_degrees_km(37.7749, -122.4194, 5.0)
  let sf_cov = @lib.cover_region(
    sf_cap,
    min_level=10,
    max_level=15,
    max_cells=12,
  )
  println(
    "  SF Leaf CellID: token=\{sf_cid.to_token()}, uint64=\{sf_cid.raw()}, face=\{sf_cid.face()}, level=\{sf_cid.level()}",
  )
  println(
    "  5 km Cap Covering: \{sf_cov.length()} S2 cells (contains SF=\{sf_cov.contains_cell_id(sf_cid)})",
  )
  let sf_toks : Array[String] = []
  for cid in sf_cov.ids() {
    sf_toks.push(cid.to_token())
  }
  let sb = StringBuilder()
  for i in 0..<sf_toks.length() {
    if i > 0 {
      sb.write_string(", ")
    }
    sb.write_string(sf_toks[i])
  }
  println("  Tokens: [\{sb.to_string()}]")

  println("=== MoonS2 Demo 2: Pacific Antimeridian (+-180 deg) Geofence ===")
  let pacific = @lib.rect_from_degrees(-18.5, 177.0, -16.0, -178.0)
  let pac_cov = @lib.cover_region(
    pacific,
    min_level=6,
    max_level=10,
    max_cells=10,
  )
  let west = @lib.point_from_degrees(-17.7, 179.9)
  let east = @lib.point_from_degrees(-17.7, -179.5)
  println(
    "  Antimeridian inverted=\{pacific.lng.is_inverted()}, covering cells=\{pac_cov.length()}",
  )
  println(
    "  Contains (-17.7, 179.9E)=\{pac_cov.contains_point(west)}, Contains (-17.7, -179.5W)=\{pac_cov.contains_point(east)}",
  )

  println("=== MoonS2 Demo 3: Multi-Zone CellIndex with GeoJSON Hole ===")
  let zone_geojson = "{\"type\":\"Polygon\",\"coordinates\":[[[120,30],[122,30],[122,32],[120,32],[120,30]],[[120.7,30.7],[120.7,31.3],[121.3,31.3],[121.3,30.7],[120.7,30.7]]]}"
  try {
    let poly = @lib.parse_geojson_polygon(zone_geojson)
    let poly_cov = @lib.cover_region(
      poly,
      min_level=6,
      max_level=12,
      max_cells=16,
    )
    let idx = @s2.CellIndex::new()
    idx.add_cell_union(sf_cov, 1)
    idx.add_cell_union(pac_cov, 2)
    idx.add_cell_union(poly_cov, 3)
    idx.build()
    let ring_pt = @lib.point_from_degrees(30.2, 120.2)
    let hole_pt = @lib.point_from_degrees(31.0, 121.0)
    let fmt_ints = fn(xs : Array[Int32]) -> String {
      let b = StringBuilder()
      b.write_char('[')
      for i in 0..<xs.length() {
        if i > 0 {
          b.write_string(", ")
        }
        b.write_string(xs[i].to_string())
      }
      b.write_char(']')
      b.to_string()
    }
    let sf_hits = fmt_ints(
      idx.intersecting_labels_for_point(
        @lib.point_from_degrees(37.7749, -122.4194),
      ),
    )
    let pac_hits = fmt_ints(idx.intersecting_labels_for_point(west))
    let ring_hits = fmt_ints(idx.intersecting_labels_for_point(ring_pt))
    println(
      "  Indexed \{idx.num_cells()} cells across 3 zones; SF->\{sf_hits}, Pacific->\{pac_hits}, Ring->\{ring_hits}",
    )
    println(
      "  Polygon exact containment: ring=\{poly.contains_point(ring_pt)}, hole=\{poly.contains_point(hole_pt)}",
    )
  } catch {
    e => println("  Demo error: \{e.to_string()}")
  }
}

///|
fn run_bench(count : Int32) -> Unit {
  let n = if count < 1 { 1000 } else { count }
  let mut xor_sum = 0UL
  let mut covering_cells = 0
  let rc = @s2.RegionCoverer::new(min_level=8, max_level=14, max_cells=8)
  for i in 0..<n {
    let lat = -85.0 + (i * 37 % 1700).to_double() * 0.1
    let lng = -179.0 + (i * 73 % 3580).to_double() * 0.1
    let cid = @lib.cell_id_from_degrees(lat, lng)
    xor_sum = xor_sum ^ cid.raw()
    if i % 20 == 0 {
      let cap = @lib.cap_from_degrees_km(lat, lng, 10.0)
      let cov = rc.covering(cap)
      covering_cells += cov.length()
    }
  }
  println(
    "Bench completed: points=\{n}, coverings=\{(n + 19) / 20}, total_covering_cells=\{covering_cells}, xor_checksum=\{xor_sum}",
  )
}

///|
fn eval_oracle_item(item : Json) -> Json {
  let obj = match item {
    Json::Object(m) => m
    _ => {
      let err : Map[String, Json] = Map([])
      err["error"] = Json::string("item must be object")
      return Json::object(err)
    }
  }
  let op = json_str_field(obj, "op", "")
  let out : Map[String, Json] = Map([])
  out["op"] = Json::string(op)
  if op == "point_cell" {
    let lat = json_num_field(obj, "lat", 0.0)
    let lng = json_num_field(obj, "lng", 0.0)
    let level = json_int_field(obj, "level", 30)
    let leaf = @s2.CellID::from_lat_lng(@s2.LatLng::from_degrees(lat, lng))
    let cid = leaf.parent(level)
    let cell = @s2.Cell::from_cell_id(cid)
    let cen = cid.lat_lng()
    out["leaf_id"] = Json::string(leaf.raw().to_string())
    out["leaf_token"] = Json::string(leaf.to_token())
    out["cell_id"] = Json::string(cid.raw().to_string())
    out["token"] = Json::string(cid.to_token())
    out["string"] = Json::string(cid.to_string())
    out["face"] = Json::number(cid.face().to_double())
    out["level"] = Json::number(cid.level().to_double())
    out["center_lat"] = Json::number(cen.lat.degrees())
    out["center_lng"] = Json::number(cen.lng.degrees())
    out["exact_area"] = Json::number(cell.exact_area())
    out["approx_area"] = Json::number(cell.approx_area())
    let en = cid.edge_neighbors()
    out["edge_neighbors"] = tokens_json([en[0], en[1], en[2], en[3]])
    if level > 0 && level < 30 {
      out["all_neighbors"] = tokens_json(cid.all_neighbors(level))
      out["vertex_neighbors"] = tokens_json(leaf.vertex_neighbors(level))
    }
  } else if op == "distance" {
    let a = @s2.LatLng::from_degrees(
      json_num_field(obj, "lat1", 0.0),
      json_num_field(obj, "lng1", 0.0),
    )
    let b = @s2.LatLng::from_degrees(
      json_num_field(obj, "lat2", 0.0),
      json_num_field(obj, "lng2", 0.0),
    )
    let ang = a.distance(b)
    out["radians"] = Json::number(ang.radians())
    out["km"] = Json::number(ang.radians() * @lib.EARTH_RADIUS_KM)
  } else if op == "cover_cap" {
    let lat = json_num_field(obj, "lat", 0.0)
    let lng = json_num_field(obj, "lng", 0.0)
    let radius_deg = json_num_field(obj, "radius_deg", 1.0)
    let cap = @s2.Cap::from_center_angle(
      @lib.point_from_degrees(lat, lng),
      @s1.Angle::from_degrees(radius_deg),
    )
    let rc = @s2.RegionCoverer::new(
      min_level=json_int_field(obj, "min_level", 0),
      max_level=json_int_field(obj, "max_level", 30),
      level_mod=json_int_field(obj, "level_mod", 1),
      max_cells=json_int_field(obj, "max_cells", 8),
    )
    let interior = json_bool_field(obj, "interior", false)
    let cu = if interior { rc.interior_covering(cap) } else { rc.covering(cap) }
    out["tokens"] = tokens_json(cu.ids())
    out["cell_ids"] = cell_ids_str_json(cu.ids())
    out["cap_area"] = Json::number(cap.area())
    out["cover_area"] = Json::number(cu.exact_area())
    out["is_canonical"] = Json::boolean(rc.is_canonical(cu))
  } else if op == "cover_rect" {
    let rect = @lib.rect_from_degrees(
      json_num_field(obj, "lo_lat", 0.0),
      json_num_field(obj, "lo_lng", 0.0),
      json_num_field(obj, "hi_lat", 0.0),
      json_num_field(obj, "hi_lng", 0.0),
    )
    let rc = @s2.RegionCoverer::new(
      min_level=json_int_field(obj, "min_level", 0),
      max_level=json_int_field(obj, "max_level", 30),
      level_mod=json_int_field(obj, "level_mod", 1),
      max_cells=json_int_field(obj, "max_cells", 8),
    )
    let interior = json_bool_field(obj, "interior", false)
    let cu = if interior {
      rc.interior_covering(rect)
    } else {
      rc.covering(rect)
    }
    out["tokens"] = tokens_json(cu.ids())
    out["cell_ids"] = cell_ids_str_json(cu.ids())
    out["rect_area"] = Json::number(rect.area())
    out["cover_area"] = Json::number(cu.exact_area())
    out["is_canonical"] = Json::boolean(rc.is_canonical(cu))
  } else if op == "cellunion_ops" {
    let ids_a : Array[@s2.CellID] = []
    match obj.get("a") {
      Some(Json::Array(arr)) =>
        for item in arr {
          match item {
            Json::String(s) => ids_a.push(@s2.CellID::from_token(s))
            _ => ()
          }
        }
      _ => ()
    }
    let ids_b : Array[@s2.CellID] = []
    match obj.get("b") {
      Some(Json::Array(arr)) =>
        for item in arr {
          match item {
            Json::String(s) => ids_b.push(@s2.CellID::from_token(s))
            _ => ()
          }
        }
      _ => ()
    }
    let cu_a = @s2.CellUnion::from_ids(ids_a)
    let cu_b = @s2.CellUnion::from_ids(ids_b)
    out["norm_a"] = tokens_json(cu_a.ids())
    out["union"] = tokens_json(cu_a.union(cu_b).ids())
    out["intersection"] = tokens_json(cu_a.intersection(cu_b).ids())
    out["difference"] = tokens_json(cu_a.difference(cu_b).ids())
    out["leaf_cells_a"] = Json::string(cu_a.leaf_cells_covered().to_string())
  } else if op == "polygon_test" {
    let gj = match obj.get("geojson") {
      Some(g) => g.stringify()
      None => ""
    }
    try {
      let poly = @geojson.parse_polygon(gj)
      let rc = @s2.RegionCoverer::new(
        min_level=json_int_field(obj, "min_level", 0),
        max_level=json_int_field(obj, "max_level", 14),
        max_cells=json_int_field(obj, "max_cells", 16),
      )
      let cov = rc.covering(poly)
      let inner = rc.interior_covering(poly)
      let contains_res : Array[Json] = []
      let cov_hits : Array[Json] = []
      match obj.get("points") {
        Some(Json::Array(pts)) =>
          for p_json in pts {
            match p_json {
              Json::Array(pair) =>
                if pair.length() >= 2 {
                  match (pair[0], pair[1]) {
                    (Json::Number(lat, ..), Json::Number(lng, ..)) => {
                      let pt = @lib.point_from_degrees(lat, lng)
                      contains_res.push(Json::boolean(poly.contains_point(pt)))
                      cov_hits.push(Json::boolean(cov.contains_point(pt)))
                    }
                    _ => ()
                  }
                }
              _ => ()
            }
          }
        _ => ()
      }
      out["area"] = Json::number(poly.area())
      out["contains"] = Json::array(contains_res)
      out["covering_hits"] = Json::array(cov_hits)
      out["covering_tokens"] = tokens_json(cov.ids())
      out["interior_tokens"] = tokens_json(inner.ids())
    } catch {
      e => out["error"] = Json::string(e.to_string())
    }
  } else {
    out["error"] = Json::string("unknown op: \{op}")
  }
  Json::object(out)
}

///|
fn run_oracle_eval(args : Array[String]) -> Unit {
  if args.length() < 3 {
    println("{\"error\":\"usage: moons2 oracle-eval <json_batch>\"}")
    return
  }
  let parsed = @json.parse(args[2]) catch {
    e => {
      println("{\"error\":\"invalid JSON batch: \{e.to_string()}\"}")
      return
    }
  }
  match parsed {
    Json::Array(items) => {
      let results : Array[Json] = Array(capacity=items.length())
      for item in items {
        results.push(eval_oracle_item(item))
      }
      println(Json::array(results).stringify())
    }
    _ => println(eval_oracle_item(parsed).stringify())
  }
}

///|
fn main {
  let args = @env.args()
  if args.length() < 2 {
    print_usage()
    return
  }
  match args[1] {
    "cell" => run_cell(args)
    "token" => run_token(args)
    "neighbors" => run_neighbors(args)
    "distance" => run_distance(args)
    "cover" => run_cover(args)
    "contains" => run_contains(args)
    "geojson" => run_geojson(args)
    "demo" => run_demo()
    "bench" => {
      let n = if args.length() >= 3 { parse_int(args[2], 1000) } else { 1000 }
      run_bench(n)
    }
    "oracle-eval" => run_oracle_eval(args)
    _ => print_usage()
  }
}
