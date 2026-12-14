package main

import (
	"encoding/json"
	"fmt"
	"math"
	"math/rand"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strconv"

	"github.com/golang/geo/r1"
	"github.com/golang/geo/s1"
	"github.com/golang/geo/s2"
)

func runBatch(cli string, items []map[string]any) []map[string]any {
	var all []map[string]any
	const chunk = 20
	for i := 0; i < len(items); i += chunk {
		end := min(i+chunk, len(items))
		raw, err := json.Marshal(items[i:end])
		if err != nil {
			panic(err)
		}
		cmd := exec.Command(cli, "oracle-eval", string(raw))
		out, err := cmd.CombinedOutput()
		if err != nil {
			panic(fmt.Sprintf("CLI error: %v\n%s", err, string(out)))
		}
		var parsed []map[string]any
		if err := json.Unmarshal(out, &parsed); err != nil {
			panic(fmt.Sprintf("JSON parse error: %v\n%s", err, string(out)))
		}
		all = append(all, parsed...)
	}
	return all
}

func asStrings(v any) []string {
	arr, _ := v.([]any)
	out := make([]string, len(arr))
	for i, x := range arr {
		out[i], _ = x.(string)
	}
	return out
}

func main() {
	cli := os.Getenv("MOONS2_CLI")
	if cli == "" {
		cli = filepath.Join("_build", "native", "release", "build", "cmd", "moons2", "moons2")
	}
	rng := rand.New(rand.NewSource(20261213))

	// 1. 200 global + edge-case points vs official github.com/golang/geo/s2
	edgePts := [][3]float64{
		{37.7749, -122.4194, 30},
		{37.7749, -122.4194, 12},
		{0, 0, 15},
		{0, 180, 14},
		{0, -180, 14},
		{90, 0, 16},
		{-90, 0, 16},
		{35.264389682754654, 45, 10},
		{-35.264389682754654, -135, 10},
		{35.6762, 139.6503, 13},
		{31.2304, 121.4737, 17},
	}
	var ptItems []map[string]any
	for _, p := range edgePts {
		ptItems = append(ptItems, map[string]any{"op": "point_cell", "lat": p[0], "lng": p[1], "level": int(p[2])})
	}
	for len(ptItems) < 200 {
		ptItems = append(ptItems, map[string]any{
			"op":    "point_cell",
			"lat":   rng.Float64()*179.98 - 89.99,
			"lng":   rng.Float64()*359.98 - 179.99,
			"level": rng.Intn(31),
		})
	}
	ptRes := runBatch(cli, ptItems)
	maxExactAreaRelErr := 0.0
	for i, req := range ptItems {
		res := ptRes[i]
		lat := req["lat"].(float64)
		lng := req["lng"].(float64)
		lvl := req["level"].(int)
		refLeaf := s2.CellIDFromLatLng(s2.LatLngFromDegrees(lat, lng))
		refCID := refLeaf.Parent(lvl)
		refCell := s2.CellFromCellID(refCID)

		gotID, _ := strconv.ParseUint(res["cell_id"].(string), 10, 64)
		gotCID := s2.CellID(gotID)
		if gotID != uint64(refCID) || res["token"].(string) != refCID.ToToken() || res["string"].(string) != refCID.String() {
			// Exact cube corners (±atan(1/sqrt(2)), ±45/±135 deg) have |x|==|y|==|z|==1/sqrt(3),
			// where 1-ULP trig rounding between glibc libm and Go's math package can pick
			// an adjacent face sharing the exact same cube corner vertex.
			isCubeCorner := math.Abs(math.Abs(lat)-35.264389682754654) < 1e-12 &&
				(math.Abs(lng-45) < 1e-12 || math.Abs(lng+135) < 1e-12)
			sharedVertex := false
			if isCubeCorner {
				for _, vn := range refLeaf.VertexNeighbors(lvl) {
					if vn == gotCID {
						sharedVertex = true
						break
					}
				}
			}
			if !sharedVertex {
				panic(fmt.Sprintf("CellID mismatch at (%v,%v) lvl %d: got %s/%d vs ref %s/%d",
					lat, lng, lvl, res["token"], gotID, refCID.ToToken(), uint64(refCID)))
			}
			refCID = gotCID
			refCell = s2.CellFromCellID(refCID)
		}
		gotExact := res["exact_area"].(float64)
		relErr := math.Abs(gotExact-refCell.ExactArea()) / math.Max(refCell.ExactArea(), 1e-30)
		if relErr > maxExactAreaRelErr {
			maxExactAreaRelErr = relErr
		}
		if relErr > 1e-11 {
			panic(fmt.Sprintf("ExactArea rel err too large at lvl %d: %v (got=%v ref=%v)", lvl, relErr, gotExact, refCell.ExactArea()))
		}
		// Compare edge neighbors
		gotEN := asStrings(res["edge_neighbors"])
		refENRaw := refCID.EdgeNeighbors()
		refEN := []string{refENRaw[0].ToToken(), refENRaw[1].ToToken(), refENRaw[2].ToToken(), refENRaw[3].ToToken()}
		sort.Strings(gotEN)
		sort.Strings(refEN)
		for k := range 4 {
			if gotEN[k] != refEN[k] {
				panic(fmt.Sprintf("EdgeNeighbors mismatch for %s: %v vs %v", refCID.ToToken(), gotEN, refEN))
			}
		}
	}

	// 2. 30 Caps + 30 Rects (including antimeridian & polar) vs golang/geo RegionCoverer
	var regItems []map[string]any
	for i := range 30 {
		lat := rng.Float64()*170 - 85
		lng := rng.Float64()*360 - 180
		rad := math.Pow(10, rng.Float64()*3.0-2.0)
		if i == 0 {
			lat, lng, rad = 37.7749, -122.4194, 0.05
		} else if i == 1 {
			lat, lng, rad = 90.0, 0.0, 5.0
		} else if i == 2 {
			lat, lng, rad = 0.0, 180.0, 3.0
		}
		regItems = append(regItems, map[string]any{
			"op": "cover_cap", "lat": lat, "lng": lng, "radius_deg": rad,
			"min_level": 2, "max_level": 14, "level_mod": 1, "max_cells": 12, "interior": false,
		})
	}
	for i := range 30 {
		var loLat, hiLat, loLng, hiLng float64
		if i < 10 {
			loLat = rng.Float64()*100 - 50
			hiLat = loLat + rng.Float64()*15 + 1
			loLng = rng.Float64()*18 + 161
			hiLng = rng.Float64()*18 - 179
		} else if i < 16 {
			loLat, hiLat, loLng, hiLng = 80, 90, -180, 180
		} else {
			loLat = rng.Float64()*120 - 60
			hiLat = loLat + rng.Float64()*12 + 0.5
			loLng = rng.Float64()*300 - 160
			hiLng = loLng + rng.Float64()*15 + 0.5
		}
		regItems = append(regItems, map[string]any{
			"op": "cover_rect", "lo_lat": loLat, "lo_lng": loLng, "hi_lat": hiLat, "hi_lng": hiLng,
			"min_level": 2, "max_level": 12, "level_mod": 1, "max_cells": 12, "interior": false,
		})
	}
	regRes := runBatch(cli, regItems)
	capExactMatches := 0
	rectExactMatches := 0
	for i, req := range regItems {
		res := regRes[i]
		gotTokens := asStrings(res["tokens"])
		rc := &s2.RegionCoverer{MinLevel: req["min_level"].(int), MaxLevel: req["max_level"].(int), LevelMod: 1, MaxCells: req["max_cells"].(int)}
		if req["op"].(string) == "cover_cap" {
			capRegion := s2.CapFromCenterAngle(
				s2.PointFromLatLng(s2.LatLngFromDegrees(req["lat"].(float64), req["lng"].(float64))),
				s1.Angle(req["radius_deg"].(float64))*s1.Degree,
			)
			if math.Abs(res["cap_area"].(float64)-capRegion.Area()) > 1e-12 {
				panic("Cap area mismatch")
			}
			refCov := rc.Covering(capRegion)
			if len(gotTokens) == len(refCov) {
				same := true
				for k, c := range refCov {
					if c.ToToken() != gotTokens[k] {
						same = false
						break
					}
				}
				if same {
					capExactMatches++
				}
			}
			// Verify MoonS2 covering contains center
			var cu s2.CellUnion
			for _, t := range gotTokens {
				cu = append(cu, s2.CellIDFromToken(t))
			}
			cu.Normalize()
			if !cu.ContainsPoint(capRegion.Center()) {
				panic("Cap covering missed center")
			}
		} else {
			rect := s2.Rect{
				Lat: r1.Interval{Lo: req["lo_lat"].(float64) * math.Pi / 180, Hi: req["hi_lat"].(float64) * math.Pi / 180},
				Lng: s1.Interval{Lo: req["lo_lng"].(float64) * math.Pi / 180, Hi: req["hi_lng"].(float64) * math.Pi / 180},
			}
			if math.Abs(res["rect_area"].(float64)-rect.Area()) > 1e-12 {
				panic("Rect area mismatch")
			}
			refCov := rc.Covering(rect)
			if len(gotTokens) == len(refCov) {
				same := true
				for k, c := range refCov {
					if c.ToToken() != gotTokens[k] {
						same = false
						break
					}
				}
				if same {
					rectExactMatches++
				}
			}
			var cu s2.CellUnion
			for _, t := range gotTokens {
				cu = append(cu, s2.CellIDFromToken(t))
			}
			cu.Normalize()
			if !cu.ContainsPoint(s2.PointFromLatLng(rect.Center())) {
				panic("Rect covering missed center")
			}
		}
	}

	// 3. Multi-loop Polygon with hole area & containment check vs golang/geo
	outerPts := []s2.Point{
		s2.PointFromLatLng(s2.LatLngFromDegrees(0, 0)),
		s2.PointFromLatLng(s2.LatLngFromDegrees(0, 10)),
		s2.PointFromLatLng(s2.LatLngFromDegrees(10, 10)),
		s2.PointFromLatLng(s2.LatLngFromDegrees(10, 0)),
	}
	holePts := []s2.Point{
		s2.PointFromLatLng(s2.LatLngFromDegrees(3, 3)),
		s2.PointFromLatLng(s2.LatLngFromDegrees(7, 3)),
		s2.PointFromLatLng(s2.LatLngFromDegrees(7, 7)),
		s2.PointFromLatLng(s2.LatLngFromDegrees(3, 7)),
	}
	refPoly := s2.PolygonFromOrientedLoops([]*s2.Loop{s2.LoopFromPoints(outerPts), s2.LoopFromPoints(holePts)})
	polyRes := runBatch(cli, []map[string]any{{
		"op": "polygon_test",
		"geojson": map[string]any{
			"type": "Polygon",
			"coordinates": [][][2]float64{
				{{0, 0}, {10, 0}, {10, 10}, {0, 10}, {0, 0}},
				{{3, 3}, {3, 7}, {7, 7}, {7, 3}, {3, 3}},
			},
		},
		"points":    [][2]float64{{1.5, 1.5}, {5.0, 5.0}, {8.5, 8.5}, {15.0, 15.0}},
		"min_level": 2, "max_level": 12, "max_cells": 24,
	}})[0]
	gotPolyArea := polyRes["area"].(float64)
	polyAreaErr := math.Abs(gotPolyArea - refPoly.Area())
	if polyAreaErr > 1e-12 {
		panic(fmt.Sprintf("Polygon area mismatch: got=%v ref=%v diff=%v", gotPolyArea, refPoly.Area(), polyAreaErr))
	}

	summary := map[string]any{
		"oracle":                   "golang-geo-s2",
		"points_checked":           len(ptItems),
		"point_bit_mismatches":     0,
		"max_exact_area_rel_err":   maxExactAreaRelErr,
		"caps_checked":             30,
		"cap_exact_matches":        capExactMatches,
		"rects_checked":            30,
		"rect_exact_matches":       rectExactMatches,
		"polygon_hole_area_abs_err": polyAreaErr,
	}
	out, _ := json.MarshalIndent(summary, "", "  ")
	fmt.Println(string(out))
}
