///|
test "r2 point algebra" {
  let p = @r2.Point::new(3.0, 4.0)
  let q = @r2.Point::new(1.0, -2.0)
  assert_eq(p.norm(), 5.0)
  assert_eq(p.dot(q), -5.0)
  assert_eq(p.cross(q), -10.0)
  assert_eq(p.ortho(), @r2.Point::new(-4.0, 3.0))
  let n = p.normalize()
  assert_true((n.norm() - 1.0).abs() < 1.0e-15)
}

///|
test "r2 rect operations and boundary cases" {
  let empty = @r2.Rect::empty()
  assert_true(empty.is_valid())
  assert_true(empty.is_empty())
  let r = @r2.Rect::from_points([
    @r2.Point::new(0.1, 0.2),
    @r2.Point::new(0.5, 0.8),
  ])
  assert_true(r.is_valid())
  assert_false(r.is_empty())
  assert_true(r.contains_point(@r2.Point::new(0.3, 0.5)))
  assert_true(r.interior_contains_point(@r2.Point::new(0.3, 0.5)))
  assert_false(r.interior_contains_point(@r2.Point::new(0.1, 0.5)))
  let c = @r2.Rect::from_center_size(
    @r2.Point::new(0.3, 0.5),
    @r2.Point::new(0.4, 0.6),
  )
  assert_true(r.approx_equal(c))
  let r2 = @r2.Rect::from_points([
    @r2.Point::new(0.4, 0.4),
    @r2.Point::new(1.0, 1.0),
  ])
  assert_true(r.intersects(r2))
  assert_true(
    r
    .intersection(r2)
    .approx_equal(
      @r2.Rect::from_points([@r2.Point::new(0.4, 0.4), @r2.Point::new(0.5, 0.8)]),
    ),
  )
  assert_true(r.expanded_by_margin(-1.0).is_empty())
  assert_eq(r.clamp_point(@r2.Point::new(-5.0, 5.0)), @r2.Point::new(0.1, 0.8))
}
