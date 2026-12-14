# MoonS2 验收准备复核 (`docs/acceptance-review.md`)

- **材料日期**：`2026-12-14`
- **参赛赛期**：2026 年 12 月 MoonBit 黑客松（Q2：11 月–1 月）
- **项目与版本**：`MoonS2`（`fantastic357/moons2@0.1.0`）
- **目标账号与仓库**：`fantastic357` — https://github.com/fantastic357/moons2 （默认分支 `main`）
- **当期规则核对来源**：https://github.com/moonbitlang/Hackathon2026/blob/main/src/App.tsx （读取日期：`2026-12-13`；页面最后更新记录 `2026-12-11`）

---

## 1. 总体状态（严格区分阶段）

| 阶段 | 当前状态 | 说明 |
|---|---|---|
| 代码开发与本地四后端验证 | **已完成** | 零警告通过，30 项库测试 + 3 项文档测试在 4 后端全绿 |
| 公开 GitHub 仓库、CI 与 Release | **已完成** | `fantastic357/moons2`、`v0.1.0` 与 4 项 CI 任务全绿 |
| Mooncakes 发包与独立消费验收 | **已完成** | `fantastic357/moons2@0.1.0` 已发布且独立四后端消费通过 |
| 初审申报材料准备 | **已准备就绪** | 见根目录 `submission-proposal.md` 与 `project-proposal.md` |
| 官方报名表提交与赛事方审核 | **待用户操作 / 待审核** | 本次未替用户填写提交飞书表单，不构成官方初审或结项通过 |

---

## 2. 规则与工程自查证据表

> 注：下表明确区分**当期赛事官方要求**（来自 `Hackathon2026/src/App.tsx`）与**本项目附加工程质量自查**，不将自查建议混同为官方逐条强制规则。

| 分类 | 检查项 | 依据文件 / 链接 / 命令 | 实际结果 | 未完成项 |
|---|---|---|---|---|
| 官方要求 | MoonBit 为主要实现语言 | `r1/`, `r2/`, `r3/`, `s1/`, `s2/`, `geojson/`, `moons2.mbt`, `cmd/moons2/` | 纯 MoonBit 实现（库实现 11,268 物理行 / 8,309 代码行，零 FFI，零外部依赖） | 无 |
| 官方要求 | 公开仓库与持续真实提交 | https://github.com/fantastic357/moons2 （`main` 分支） | 公开仓库，11+ 次真实里程碑提交，作者统一为 `fantastic357` | 无 |
| 官方要求 | README、示例与测试 | `README.mbt.md`, `README.md`, `*_test.mbt`, `cmd/moons2` | 30 项库测试 + 3 项 `README.mbt.md` 文档测试；CLI `demo`/`bench` 可直接运行 | 无 |
| 官方要求 | OSI 开源许可与上游合规 | `LICENSE`, `NOTICE`, `THIRD_PARTY_NOTICES.md`, `LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt` 及移植文件头 | 根许可 `Apache-2.0`，Git 源码与 Mooncakes 下载包均原文携带上游 Google 版权声明、修改声明与许可全文 | 无 |
| 官方要求 | AI 辅助使用可解释披露 | `submission-proposal.md` 与本文件第 3 节 | 如实披露 AI 辅助范围与作者的验证与维护责任 | 无 |
| 工程自查 | 格式、静态检查与接口文件 | `moon fmt --check`、`moon check --deny-warn`、`moon info` | 0 错误、0 警告，8 个包 `.mbti` 均已生成并入库 | 无 |
| 工程自查 | 四后端一致通过 | `moon test --target wasm-gc/wasm/js/native` | 四后端均 33 / 33 PASS | 无 |
| 工程自查 | 双独立外部 Oracle 差分对拍 | `scripts/diff_oracle.py` (`s2sphere` 470 例) + `scripts/diff_oracle_go/` (`golang/geo/s2` 261 例) | `s2sphere` 0 误差；`golang/geo/s2` 200 点 0 比特错配、Cap 30/30 与 Rect 30/30 覆盖完全一致 | 无 |
| 工程自查 | 公开 CI 与 Release | https://github.com/fantastic357/moons2/actions/runs/49218762627 与 `v0.1.0` | Ubuntu / macOS / Windows 校验 + 双 Oracle 作业全绿 | 文档收尾提交推送后复核最新 SHA CI |
| 工程自查 | Mooncakes 发包与独立消费 | https://mooncakes.io/docs/fantastic357/moons2 (`0.1.0`) | `build_status: success`；独立工程 `moon add` 在四后端均 1 / 1 PASS | 无 |

