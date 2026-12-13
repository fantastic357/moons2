///|
test "s1 angle conversions normalization and e5/e6/e7" {
  let a90 = @s1.Angle::from_degrees(90.0)
  assert_true(a90.approx_equal(@s1.Angle::from_radians(@math.PI / 2.0)))
  assert_eq(a90.e5(), 9000000)
  assert_eq(a90.e6(), 90000000)
  assert_eq(a90.e7(), 900000000)
  assert_true(
    @s1.Angle::from_degrees(360.0)
    .normalized()
    .approx_equal(@s1.Angle::from_degrees(0.0)),
  )
  assert_true(
    @s1.Angle::from_degrees(-180.0)
    .normalized()
    .approx_equal(@s1.Angle::from_degrees(180.0)),
  )
  assert_true(
    @s1.Angle::from_degrees(540.0)
    .normalized()
    .approx_equal(@s1.Angle::from_degrees(180.0)),
  )
  assert_true(@s1.Angle::inf().is_inf())
}

///|
test "s1 chord angle trig arithmetic and successor/predecessor" {
  let zero = @s1.ChordAngle::zero()
  let right = @s1.ChordAngle::right()
  let straight = @s1.ChordAngle::straight()
  let neg = @s1.ChordAngle::negative()
  let inf = @s1.ChordAngle::inf()
  assert_true(zero.angle().approx_equal(@s1.Angle::from_degrees(0.0)))
  assert_true(right.angle().approx_equal(@s1.Angle::from_degrees(90.0)))
  assert_true(straight.angle().approx_equal(@s1.Angle::from_degrees(180.0)))
  assert_true((right.sin() - 1.0).abs() < 1.0e-15)
  assert_true(right.cos().abs() < 1.0e-15)
  let a30 = @s1.ChordAngle::from_angle(@s1.Angle::from_degrees(30.0))
  let a60 = @s1.ChordAngle::from_angle(@s1.Angle::from_degrees(60.0))
  assert_true(
    (a30 + a60)
    .angle()
    .approx_equal(@s1.Angle::from_degrees(90.0), max_error=1.0e-13),
  )
  assert_true(
    (a60 - a30)
    .angle()
    .approx_equal(@s1.Angle::from_degrees(30.0), max_error=1.0e-13),
  )
  assert_eq(neg.successor(), zero)
  assert_eq(straight.successor(), inf)
  assert_eq(inf.predecessor(), straight)
  assert_eq(zero.predecessor(), neg)
  assert_true(right.successor() > right)
  assert_true(right.predecessor() < right)
}

///|
test "s1 circular interval wrapping antimeridian union intersection" {
  let empty = @s1.Interval::empty()
  let full = @s1.Interval::full()
  assert_true(empty.is_valid() && empty.is_empty() && !empty.is_full())
  assert_true(full.is_valid() && full.is_full() && !full.is_empty())
  assert_true(empty.length() < 0.0)
  assert_true((full.length() - 2.0 * @math.PI).abs() < 1.0e-15)
  // Antimeridian-crossing interval: [170 deg, -170 deg]
  let lo = 170.0 * @s1.DEGREE
  let hi = -170.0 * @s1.DEGREE
  let wrap = @s1.Interval::from_endpoints(lo, hi)
  assert_true(wrap.is_valid())
  assert_true(wrap.is_inverted())
  assert_true((wrap.length() - 20.0 * @s1.DEGREE).abs() < 1.0e-14)
  assert_true((wrap.center().abs() - @math.PI).abs() < 1.0e-14)
  assert_true(wrap.contains(@math.PI))
  assert_true(wrap.contains(-@math.PI))
  assert_true(wrap.contains(175.0 * @s1.DEGREE))
  assert_true(wrap.contains(-175.0 * @s1.DEGREE))
  assert_false(wrap.contains(0.0))
  // Complement of antimeridian wrap is [-170 deg, 170 deg]
  let comp = wrap.complement()
  assert_false(comp.is_inverted())
  assert_true(comp.contains(0.0))
  assert_true((comp.length() - 340.0 * @s1.DEGREE).abs() < 1.0e-14)
  // Union of wrap and its complement is full
  assert_true(wrap.union(comp).is_full())
  // Point pair shortest arc across +-pi
  let pp = @s1.Interval::from_point_pair(
    170.0 * @s1.DEGREE,
    -170.0 * @s1.DEGREE,
  )
  assert_true(pp.approx_equal(wrap))
  // Project onto wrap
  assert_true((wrap.project(100.0 * @s1.DEGREE) - lo).abs() < 1.0e-15)
  assert_true((wrap.project(-100.0 * @s1.DEGREE) - hi).abs() < 1.0e-15)
  // Expanded to full
  assert_true(wrap.expanded(@math.PI).is_full())
  assert_true(wrap.expanded(-@math.PI).is_empty())
}
