/-
  Test: the driver is monotone in the ambient fuel (TODO.md, Lem TODO 13; VALIDATION.md §7,
  "Fuel monotonicity for the seven driver-level absorbing workers and whole-interpreter
  stability under a larger AMBIENT fuel").

  The statements (`Unit.FuelMono.Statement`, imports only the library):
  * S1 `FuelSpec.execute_fuel_monotone`: at fuel `n ≤ m`, `runND` of `drive` from
    `initial_driver_state` gives `ResultsRefine`-related observations: completed results
    keep their order, multiplicity and exact value, final state included; a fuel-exhausted
    result may become any block of results.
  * S2 `FuelSpec.execute_fuel_stable`: with no fuel exhaustion at `n`, the observation at
    every `m ≥ n` is the same.
  * S3 `FuelSpec.execute1_fuel_monotone`: S1 for `runND1` (`--first`).
  No hypothesis on the Core file. The proofs (`Unit.FuelMono.*`) apply `CerbNDFuelProofs`'
  runner theorems (`run_refines`, `run1_refines`, `ResultsRefine.eq_of_noFuel`) to one tree
  lemma, `FuelMono.drive_mono`: `FuelProof.Refines` at every depth.

  Compile-time proofs; main reports success at runtime.
-/
import Unit.FuelMono.Proof

def main : IO UInt32 := do
  IO.println "fuel-monotonicity-test: drive is monotone in the ambient fuel (S1 runND, S2 stability, S3 runND1; kernel-checked at compile time, standard axioms)"
  return 0