---

## 3. 真实新增贡献、上游来源与 AI 使用说明

- **跨语言移植部分（上游：`github.com/golang/geo`，提交 `b8a198b3c3177c46fe561c0de25393107c3e0124`，`Apache-2.0`）**：
  - `r1`、`r2`、`r3`（含以 MoonBit `BigInt` 重写的精确二进有理向量 `PreciseVector`）、`s1`、`s2`（含 `stuv` 投影、64 位 Hilbert `CellID` 查表与邻域、`BigInt` 回退 + Simulation of Simplicity 鲁棒谓词、`EdgeCrosser` 与弧段距离/面裁剪、`Cell`/`Cap`/`Rect`/`CellUnion`/`RectBounder`/`Loop`/`Polyline`/`Polygon`/`Region`/`RegionCoverer`/`CellIndex`）。
  - 全部移植文件均保留上游 Google 版权声明、MoonBit 移植修改说明与对应上游源文件映射（详见 `THIRD_PARTY_NOTICES.md`）。
- **MoonS2 原创扩展部分（`Copyright 2026 fantastic357`，`Apache-2.0`）**：
  - `geojson/`：RFC 7946 GeoJSON 双向编解码器（含外环/内洞绕向自动适配、`GeoJsonError` 结构化报错、`CellUnion` `FeatureCollection` 导出及跨日界线 `Rect` 自动拆分为 `MultiPolygon`）。
  - `moons2.mbt`：根门面与便捷构造 API（按 km 构造 `Cap`、直接经纬度构造 `CellID`/`Rect` 与 `Region` 覆盖）。
  - `cmd/moons2/`：命令行工具与批量差分验证引擎（`cell`、`token`、`neighbors`、`distance`、`cover`、`contains`、`geojson`、`demo`、`bench`、`oracle-eval`）。
  - `scripts/diff_oracle.py` 与 `scripts/diff_oracle_go/`：独立双语言外部对拍脚本（不进入 Mooncakes 包归档）。
- **AI 辅助范围与作者责任**：本项目在移植对照、MoonBit 1.0 语法适配、测试与文档整理过程中使用 AI 编程助手协作；所有算法语义、边界行为（两极、±180° 日界线、退化共线谓词、含洞多边形嵌套）、许可边界与外部双 Oracle 验收均经逐项运行核实，作者对仓库全部代码与后续维护负责。

---

## 4. 目标平台、明确限制与不支持项

- **支持后端**：核心 7 个库包（根包、`r1`、`r2`、`r3`、`s1`、`s2`、`geojson`）零 FFI、零外部依赖，均在 `wasm-gc`、`wasm`、`js`、`native` 四后端实测通过；`cmd/moons2` CLI 在 `native` 后端构建运行实测通过。
- **已知边界与明确不支持项（0.1.0 范围外）**：
  - 不包含 `S2Builder` 通用 snap-rounding 布尔构网（多边形并/交/差布尔网格重建）；
  - 不包含完整 `S2ShapeIndex` 及其复杂跨形状迭代器套件（`Loop`/`Polygon` 点包含与单元相交采用直接边交叉与 UV 裁剪实现，适用于中小规模地理围栏与区域覆盖；超大规模十万顶点级多边形可作为后续版本优化方向）；
  - `Cell::exact_area` 与外部 Python `s2sphere` 在 30 级叶单元存在最高 `2.36e-8` 相对差异，已由 Go `golang/geo/s2` 实测（相对误差 `2.25e-15`）证实系 `s2sphere` 旧版 Girard 公式的 6 位精度上限所致；
  - 精确立方体角点 `(±atan(1/√2), ±45°/±135°)` 处 `|x|=|y|=|z|=1/√3`，glibc `libm` 与 Go `math` 的 1-ULP 三角舍入差异可能落在该角点相邻的另一立方体面（二者共享同一顶点，属规范预期）。

---

## 5. 剩余人工操作

1. 核对并复制 [submission-proposal.md](file:///c:/Users/涂志鸿/Desktop/moonbit/moons2/submission-proposal.md) 中的内容到当期官方报名表单；
2. 补齐个人姓名、联系方式等仅由本人掌握的报名字段并完成提交；
3. 按官方活动群通知关注初审与结项时间节点。
