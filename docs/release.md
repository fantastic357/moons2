# MoonS2 Release Record (`docs/release.md`)

## Release `0.1.0` (`2026-12-14`)

- **Module**: `fantastic357/moons2@0.1.0`
- **Owner / Namespace**: `fantastic357` (GitHub numeric ID `363108135`)
- **License**: `Apache-2.0`
- **GitHub Repository**: https://github.com/fantastic357/moons2 (default branch: `main`)
- **Release Tag & URL**: `v0.1.0` — https://github.com/fantastic357/moons2/releases/tag/v0.1.0
- **Tagged Commit SHA**: `9f76fea338e872126ade043bd4146479792b9984`
- **Mooncakes Package URL**: https://mooncakes.io/docs/fantastic357/moons2
- **Mooncakes Archive Checksum (SHA-256)**: `f0a2a8530b8078f13879786f94ebfff458e2cdf01758051607de708bf6219ae7`
- **Mooncakes Build Status**: `success` (`yanked: false`)

### Verified Toolchain & Artifacts

- **Local Toolchain**: `moon 0.1.20261126 (ccd306a 2026-11-26)`, `moonc v1.0.0-rc1+3c0520448`, `moonrun 0.1.20261126`
- **Public CI Run (Tagged SHA)**: https://github.com/fantastic357/moons2/actions/runs/49218762627 (`verify` on Ubuntu / macOS / Windows + `oracle-cross-check` with Python `s2sphere` and Go `golang/geo/s2`, all `success`)
- **Published Archive Hygiene**:
  - Verified present in both local zip (`fantastic357-moons2-0.1.0.zip`) and downloaded registry package (`.mooncakes/fantastic357/moons2/`): `LICENSE`, `NOTICE`, `THIRD_PARTY_NOTICES.md`, `LICENSES/LICENSE-GOLANG-GEO-Apache-2.0.txt`, `README.mbt.md`, `README.md`, `moon.mod`, all 8 package directories (`r1`, `r2`, `r3`, `s1`, `s2`, `geojson`, root facade, `cmd/moons2`) with generated `.mbti` files.
  - Verified excluded via `.moonignore`: `release-local/`, `.github/`, `scripts/`, `docs/`, `project-proposal.md`, `submission-proposal.md`, `_build/`, credentials, and temporary build artifacts.

### Independent Public Registry Consumer Check (`0.1.0`)

Executed in clean directory `_build/consumer-checks/registry-0-1-0` (no local workspace redirect) using `moon add fantastic357/moons2@0.1.0`:
- Imported all 7 public library packages (`fantastic357/moons2`, `/r1`, `/r2`, `/r3`, `/s1`, `/s2`, `/geojson`)
- `moon check --deny-warn`: PASS
- `moon test --target wasm-gc`: 1 / 1 PASS
- `moon test --target wasm`: 1 / 1 PASS
- `moon test --target js`: 1 / 1 PASS
- `moon test --target native`: 1 / 1 PASS
