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
// Ported and adapted from github.com/golang/geo/s2/latlng.go
// (pinned commit b8a198b3c3177c46fe561c0de25393107c3e0124).

///|
const NORTH_POLE_RAD : Double = @math.PI / 2.0

///|
const SOUTH_POLE_RAD : Double = -@math.PI / 2.0

///|
/// Geographic latitude and longitude on the unit sphere.
#derive(Eq, Debug)
pub(all) struct LatLng {
  lat : @s1.Angle
  lng : @s1.Angle
}

///|
/// Constructs a `LatLng` from angles in radians.
pub fn LatLng::new(lat : @s1.Angle, lng : @s1.Angle) -> LatLng {
  { lat, lng, }
}

///|
/// Constructs a `LatLng` from latitude and longitude in degrees.
pub fn LatLng::from_degrees(lat_deg : Double, lng_deg : Double) -> LatLng {
  {
    lat: @s1.Angle::from_degrees(lat_deg),
    lng: @s1.Angle::from_degrees(lng_deg),
  }
}

///|
/// Constructs a `LatLng` from latitude and longitude in radians.
pub fn LatLng::from_radians(lat_rad : Double, lng_rad : Double) -> LatLng {
  {
    lat: @s1.Angle::from_radians(lat_rad),
    lng: @s1.Angle::from_radians(lng_rad),
  }
}

///|
/// Reports whether lat is in [-pi/2, pi/2] and lng is in [-pi, pi].
pub fn LatLng::is_valid(self : LatLng) -> Bool {
  self.lat.radians().abs() <= NORTH_POLE_RAD &&
  self.lng.radians().abs() <= @math.PI
}

///|
/// Clamps latitude to [-pi/2, pi/2] and wraps longitude into [-pi, pi].
pub fn LatLng::normalized(self : LatLng) -> LatLng {
  let lat_rad = if self.lat.radians() > NORTH_POLE_RAD {
    NORTH_POLE_RAD
  } else if self.lat.radians() < SOUTH_POLE_RAD {
    SOUTH_POLE_RAD
  } else {
    self.lat.radians()
  }
  let lng_rad = ieee_remainder(self.lng.radians(), 2.0 * @math.PI)
  {
    lat: @s1.Angle::from_radians(lat_rad),
    lng: @s1.Angle::from_radians(lng_rad),
  }
}

///|
/// Computes the great-circle angular distance between two `LatLng`s via Haversine.
pub fn LatLng::distance(self : LatLng, other : LatLng) -> @s1.Angle {
  let lat1 = self.lat.radians()
  let lat2 = other.lat.radians()
  let lng1 = self.lng.radians()
  let lng2 = other.lng.radians()
  let dlat = @math.sin(0.5 * (lat2 - lat1))
  let dlng = @math.sin(0.5 * (lng2 - lng1))
  let x = dlat * dlat + dlng * dlng * @math.cos(lat1) * @math.cos(lat2)
  @s1.Angle::from_radians(2.0 * @math.atan2(x.sqrt(), 0.0.max(1.0 - x).sqrt()))
}

///|
/// Computes the great-circle surface distance in kilometers (using mean Earth radius).
pub fn LatLng::distance_km(self : LatLng, other : LatLng) -> Double {
  self.distance(other).radians() * EARTH_RADIUS_KM
}

///|
fn point_latitude(p : Point) -> @s1.Angle {
  @s1.Angle::from_radians(
    @math.atan2(p.z(), (p.x() * p.x() + p.y() * p.y()).sqrt()),
  )
}

///|
fn point_longitude(p : Point) -> @s1.Angle {
  @s1.Angle::from_radians(@math.atan2(p.y(), p.x()))
}

///|
/// Converts a `LatLng` to a unit `Point` on S^2.
pub fn LatLng::to_point(self : LatLng) -> Point {
  let phi = self.lat.radians()
  let theta = self.lng.radians()
  let cosphi = @math.cos(phi)
  Point::from_vec(
    @r3.Vector::new(
      @math.cos(theta) * cosphi,
      @math.sin(theta) * cosphi,
      @math.sin(phi),
    ),
  )
}

///|
/// Converts a `Point` on S^2 to `LatLng`.
pub fn LatLng::from_point(p : Point) -> LatLng {
  { lat: point_latitude(p), lng: point_longitude(p), }
}

///|
/// Reports whether two `LatLng`s are equal within `max_error` radians.
pub fn LatLng::approx_equal(
  self : LatLng,
  other : LatLng,
  max_error~ : Double = @s1.EPSILON,
) -> Bool {
  self.lat.approx_equal(other.lat, max_error~) &&
  self.lng.approx_equal(other.lng, max_error~)
}

///|
pub impl Show for LatLng with fn output(self, logger) {
  logger.write_string("[\{self.lat.degrees()}, \{self.lng.degrees()}]")
}
