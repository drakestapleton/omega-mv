# Omega Flow M0 Adversarial Mutants and Canonical Identity Fixtures

This directory holds fail-closed negative-control Flow graphs (`m01_dup_comp.om` through `m18_unlifted_domain.om`) and canonical 7-digest identity law fixtures (`id_*.om`).

Every mutant must parse cleanly as valid Flow DSL syntax and be refused by `fv_validate_all` with its exact expected nonzero error code. Mutants M19 (OMFL01 1-bit tamper and truncation) and M20 (trusted boundary digest tamper) are executed directly in `tests/flow/gate_flow.om`.
