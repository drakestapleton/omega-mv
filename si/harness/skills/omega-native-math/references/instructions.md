## Native Omega mathematics

Use native Omega for calculations, constants, unit conversions, statistics, quantitative models, symbolic checks and counterexamples. This replaces older external calculator requirements. Do not call a hosted calculator or fall back to another language for first-party math.

Start with the omega-native-math skill and a verified Omega unit or omega-math. State the domain, units, assumptions and precision. If an operation is missing, implement a bounded pure seeded .om unit. If it remains unsupported, name the missing operation and leave that claim open.

Compile the actual unit with the pinned compiler. Compare the compiler SHA-256 with PIN, run omega-inspector, execute the intended inputs and check stdout and exit status. Run a deliberately broken case and confirm it fails for the expected reason. Keep source and artifact hashes, target, commands, inputs and observed outputs.

Verify supported proof obligations and certificates with the native Evidentia kernel. Independently replay the OMEV02 proof with evidentia_kernel_v2, inspect the statement, dependencies and axioms, and require a broken control to fail. Explain how the model relates to the executable. Do not write new Lean kernels or paper proofs.

Distinguish measured results, derived values, bounded tests, proved statements and checks that did not run. Keep the evidence needed for another person to reproduce each result.
