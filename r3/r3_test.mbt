///|
test "r3 vector arithmetic cross dot angle ortho and cmp" {
  let vx = @r3.Vector::new(1.0, 0.0, 0.0)
  let vy = @r3.Vector::new(0.0, 1.0, 0.0)
  let vz = @r3.Vector::new(0.0, 0.0, 1.0)
  assert_eq(vx.cross(vy), vz)
  assert_eq(vx.dot(vy), 0.0)
  assert_true(vx.is_unit())
  assert_true(vx.angle(vy).approx_equal(@s1.Angle::from_degrees(90.0)))
  assert_true(vx.angle(-vx).approx_equal(@s1.Angle::from_degrees(180.0)))
  let v = @r3.Vector::new(1.0, -2.0, 3.0)
  let o = v.ortho()
  assert_true(o.is_unit())
  assert_true(v.dot(o).abs() < 1.0e-15)
  assert_true((-v).ortho().approx_equal(-o, max_error=1.0e-15))
  assert_eq(v.largest_component(), @r3.Axis::ZAxis)
  assert_eq(v.smallest_component(), @r3.Axis::XAxis)
  assert_true(vx.cmp(vy) > 0)
  assert_true(vy.cmp(vx) < 0)
  assert_eq(v.cmp(v), 0)
}

///|
test "r3 exact dyadic precise vector resolves catastrophic cancellation" {
  // Nearly collinear vectors where Double cross-dot suffers catastrophic cancellation:
  // a = (1, 0, 0), b = (1, 1e-16, 0), c = (1, 2e-16, 1e-32)
  // Exact det(a, b, c) = (a x b) . c = (0, 0, 1e-16) . (1, 2e-16, 1e-32) = 1e-48 > 0
  let a = @r3.PreciseVector::from_vector(@r3.Vector::new(1.0, 0.0, 0.0))
  let b = @r3.PreciseVector::from_vector(@r3.Vector::new(1.0, 1.0e-16, 0.0))
  let c = @r3.PreciseVector::from_vector(@r3.Vector::new(1.0, 2.0e-16, 1.0e-32))
  let det = a.cross(b).dot(c)
  assert_eq(det.sign(), 1)
  // Exact zero determinant for strictly coplanar vectors
  let c_planar = @r3.PreciseVector::from_vector(
    @r3.Vector::new(1.0, 2.0e-16, 0.0),
  )
  assert_eq(a.cross(b).dot(c_planar).sign(), 0)
  // Reversed sign
  let c_neg = @r3.PreciseVector::from_vector(
    @r3.Vector::new(1.0, 2.0e-16, -1.0e-32),
  )
  assert_eq(a.cross(b).dot(c_neg).sign(), -1)
  // Exact round-trip on subnormal and normal floats
  let sub = @r3.Dyadic::from_double(5.0e-324)
  assert_eq(sub.sign(), 1)
  assert_eq(sub.to_double(), 5.0e-324)
}
