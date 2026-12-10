import Driver
import CerbFS
import CerbNDFuelProofs

/-!
# Fuel monotonicity of the Lean driver: the statements S1 to S3

The statements were written before the proof, in this repository's vocabulary, by a
party that did not see the proof: `IsFuel`, `NoFuel`,
`CerbND.FuelProof.ResultsRefine` and `ResultsRefine.eq_of_noFuel`
(`CerbNDFuelProofs.lean`); `initial_driver_state` and `drive` (generated
`Driver.lean`); `CerbND.runND`, `CerbND.runND1`. The only new definition is
`execute`, the production call site (`Main.lean`'s `runPipeline`: the
`initial_driver_state` and `drive` lines, as a function of the fuel).

- **S1, `execute_fuel_monotone`:** for all `n ≤ m`, switches, Core file, arguments,
  symbol supply, address-space top and digest, `ResultsRefine (execute n …)
  (execute m …)`. Completed results keep their order, multiplicity and exact value,
  final state included; a fuel-exhausted result may become any block of results.
- **S2, `execute_fuel_stable`:** if `execute n …` has no fuel exhaustion, `execute m
  …` is equal to it for every `m ≥ n`.
- **S3:** S1 with `runND1` (`--first`) in place of `runND`.

No hypothesis on the Core file. This module imports only the library and states the
claims as propositions (`def … : Prop`), so that it carries no proof; `Unit.FuelMono.Proof`
proves them. `executeWith` takes the implementation profile as an instance argument;
`execute` fixes it to `CerberusImpl.defaultImpl`, the value `Main.lean` installs
without `--impl-profile`. The proof module also proves the statements for every
profile (`*_all`).
-/

namespace FuelSpec

open CerbND

set_option autoImplicit false

/-- The production call site (`Main.lean`, `runPipeline`'s `initial_driver_state` and
`drive` lines) as a function of the fuel, for any implementation profile. -/
def executeWith [CerberusImpl.ImplProfile]
    (fuel : Nat)
    (sws : CerbGlobal.Switches)
    (p : file core_run_annotation)
    (args : List String)
    (supply : Nat)
    (top : Int)
    (digest : String) :
    List (nd_status driver_result driver_error driver_state
          × List String × driver_state) :=
  letI := LemFuel.mk fuel
  letI : CerbGlobal.Switches := sws
  let s := (initial_driver_state supply top digest p
              CerbFS.fs_initial_state).1
  CerbND.runND
    (drive p.enumDefs p.tagDefs false p args)
    s

/-- `executeWith` with `runND1` (the first trace, `--first`). -/
def execute1With [CerberusImpl.ImplProfile]
    (fuel : Nat)
    (sws : CerbGlobal.Switches)
    (p : file core_run_annotation)
    (args : List String)
    (supply : Nat)
    (top : Int)
    (digest : String) :
    List (nd_status driver_result driver_error driver_state
          × List String × driver_state) :=
  letI := LemFuel.mk fuel
  letI : CerbGlobal.Switches := sws
  let s := (initial_driver_state supply top digest p
              CerbFS.fs_initial_state).1
  CerbND.runND1
    (drive p.enumDefs p.tagDefs false p args)
    s

/-- **`execute`**: at the production implementation profile. -/
def execute : Nat → CerbGlobal.Switches → file core_run_annotation → List String →
    Nat → Int → String →
    List (nd_status driver_result driver_error driver_state × List String × driver_state) :=
  @executeWith CerberusImpl.defaultImpl

/-- The first-trace `execute`. -/
def execute1 : Nat → CerbGlobal.Switches → file core_run_annotation → List String →
    Nat → Int → String →
    List (nd_status driver_result driver_error driver_state × List String × driver_state) :=
  @execute1With CerberusImpl.defaultImpl

/-- **S1, `execute_fuel_monotone`**. -/
def S1 : Prop :=
  ∀ (n m : Nat)
    (sws : CerbGlobal.Switches)
    (p : file core_run_annotation)
    (args : List String)
    (supply : Nat)
    (top : Int)
    (digest : String)
    (_h : n ≤ m),
    CerbND.FuelProof.ResultsRefine
      (execute n sws p args supply top digest)
      (execute m sws p args supply top digest)

/-- **S2, `execute_fuel_stable`**. -/
def S2 : Prop :=
  ∀ (n m : Nat)
    (sws : CerbGlobal.Switches)
    (p : file core_run_annotation)
    (args : List String)
    (supply : Nat)
    (top : Int)
    (digest : String)
    (_h : n ≤ m)
    (_hc : CerbND.NoFuel
      (execute n sws p args supply top digest)),
    execute n sws p args supply top digest =
    execute m sws p args supply top digest

/-- **S3**: S1 with `runND1` in place of `runND`. -/
def S3 : Prop :=
  ∀ (n m : Nat)
    (sws : CerbGlobal.Switches)
    (p : file core_run_annotation)
    (args : List String)
    (supply : Nat)
    (top : Int)
    (digest : String)
    (_h : n ≤ m),
    CerbND.FuelProof.ResultsRefine
      (execute1 n sws p args supply top digest)
      (execute1 m sws p args supply top digest)

end FuelSpec
