///|
test "r1 interval basic operations and empty semantics" {
  let empty = @r1.Interval::empty()
  assert_true(empty.is_empty())
  assert_true(empty.equal(@r1.Interval::new(5.0, 2.0)))
  assert_true(empty.length() < 0.0)
  assert_false(empty.contains(0.0))
  assert_true(empty.contains_interval(empty))
  assert_false(empty.intersects(empty))
  let unit = @r1.Interval::new(0.0, 1.0)
  let negunit = @r1.Interval::new(-1.0, 0.0)
  let half = @r1.Interval::new(0.5, 0.5)
  assert_false(unit.is_empty())
  assert_eq(unit.center(), 0.5)
  assert_eq(unit.length(), 1.0)
  assert_true(unit.contains(0.0))
  assert_true(unit.contains(0.5))
  assert_true(unit.contains(1.0))
  assert_false(unit.interior_contains(0.0))
  assert_true(unit.interior_contains(0.5))
  assert_true(unit.contains_interval(half))
  assert_true(unit.interior_contains_interval(half))
  assert_true(unit.intersects(negunit))
  assert_false(unit.interior_intersects(negunit))
  assert_true(unit.intersection(negunit).equal(@r1.Interval::from_point(0.0)))
  assert_true(unit.union(negunit).equal(@r1.Interval::new(-1.0, 1.0)))
}

///|
test "r1 interval add_point clamp expanded and hausdorff" {
  let a = @r1.Interval::empty().add_point(3.0).add_point(-2.0).add_point(1.0)
  assert_true(a.equal(@r1.Interval::new(-2.0, 3.0)))
  assert_eq(a.clamp_point(-10.0), -2.0)
  assert_eq(a.clamp_point(1.5), 1.5)
  assert_eq(a.clamp_point(10.0), 3.0)
  assert_true(a.expanded(0.5).equal(@r1.Interval::new(-2.5, 3.5)))
  assert_true(a.expanded(-3.0).is_empty())
  assert_true(@r1.Interval::empty().expanded(1.0).is_empty())
  let b = @r1.Interval::new(0.0, 2.0)
  assert_eq(a.directed_hausdorff_distance(b), 2.0)
  assert_eq(b.directed_hausdorff_distance(a), 0.0)
  assert_true(
    @r1.Interval::new(1.0, 2.0).approx_equal(
      @r1.Interval::new(1.0 + 1.0e-16, 2.0 - 1.0e-16),
    ),
  )
}
