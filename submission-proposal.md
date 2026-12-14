# MoonS2 参赛项目申报书（2026 年 12 月黑客松）

- **项目名称**：`MoonS2`（`fantastic357/moons2@0.1.0`）
- **申报日期**：`2026-12-14`　|　**公开 GitHub ID**：`fantastic357`
- **参赛仓库**：https://github.com/fantastic357/moons2 （默认分支 `main`，Release `v0.1.0`）
- **Mooncakes 包**：https://mooncakes.io/docs/fantastic357/moons2 （已发布 `0.1.0`，`Apache-2.0`）
- **项目分类**：核心算法库跨语言移植（`r1`/`r2`/`r3`/`s1`/`s2` 移植自 Google [`golang/geo`](https://github.com/golang/geo) 提交 `b8a198b3c3177c46fe561c0de25393107c3e0124`，`Apache-2.0`）+ 原创 RFC 7946 GeoJSON 互操作层、根门面与 CLI。

---

## 一、项目简介与生态定位

`MoonS2` 是面向 MoonBit 生态的纯 MoonBit **Google S2 单位球面几何与 64 位 Hilbert 层次空间索引库**，零外部依赖、零 FFI，统一支持 `wasm-gc`、`wasm`、`js`、`native` 四后端。

2026-12-13 检索 `mooncakes.io` 全量公开索引（4,430 个模块 / 4,276 个活跃模块）、`awesome-moonbit` 及 GitHub 公开仓库：MoonBit 生态已有 Uber H3 六边形网格（`LC6543/h3`）、2D 平面几何（`totto2727/geo`、`t-ujiie-g/clipper` 等）与投影/测地线库，但**尚无任何 Google S2 球面几何与 64 位 Hilbert `CellID` 实现**。`MoonS2` 直接在单位球面 S² 上建模并借助 `BigInt` 精确谓词与符号扰动（Simulation of Simplicity）消除 ±180° 日界线断裂与两极投影畸变，把任意球面区域转化为严格父子嵌套的有序 64 位整数区间（`CellUnion`），服务于 LBS 附近检索、全球电子围栏、航运/物流跨日界线监控以及浏览器/Wasm 端离线地理分析。

---

## 二、完整使用场景

1. **LBS 半径检索与 B-Tree/KV 范围查询**：服务端或 Wasm 前端输入中心经纬度与半径（如旧金山 `(37.7749, -122.4194)`、5 km），调用 `cap_from_degrees_km` 与 `cover_region` 生成不超过 12 个 S2 单元的规范覆盖 `CellUnion`，提取各单元 `[range_min, range_max]` 作为一维有序 64 位键范围查库，再用 `distance_km` 精确过滤并导出 GeoJSON 可视化。
2. **跨 ±180° 日界线与极地电子围栏**：航运/航空监控系统传入跨日界线矩形（如南太平洋 `177°E` 至 `178°W`）或极区多边形，通过 `Rect`（支持经度反转区间）与 `Loop`/`Polygon` 在球面上直接判断航点归属并生成外覆盖，避免 2D 平面经纬度拆分错误；导出 GeoJSON 时自动按 RFC 7946 规范将跨日界线矩形拆分为 `MultiPolygon`。
3. **带内洞行政区划导入与多围栏并发检索**：业务方输入 RFC 7946 GeoJSON 多环多边形（外环 CCW + 禁飞区/湖泊内洞 CW），经 `parse_geojson_polygon` 自动构建壳/洞层级，写入 `CellIndex` 编译为有序非重叠叶单元区间树，对海量轨迹点执行 `intersecting_labels_for_point` 候选召回与 `Polygon::contains_point` 精确判定。

---

## 三、已交付核心能力与边界

- **基础数学与精确算术（`r1`, `r2`, `r3`, `s1`）**：1D/2D 区间矩形、3D 向量与 `BigInt` 精确二进有理向量 `PreciseVector`、角度/平方弦长 `ChordAngle`、跨 ±π 折返圆周区间 `s1.Interval`。
- **S2 核心几何与空间索引（`s2`）**：立方体面二次投影 `stuv`、层级度量 `Metric`、64 位 Hilbert 查表编解码 `CellID`（0–30 级、十六进制 Token、父子升降、4-邻域/角点 3-邻域/全邻域）、三段式鲁棒谓词（浮点快速筛查 → `BigInt` 精确行列式 → Simulation of Simplicity）、`EdgeCrosser` 与弧段距离/面裁剪、`Cell`/`Cap`/`Rect`/`CellUnion`（四兄弟自动合并与并/交/差）、`RectBounder`、`Loop`、`Polyline`（插值/投影/线性时间简化）、多环层次 `Polygon`（壳/洞/嵌套岛自动深度推理与合法性校验）、优先队列 `RegionCoverer`（外覆盖、`interior_covering`、`level_mod`、`flood_fill`）及有序内存索引 `CellIndex`。
- **原创互操作与工具层（`geojson`, 根门面, `cmd/moons2`）**：RFC 7946 GeoJSON 双向编解码（结构化 `GeoJsonError`）与 CLI（`cell`、`token`、`neighbors`、`distance`、`cover`、`contains`、`geojson`、`demo`、`bench`）。
- **明确不纳入 0.1.0 范围**：通用 snap-rounding 布尔构网（`S2Builder`）及完整 `S2ShapeIndex` 迭代器套件；大规模十万级顶点多边形的索引加速规划在后续版本迭代。

---

## 四、实测验收、合规与演示

- **工具链与代码规模**：`moon 0.1.20261126` / `moonc v1.0.0-rc1+3c0520448`；库实现 11,268 物理行（8,309 非空非注释行），库单元测试 1,209 行，CLI 755 行，`.mbti` 1,235 行；真实里程碑提交 11+ 次。
- **四后端测试与双独立外部 Oracle**：
  - `moon fmt --check`、`moon check --deny-warn` 零警告通过；**30 项库单元测试 + 3 项 `README.mbt.md` 文档测试 = 33/33** 在 `wasm-gc`/`wasm`/`js`/`native` 四后端全绿。
  - **Python `s2sphere`（470 例）**：250 点/极点/日界线/角点 64 位 `CellID` 与邻域 **0 比特误差**，100 组测地距离最大误差 `4.44e-16` rad，80 个 `Cap`/`Rect` 2,000 内点 100% 覆盖、880 内覆盖单元 100% 真包含，30 组 `CellUnion` 集合运算与 10 组多环 GeoJSON 多边形 0 误差。
  - **Go `github.com/golang/geo/s2`（261 例，公网 CI 实跑）**：200 点 0 比特错配（`exact_area` 最大相对误差 `2.25e-15`），`Cap` **30/30** 与 `Rect` **30/30** 覆盖 Token 与上游完全一致，含洞多边形面积绝对误差 `3.47e-18` sr。
- **公网 CI 与注册表独立消费**：GitHub Actions CI（https://github.com/fantastic357/moons2/actions/runs/49218762627 ）在 Ubuntu / macOS / Windows 及双 Oracle 作业全绿；独立工程经 `moon add fantastic357/moons2@0.1.0` 拉取公网包，在四后端均 `moon check --deny-warn` 与测试 1 / 1 通过。
- **开源合规与 AI 披露**：遵循 `Apache-2.0`，Git 仓库与 Mooncakes 下载包均原文保留 `LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md`、`LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt` 及移植文件头（逐文件映射见 `THIRD_PARTY_NOTICES.md`）。开发与文档过程使用 AI 编程助手辅助，全部核心算法边界、双 Oracle 验证与开源许可均经作者逐项核验并对后续维护负责。
- **三分钟演示**：依次运行 `moon run --target native cmd/moons2 -- demo`、`cell 37.7749 -122.4194 12`、`distance 37.7749 -122.4194 35.6762 139.6503`、`geojson "8085809c,80858094"` 并展示 CI 双 Oracle 日志与 Mooncakes 包页面。详细验证记录见 `docs/test-evidence/verification-summary.md`、`docs/release.md`、`docs/acceptance-review.md`。
