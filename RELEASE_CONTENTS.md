# Publication Package and Release Record

**Maintainer:** Isaac Oguns  
**Repository:** `IsaacDevCraft/AI-Data-Centre-GFM-BESS-UPS-Simulation`  
**Status:** public portfolio candidate; not a validated campus design

## Repository tree

The source tree in this synchronization candidate contains 236 tracked files: the curated MATLAB, Simulink, and PLECS material; reports; figures; selected raw results; validation tables; and a separate Phase 3.2 v0.3 analytical design appendix. The v0.3 appendix adds nine files beyond the earlier compact ZIP. Its two Simulink files are labelled seed/reference models. No integrated v0.3 PLECS campus model or run is claimed.

`CHECKSUMS.sha256` is regenerated for the complete repository tree, excluding the checksum file itself. The 2.24 GB original Phase 3.1 archive, its full raw MAT checkpoints, and earlier preserved releases remain outside this compact repository and unchanged.

## GitHub release asset history

The public pre-release `v0.1.0-candidate` includes the earlier 227-file ZIP `GitHub_Upload_AI-Data-Centre-GFM-BESS-UPS-Simulation_2026-12-08_v5.zip` (32.1 MB; SHA-256 `8bccaaf3386f370e154386f605387623f86073419ea786fc50a751aa2eafe769`). That archive predates the nine-file v0.3 appendix and is preserved as an earlier candidate asset. Its embedded `RELEASE_CONTENTS.md` describes the earlier staging state.

The v7 archive packages the expanded 236-file source tree and remains preserved as an additive candidate asset; it does not replace or delete v5. It includes the nine Phase 3.2 v0.3 design-appendix files, which remain explicitly non-integrated and unvalidated as a campus simulation.

The current 236-file source tree also includes the LinkedIn copy correction committed as `db021e9`. The correction distinguishes the assumed 20 mF, 750 V UPS DC link from the separate assumed 60 mF, 1,250 V BESS DC link, and clarifies the retained campus failures and validation boundaries. A corresponding current-tree archive is named `GitHub_Upload_AI-Data-Centre-GFM-BESS-UPS-Simulation_2026-12-08_v8.zip`, with a `.sha256` sidecar. It is an additional candidate bundle; v5 and v7 remain unchanged. The updated repository tree is the authoritative source listing.

The compact package excludes the 2,237,860,703-byte Phase 3.1 archive and some large raw checkpoints. The original archive SHA-256 is `863D437EA3A4D95C6B5C67FCBE90E30E4F0DC682CFEE59DFFCE129628CB44911`. Do not replace or split that preserved archive without a separately documented release and a recombination-hash check.

## Included material and evidence boundaries

- MATLAB source, selected Simulink models, standalone UPS PLECS models, analysis scripts, and publication builders.
- Parameter audits; simulation result tables; retained failures; convergence and energy-balance evidence.
- Technical reports, learning guide and interview questions, IEEE-style manuscript, case study, carousel, and graphics.
- Phase 3.2 v0.2 one-branch PLECS smoke-test evidence and Phase 3.2 v0.3 analytical design appendix.

The three simulation environments remain separate. The UPS converter bench does not connect electrically to the campus LV node. The v0.3 design appendix has not been compiled or run as an integrated campus model. Campus-level undervoltage and reclosure failures remain, as does the weak-grid MATLAB–Simulink waveform agreement failure. No hardware, HIL, facility, protection-coordination, or grid-code validation is claimed.

## LinkedIn publication state

The project announcement is live, and a separate comment links to the GitHub repository. The public post attachment was not replaced during this repository synchronization. Its version should be checked against the current PDF before citing page-specific content.

## Reuse and dependencies

No open-source license is assigned. Public visibility does not grant reuse rights. MATLAB/Simulink and PLECS, their toolboxes, and vendor libraries are external licensed dependencies and are not redistributed. Paper PDFs are excluded; their citations and DOI links are in the reports.
