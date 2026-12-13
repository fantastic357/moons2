# MoonS2 项目方案 (`project-proposal.md`)

- **项目名称**：`MoonS2`
- **模块标识**：`fantastic357/moons2`（GitHub 仓库：https://github.com/fantastic357/moons2 ）
- **项目类型**：算法与几何基础库跨语言移植 + MoonBit 原生工程封装（核心包 `r1`/`r2`/`r3`/`s1`/`s2` 跨语言移植自 Google 官方 [`golang/geo`](https://github.com/golang/geo) 提交 `b8a198b3c3177c46fe561c0de25393107c3e0124`，`Apache-2.0`；原创扩展 RFC 7946 GeoJSON 互操作层、根门面与 Native CLI）
- **开源许可**：`Apache-2.0`（保留完整上游版权、修改声明与许可证原文，见 `LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md`、`LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt`）
- **生态查重记录（2026-12-13）**：检索 `mooncakes.io` 全量公开索引（4,430 个模块，4,276 个非 yanked 活跃模块）、`moonbitlang/awesome-moonbit` 及 GitHub 公开仓库，已检索范围内未发现任何 Google S2 球面几何或 64 位 Hilbert `CellID` 实现。

---

## 1. 为什么需要 MoonS2

MoonBit 地理生态目前已有 Uber H3 离散六边形网格（`LC6543/h3`）、平面 2D 几何（`totto2727/geo`、`walkzzz/moon-geometry`、`t-ujiie-g/clipper`、`ZYK-ai-nb/moon-geo`）、椭球测地线/投影（`t-ujiie-g/geodesic`、`t-ujiie-g/proj`）与格式编解码（`ggbond44439/moon_geocodec`），但缺少 **Google S2 单位球面几何与 64 位 Hilbert 层次空间索引**。

Google S2（应用于 Google Maps、BigQuery GIS、MongoDB 2dsphere、Foursquare、CockroachDB/TiDB 等）解决了两类基础工程痛点：
1. **球面鲁棒性**：所有点、边、球冠、经纬矩形与多环多边形均直接在单位球面 S² 上表示与计算，配合基于 `BigInt` 精确二进有理数的退化回退与符号扰动（Simulation of Simplicity），在 ±180° 日界线与南北两极无投影畸变与断裂。
2. **一维有序空间索引**：通过立方体面二次投影与 64 位 Hilbert 曲线查表编解码（0–30 级，最高亚厘米精度），可将任意球面区域覆盖（`RegionCoverer`）转换为严格父子嵌套的有序 `UInt64` 区间集合（`CellUnion`），直接接入 B-Tree、LSM、SQLite 或内置 `CellIndex` 做高效范围扫描。

---

## 2. 目标能力—实现范围—验收方式

| 目标能力 | 上游 / 标准依据 | 本次实现范围与排除项 | 独立验收方式 |
|---|---|---|---|
| 基础几何与球面角 (`r1`, `r2`, `r3`, `s1`) | `golang/geo/{r1,r2,r3,s1}` | 1D/2D 区间与矩形、3D 向量与 `BigInt` 精确向量、`s1.Angle`（rad/deg/E5/E6/E7）、`s1.ChordAngle`（平方弦长与误差界）、`s1.Interval`（支持跨 ±π 折返） | 移植上游边界用例验证空/全/折返区间代数与浮点误差 `< 1e-12` |
| 立方体投影与 64 位 Hilbert `CellID` | `golang/geo/s2/{stuv,cellid,metric}.go` | 二次 UV↔ST 投影、0–30 级 Hilbert 查表编解码、`to_token`/`from_token`、父子升降、范围上下界、4-邻域与全顶点跨面邻接、层级度量 | 与独立 Python `s2sphere` / Go `golang/geo` 对比数百组随机点、极点与面角点，要求 64 位整数与 Token **零比特误差** |
| 基础球面区域与集合运算 (`Cell`, `Cap`, `Rect`, `CellUnion`) | `golang/geo/s2/{latlng,cell,cap,rect,cellunion}.go` | `LatLng` 归一化与球面距离、`Cell` 顶点/精确面积/边界/距离、`Cap` 球冠、`Rect` 跨日界线矩形、`CellUnion` 归一化及并/交/差/按层展开 | 外部 Oracle 差分对拍 + 跨日界线/极地/合并四元组不变量验证 |
| 鲁棒球面谓词、边相交与距离 | `golang/geo/s2/{predicates,edge_*}.go` | `triage_sign` → `BigInt` 精确行列式 → Simulation of Simplicity 符号扰动；`EdgeCrosser`、边交点、点到球面弧段最短距离与投影、立方体面裁剪 | 共线/共点/近奇异退化边测试验证确定性符号且无 NaN/Panic；弧段距离独立公式校验 |
| 球面环、折线与多环多边形 (`Loop`, `Polyline`, `Polygon`) | `golang/geo/s2/{loop,polyline,polygon}.go` | `Loop` 射线点包含/Girard+L'Huilier 面积/质心/外包；`Polyline` 长度/插值/投影/相交；`Polygon` 多环自动嵌套（外环+内洞+多外环）、包含/相交/面积/边界距离；**排除** `S2Builder` 通用 snap-rounding 布尔构网 | 多环带洞、跨 ±180° 日界线、极点环与反方向补环用例对照验证 |
| 自适应区域覆盖与内存空间索引 (`RegionCoverer`, `CellIndex`) | `golang/geo/s2/{regioncoverer,cell_index}.go` | 优先队列最优外覆盖、`interior_covering` 内覆盖、`simple_covering`、`flood_fill`、`canonicalize_covering`；`CellIndex` 有序区间多区域检索；**排除**通用 `S2ShapeIndex` 全套复杂迭代器 | 与 `s2sphere` / `golang/geo` 对拍覆盖结果，并验证 100% 覆盖完备性（目标内采样点零漏检）与索引召回一致性 |
| GeoJSON 互操作与 Native CLI | RFC 7946 GeoJSON | `Point`/`LineString`/`Polygon`/`MultiPolygon`/`Feature`/`FeatureCollection` 双向转换与结构化 `GeoJsonError`；CLI 子命令 `cell`/`token`/`neighbors`/`distance`/`cover`/`contains`/`geojson`/`demo`/`bench` | 清洁环境按 README 运行 CLI 全部子命令与示例，校验 JSON 输出与退出码 |

---

## 3. 模块结构与后端边界

- **零外部依赖核心（支持 `wasm-gc` / `wasm` / `js` / `native` 四后端）**：
  - `fantastic357/moons2/r1`：1D 闭区间
  - `fantastic357/moons2/r2`：2D 点与矩形
  - `fantastic357/moons2/r3`：3D 向量与 `BigInt` 精确二进有理向量
  - `fantastic357/moons2/s1`：角度、弦角与圆周区间
  - `fantastic357/moons2/s2`：S2 核心几何、Hilbert `CellID`、鲁棒谓词、多边形、`RegionCoverer` 与 `CellIndex`
  - `fantastic357/moons2/geojson`：RFC 7946 GeoJSON 编解码与互操作
  - `fantastic357/moons2`（根包）：统一公开门面与便捷构造 API
- **Native 命令行工具（`supported_targets = "native"`）**：
  - `fantastic357/moons2/cmd/moons2`：可执行 CLI 与外部差分验证入口

## 4. 实施阶段

1. 工程骨架、三层 Apache-2.0 许可合规与立项方案初始化；
2. `r1` / `r2` / `r3`（含 `BigInt` 精确向量）/ `s1` 基础数学与球面角包实现与测试；
3. MVP 纵向闭环：`s2` 投影、`CellID` 64 位 Hilbert 查表编解码/邻域、`LatLng`、`Cell`、`Cap`、`Rect`、`CellUnion` 与 `RegionCoverer`，接入 `s2sphere` 完成首轮 bit-exact 差分验证；
4. 补齐 `predicates`（`BigInt` 精确回退 + Simulation of Simplicity）、`edge`、`Loop`、`Polyline`、`Polygon`（外环+内洞）与 `CellIndex`；
5. 新增 `geojson` 互操作层、根门面与 `cmd/moons2` CLI；
6. 全量外部 Oracle 差分测试（Python `s2sphere` + CI Go `golang/geo`）、四后端测试矩阵、`moon info` `.mbti` 审阅、本地打包与公网注册表独立消费验证、撰写一页申报书。
