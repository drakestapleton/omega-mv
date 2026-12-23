# Omega Principia Versioned Release Contract (`omega-evidentia` v1.0.0)

## Zero-Fork Integration Rule

`omega-evidentia` is the sole canonical upstream repository for `evidentia_kernel`, `evidentia_frontend`, `evidentia_cert`, `evidentia_reval`, `evidentia_interval_core`, `evidentia_gb10_interval`, and `evidentia_gb10_search`. Downstream repositories including `omega-principia` and `accelerated-cure` (`omega-bio`) MUST NEVER fork or copy `src/evidentia_kernel.om` into their source trees. Instead, consumers pin an immutable `omega-evidentia` release tag, git commit SHA, and compiled binary SHA-256 manifest.

## Pinned `v1.0.0` Binary & Provenance Contract

- **Canonical Release Tag:** `v1.0.0`
- **Canonical Interplane Mirror (`git clone`):** `https://interplane.io/drakestapleton/omega-evidentia.git/info/refs`
- **GitHub Mirror:** `https://github.com/drakestapleton/omega-evidentia`
- **Toolchain Pin (`omc`):** `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`
- **Promoted Baseline Provenance:** `src/omega_proof_kernel_su3.om` (`omega-principia` commit `a786cd49ac82f88c2bb5bfccce87eb3e90452e09`, SHA-256 `1a1acaafd64a4ab6d0c8c835cb685616a1de9322728a6e588a114bff8edce660`)
- **Trusted Kernel Binary (`build/evidentia_kernel`):** SHA-256 `1d9c0f07c401fd31213cf76995fcfea2432c4aa24c2eb794eb6c4e1f16c80131` (self-verified via live `/proc/self/exe` hash on every run)
- **Frontend Binary (`build/evidentia_frontend`):** SHA-256 `dc80fa7a87c4ba9fb20fcedd9f04235959f599854483d174231689a037648701`
- **Certificate Engine (`build/evidentia_cert`):** SHA-256 `8c6b9a4f4d1cbcfc50d43217f2b771d53e9a4b2ddeb9db585552c3876b9fbc7e`
- **Re-Validation Ledger (`build/evidentia_reval`):** SHA-256 `0f5ae30af764292a448151c68effec75054e01d489889253256cc0c6d06dca7c`

## Consumption Protocol for `omega-principia`

1. Leave existing `omega-principia/src/omega_proof_kernel_su3.om` untouched so all historical Paper #386 and Owl Library `SHA256SUMS.txt` manifests remain 100% immutable and `OK`.
2. Record `specs/EVIDENTIA_RELEASE_PIN.tsv` in `omega-principia` pinning `release_tag=v1.0.0`, exact `omega-evidentia` commit SHA, and the `build/evidentia_kernel` SHA-256 (`1d9c0f07c401fd31213cf76995fcfea2432c4aa24c2eb794eb6c4e1f16c80131`).
3. New Principia papers using `.espec` / `OMEV01` invoke the pinned external `evidentia_kernel` binary and verify its reported `kernel_sha256` against `specs/EVIDENTIA_RELEASE_PIN.tsv`.
