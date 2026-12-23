import CerbCall
import CerbDriverConfig
import CerbEscape
import CerbND
import CerbStopSites
import Core_run_aux

/-! # Execute a linked Core file

A library entry independent of the command-line parser, Cabs import, elaboration
and quotation. Both the CLI and clients use the same execution and verdict code.
The unqualified formatter names remain available to existing importers of Main.
-/

set_option autoImplicit true

/-- Driver admission failures use stderr and exit 2 before batch records. -/
def driverRefusal (boundary : CerbStop.Boundary) (item : Option String) (detail : String)
    (mover : CerbStop.NonemptyText) : CerbStop.Refusal :=
  CerbStopSites.refusal boundary item detail mover ⟨"CONTRACT.md §2/§3; VALIDATION.md", by decide⟩

/-- The address-space top's DOMAIN (C4, pre-merge audit + the consumer's review, 2026-09-18): an
    address must fit an LP64 pointer, so `0 < top < 2^(8 · sizeof_pointer)` = `2^64` — derived from
    `CerberusImpl.sizeof_pointer = some 8` (ocaml_implementation.ml `DefaultImpl.sizeof_pointer =
    Some 8`, the fork oracle's converter derives the same bound), not a numeral of its own; a missing
    pointer size (`none`) makes the domain EMPTY — every top is refused (fail-closed). The consumer's
    invariant `MemWF.la_wf` needs `lastAddress ≤ 2^64` and `la_pos` positivity; consumer theorems
    quantify `∀ top` under this domain. -/
def addressSpaceLimit : Nat := match CerberusImpl.sizeof_pointer with
  | some bytes => 2 ^ (8 * bytes)
  | none => 0

namespace RunLinked

/-- A direct caller needs the same fail-stop runtime as the CLI. -/
def requireAbortOnPanic : IO Unit := do
  -- Zero-discrepancy Z2-FL-03 (Z2 audit @ 9e86fe67c; fail-closed hygiene):
  -- a Lean `panic!` — this port's fail-stop mirror of every OCaml
  -- failwith/assert/uncaught exception (CerbFloat.truncToInt, CerbMem.killM
  -- and casePtrval, CerbUtils builtins, CerbDecode, LemLib.failwithI) —
  -- PRINTS and CONTINUES with `default` unless the runtime aborts: without
  -- LEAN_ABORT_ON_PANIC, `(int)NaN` printed `Defined {value: "Specified(0)",
  -- …}` exit 0 where the oracle is an uncaught Z.Overflow, exit 125 — a
  -- crash-to-VALUE conversion, the banned fail-open shape. The runtime tests
  -- PRESENCE of the variable (measured: "1", "0" and "" all abort; unset
  -- continues). Every harness sets it (scripts/common.sh run_cerberus_lean;
  -- LEAN_ABORT_ON_PANIC=1 at each direct invocation) — refuse otherwise.
  match ← IO.getEnv "LEAN_ABORT_ON_PANIC" with
  | some _ => pure ()
  | none =>
    CerbStop.exitRefusals (driverRefusal .abortFlag (some "LEAN_ABORT_ON_PANIC")
      "cerberus-lean: refused — LEAN_ABORT_ON_PANIC is not set: a Lean panic! (this port's fail-stop mirror of every OCaml failwith/assert/uncaught exception) would print and then CONTINUE with a default value, converting a crash into a verdict; set LEAN_ABORT_ON_PANIC=1 (every harness does: scripts/common.sh run_cerberus_lean; see VALIDATION.md, zero-discrepancy Z2-FL-03)"
      ⟨"setting LEAN_ABORT_ON_PANIC in the launching environment", by decide⟩)

/-- Keep CLI admission ahead of input processing, and check direct calls too. -/
def checkCallMode (switchSet : List CerbGlobal.CerbSwitch)
    (callFn : Option (String × List Int)) : IO Unit := do
  if switchSet.contains .inner_arg_temps && callFn.isSome then
    -- Outcome protocol (landed 2026-10-22): a declared driver refusal is a REFUSAL
    -- envelope, boundary `cli`, like `refuseFlag`'s (post-rebase adaptation, 2026-10-26).
    CerbStop.exitRefusals (driverRefusal .cli (some "--call")
      "cerberus-lean: refused — --call: inner_arg_temps is unsupported by CerbCall, whose injected call site implements only Normal_callconv (see CerbCall.lean and SUPPORTED.md)"
      ⟨"a CerbCall call site for the inner_arg_temps calling convention", by decide⟩)

end RunLinked

/-! ## Batch output (differential harness support)

Machine-parseable output mode matching the OCaml driver's `--batch` format
(`backend/common/driver_ocaml.ml`, `string_of_batch_output`), which is also
the format the prototype's `test_interp.sh` parses:

  Defined {value: "Specified(42)", stdout: "", stderr: "", blocked: "false"}
  Undefined {ub: "UB045a_division_by_zero", stderr: "", loc: "..."}
  Error {msg: "..."}

Multiple executions get `EXECUTION i:` header lines, like OCaml.
The `loc:` field is `CerbLocation.simpleLocation` (= `Cerb_location.
simple_location`, driver_ocaml.ml:113/127), the `stderr:` field of an
Undefined line is the KILLED state's accumulated stderr (batch_drive,
driver_ocaml.ml:173-181) and the stdout/stderr fields are `String.escaped`
(batchEscape) — all byte-for-byte with the oracle since the zero-discrepancy
arc (Z-03, Z-72, Z2-P-01; UB location is behaviour [USER 2026-09-03]).
Deviations from OCaml (hand-written latitude, documented):
  - Unspecified/OtherValue payloads print via the arc-10 S3 REAL mirrors of
    String_core.string_of_value (CerbPP.stringFromCore_value; residual
    divergences are enumerated in CerbPP.lean and stay "<...>"-bracketed)
  - the oracle also prints `Time spent: %f seconds` on the TOOL's stderr
    (main.ml:159-160) — not behaviour, not mirrored (zero-discrepancy
    Z2-P-08; every lane filters `^Time spent`)
  - non-UB frontend failures emit an `Error {msg: ...}` line on stdout
    (OCaml puts them on stderr only); fail-closed either way
  - runND returning zero executions emits `Error {msg: "cerberus-lean:
    runND returned no executions"}` + exit 1 where OCaml prints nothing and
    exits 0. DECLARED loud boundary — zero-discrepancy Z-73, RULED
    [USER 2026-09-03] Q8 = A (Q2-10 agreed as recommended): keep the fail-closed
    refusal (a silent exit 0 with no verdict is the fail-open shape the
    working practices ban); the oracle's silent success is an upstream
    question (tray candidate). The fuel arc's `runNDFuel` exhaustion leaf
    has the same shape and inherits this classification. Also declared in
    VALIDATION.md ("Known, LOUD limits of the Lean driver"). -/

/-- OCaml `String.escaped` = `Bytes.unsafe_escape` (the switch's
    `lib/ocaml/bytes.ml:170-212`), by BYTE class: `"` `\\` `\n` `\t` `\r` `\b`
    → the two-character short form; `' ' .. '~'` (32..126) verbatim; every
    other byte → `\ddd`, three DECIMAL digits (`48 + a/100`, `48 + (a/10)
    mod 10`, `48 + a mod 10`). The driver's io strings hold one Char per
    program BYTE (0..255), so the char code IS the byte; the result is pure
    ASCII, hence no UTF-8 re-encoding of bytes >= 0x80 can occur. Zero-
    discrepancy Z2-P-01: the previous subset passed control bytes raw,
    dropped `\b`, and re-encoded 0xC3 0xA9 as four UTF-8 bytes
    (tests/immaculate/libc/zd-z2p01-{stdout,stderr}_escape.c). -/
def batchEscape (s : String) : String :=
  CerbEscape.byteChars s

/-- Batch rendering of the final core value — mirrors OCaml's exit
    selection in batch_drive (driver_ocaml.ml:162-171) composed with
    string_of_batch_exit (driver_ocaml.ml:42-52), which re-wraps the exit
    and prints it with String_core.string_of_value (= Pp_core.pp_value):
    * Specified-integer: case_integer_value → `Specified n` →
      re-wrapped via Impl_mem.integer_ival n (provenance ERASED) →
      pp "Specified(<n>)" — hence the explicit branch here (a direct
      pp of the original value would leak provenance at debug ≥ 3).
    * everything else round-trips to pp_value of the value itself
      (Unspecified included: "Unspecified('<ctype>')", pp_core.ml:304-308). -/
def batchExitValue (v : value) : String :=
  match v with
  | Vloaded (LVspecified (OVinteger ival)) =>
    match eval_integer_value ival with
    | some n => s!"Specified({n})"
    | none => CerbPP.stringFromCore_value v  -- OtherValue arm (driver_ocaml.ml:167)
  | v => CerbPP.stringFromCore_value v

/-- Batch rendering of a driver error — mirrors driver_ocaml.ml:22-30
    (string_of_driver_error). The DErr_memory arm uses the lem-generated
    Show instance for mem_error (driver_ocaml.ml:25-26 calls
    `Mem_common.instance_Show_Show_Mem_common_mem_error_dict.show_method`;
    `Lem_Show.show0` is the same generated method here) so `Error {msg:}`
    lines agree textually with the oracle (arc-14 S1 F1: the previous
    hand-rolled "memory error" summaries were an undocumented divergence,
    visible on the G1 relational kill-paths).
    The DErr_core_run arm mirrors `Pp_errors.string_of_core_run_cause`
    (pp_errors.ml:499-509) text for text (zero-discrepancy Z2-P-05; the
    previous local `Illformed_program: …` renderings were an EXC(a)
    divergence, closed): the four constant strings, and `Unresolved_symbol`
    as `"unresolved symbol: " ^ Pp_ail.pp_id sym ^ " at " ^
    Cerb_location.location_to_string loc` — `pp_id` is
    `Pp_symbol.to_string_pretty` (pp_ail.ml:96; `CerbMem.ppSymbol` is its
    mirror) and `location_to_string` is `CerbLocation.stringFromLocation`.
    The embedded symbol NUMBER inside an Illformed_program payload differs
    by construction (the two supplies' absolute numbering — Z-04/tray 17,
    EXC(a) text). -/
def driverErrorBatchMsg : driver_error → String
  | .DErr_core_run cause =>
    match cause with
    | .Illformed_program s => s!"ill-formed program: `{s}'"        -- pp_errors.ml:500-501
    | .Found_empty_stack s => s!"found an empty stack: `{s}'"      -- :502-503
    | .Reached_end_of_proc => "reached the end of a procedure"     -- :504-505
    | .Unknown_impl => "unknown implementation constant"           -- :506-507
    | .Unresolved_symbol loc sym =>
      s!"unresolved symbol: {CerbMem.ppSymbol sym} at {CerbLocation.stringFromLocation loc}"  -- :508-509
  | .DErr_memory merr => Lem_Show.show0 merr    -- driver_ocaml.ml:25-26
  | .DErr_concurrency s => s!"Concurrency error: {s}"
  | .DErr_other s => s

/-- Bug-hunt BUG-4 (2026-09-29; record `docs/2026-09-29_bug-hunt-fixes-record.md`
    §S4): print a batch `Undefined` line with the `ub:` payload as BYTES. The
    oracle prints the field with `%s` and no escaping
    (`backend/common/driver_ocaml.ml:134-138`, `Printf.bprintf buf "Undefined
    {ub: \"%s\", stderr: \"%s\", loc: \"%s\"}"
    (Undefined.stringFromUndefined_behaviour ub) (String.escaped stderr)
    (Cerb_location.simple_location loc)`), so an `Invalid_format` payload — the
    only UB constructor carrying program data (`undefined.lem:530`, rendered
    `"Invalid_format[" ^ str ^ "]"` at `:1103` from the format string's bytes,
    `formatted.lem:845/859/874`) — reaches stdout as the format's raw bytes. In
    Lean those bytes are byte-carrier Chars (one per C byte, CabsImport
    `getByteStr`); `IO.println` UTF-8-encoded each carrier ≥ 0x80 as two bytes.
    Here every payload Char is written as the one byte it carries. The other
    fields are unchanged: `stderr` is already the `String.escaped` mirror
    (`CerbEscape.byteChars`, callers) and `loc` is the ASCII
    `simple_location` mirror. A payload Char above U+00FF has no OCaml
    counterpart (the producer's byte-domain invariant is broken): refused,
    exit 2, never re-encoded. -/
def validateUndefinedPayload (ub : String) : IO Unit := do
  for c in ub.toList do
    if c.toNat ≥ 256 then
      CerbStop.exitRefusals (driverRefusal .batchUbPayload none
        s!"cerberus-lean: refused — batch UB payload: the undefined-behaviour text holds U+{String.ofList (Nat.toDigits 16 c.toNat)}, outside the byte domain the oracle's byte string can hold (driver_ocaml.ml:134-138 prints the payload's bytes); the byte-carrier invariant of the model's strings is broken (see VALIDATION.md, bug hunt BUG-4)"
        ⟨"preservation of the UB payload byte-carrier invariant", by decide⟩)

def printUndefinedLine (ub : String) (stderr : String) (loc : String) : IO Unit := do
  validateUndefinedPayload ub
  let payload := ub.toList.foldl (fun bytes c => bytes.push c.toNat.toUInt8) ByteArray.empty
  let out ← IO.getStdout
  out.write ("Undefined {ub: \"".toUTF8 ++ payload ++ s!"\", stderr: \"{stderr}\", loc: \"{loc}\"}\n".toUTF8)

/-- Execution with an explicit choice of event history. See `runLinked`
    for the caller's obligations. The CLI selects `cliTrace`. -/
def RunLinked.withTraceMode [LemFuel] [CerberusImpl.ImplProfile] [CerbGlobal.Switches]
    (traceMode : CerbUtils.TraceMode)
    (batch firstTrace : Bool) (addressSpaceTop : Int)
    (callFn : Option (String × List Int)) (traceNodes : Bool)
    (progArgs : List String) (supply : Nat) (digest : String) (coreFile : file Unit) : IO UInt8 := do
  letI : CerbUtils.TraceMode := traceMode
  RunLinked.requireAbortOnPanic
  let switches := CerbGlobal.Switches.switches
  match switches with
  | [] | [.PNVI .AE_UDI] | [.inner_arg_temps] => pure ()
  | _ => CerbStop.exitRefusals (driverRefusal .switches none
      s!"runLinked: unsupported switch set ({CerbDriverConfig.switchReport switches})"
      ⟨"a supported whole switch set as in Main.judgeSwitches", by decide⟩)
  RunLinked.checkCallMode switches callFn
  if coreFile.calling_convention0 != CerbDriverConfig.callingConvention then
    CerbStop.exitRefusals (driverRefusal .cli none
      "runLinked: the linked Core calling convention disagrees with the switch set"
      ⟨"the same switches as at elaboration", by decide⟩)
  if addressSpaceTop ≤ 0 || addressSpaceTop.toNat ≥ addressSpaceLimit then
    CerbStop.exitRefusals (driverRefusal .addressSpaceArg none
      s!"runLinked: address-space top {addressSpaceTop} is outside the pointer domain"
      ⟨"a positive address-space top representable as a pointer", by decide⟩)
  let say (s : String) : IO Unit := unless batch do IO.println s
  -- Step 4: Prepare for execution (mirrors driver_ocaml.ml)
  say "  preparing for execution..."
  let runFile := convert_file coreFile
  -- C1: CerbMem's struct/union layout reads receive runFile.tagDefs by
  -- VALUE (reader_consumer, mem.lem) — no global set is needed or
  -- possible.
  let fsState := CerbFS.fs_initial_state
  -- Entry shape (b), charter section 1.3: the supply-parameterized
  -- pure constructor — one draw (the run-init seed) from the stream.
  -- The address-space top is the run's parameter (the same value the
  -- desugarer was seeded with above).
  let (drSt, _supplyFinal) := initial_driver_state supply addressSpaceTop digest runFile fsState
  say s!"  executing Core..."
  -- Reader seed: execution-slice entry — the linked table, passed as
  -- the value in hand (the load→seed loop is closed).
  -- --call: run the designated function on the injected argument
  -- values via CerbCall.driveCall (drive with the startup symbol
  -- resolved by name + the caller protocol for the parameters)
  -- instead of drive's main-startup path.
  -- argv — pipeline.ml:598,602: ("cmdname" :: args) both batch and
  -- non-batch; progArgs is the parsed --args list (empty without the
  -- flag, so the historical ["cmdname"] argv is byte-unchanged).
  let driverAction := match callFn with
    | none => drive runFile.enumDefs runFile.tagDefs false runFile ("cmdname" :: progArgs)
    | some (fname, argInts) =>
      CerbCall.driveCall runFile.enumDefs runFile.tagDefs digest runFile fname
        (argInts.map CerbCall.intValue)
  -- --first (arc-5 S3): single-trace runner for programs whose exhaustive
  -- trace set is combinatorially large (libxml2-scale differentials);
  -- see CerbND.runND1 for the OCaml counterpart + divergence record.
  -- --trace-nodes (arc-7 S3): branch-0 single trace + ND-node labels on
  -- stdout (Step-coverage evidence instrument; see CerbND.runND1Trace).
  let (nodeLabels, execs) :=
    if traceNodes then
      CerbND.runND1Trace (fun (k : step_kind) => Lem_Show.show0 k)
        driverAction drSt
    else
      ([], if firstTrace then CerbND.runND1 driverAction drSt
           else CerbND.runND driverAction drSt)
  -- Admission is atomic with respect to final batch output: a later bad UB
  -- payload cannot leave earlier Defined/ModelFailure records on stdout.
  if batch then
    for (status, _, _) in execs do
      match status with
      | .Killed _ (.Undef0 _ (ub :: _)) =>
        validateUndefinedPayload (stringFromUndefined_behaviour ub)
      | _ => pure ()
  for l in nodeLabels do
    IO.println s!"NODE {l}"
  if batch then
    if execs.length == 0 then
      IO.println "Error {msg: \"cerberus-lean: runND returned no executions\"}"
      return 1
    let multiple := execs.length > 1
    let mut idx := 0
    for (status, _trace, _finalSt) in execs do
      if multiple then IO.println s!"EXECUTION {idx}:"
      match status with
      | .Active result =>
        IO.println s!"Defined \{value: \"{batchExitValue result.dres_core_value}\", stdout: \"{batchEscape result.dres_stdout}\", stderr: \"{batchEscape result.dres_stderr}\", blocked: \"{if result.dres_blocked then "true" else "false"}\"}"
      | .Killed st reason =>
        -- batch_drive (driver_ocaml.ml:173-181): every Killed arm carries
        -- `String.concat "" (Dlist.toList dr_st.core_state.io.stderr)` —
        -- the KILLED state's accumulated stderr; the plain batch printer
        -- renders it on the Undefined line only (:127 `String.escaped
        -- stderr`; the Error line :138 prints msg alone). Zero-discrepancy
        -- Z-72: this printed `stderr: ""` literally.
        let killedStderr := batchEscape
          (lemListFoldr String.append "" (toList st.core_state0.io.stderr))
        match reason with
        | .Undef0 _loc [] =>
          -- OCaml batch_drive parity: empty UB list is an Error
          IO.println "Error {msg: \"[empty UB, probably a cerberus BUG]\"}"
        | .Undef0 loc (ub :: _) =>
          -- OCaml batch_drive parity: first UB only; loc via simple_location (Z-03)
          printUndefinedLine (stringFromUndefined_behaviour ub) killedStderr (CerbLocation.simpleLocation loc)
        | .Error0 loc msg =>
          if loc == CerbFail.modelFailStopLoc then
            IO.println (CerbFail.batchRecord msg)
          else IO.println s!"Error \{msg: \"{msg}\"}"
        | .Other err =>
          IO.println s!"Error \{msg: \"{driverErrorBatchMsg err}\"}"
      idx := idx + 1
    -- Exit code per OCaml main.ml runM: single Defined → 0,
    -- single Undefined/Error → 1, multiple executions → 0.
    match execs with
    | [(.Active _, _, _)] => return 0
    | [(.Killed _ _, _, _)] => return 1
    | _ => return 0
  else
    IO.println s!"  executions: {execs.length}"
    for (status, _trace, _finalSt) in execs do
      match status with
      | .Active result =>
        IO.println s!"  result: Active"
        match result.dres_core_value with
        | Vloaded (LVspecified (OVinteger ival)) =>
          match eval_integer_value ival with
          | some n => IO.println s!"  return value: {n}"
          | none => IO.println s!"  return value: (could not evaluate)"
        | _ => IO.println s!"  return value: (non-integer)"
      | .Killed _st reason =>
        match reason with
        | .Undef0 loc ubs =>
          IO.println s!"  result: Killed (undefined behaviour)"
          IO.println s!"    at: {CerbLocation.stringFromLocation loc}"
          for ub in ubs do
            IO.println s!"    ub: {stringFromUndefined_behaviour ub}"
        | .Error0 loc msg =>
          IO.println s!"  result: Killed ({if loc == CerbFail.modelFailStopLoc then "model fail-stop" else "error"}: {msg})"
          IO.println s!"    at: {CerbLocation.stringFromLocation loc}"
        | .Other err =>
          match err with
          | .DErr_core_run cause =>
            let causeStr := match cause with
              | .Illformed_program s => s!"Illformed_program: {s}"
              | .Found_empty_stack s => s!"Found_empty_stack: {s}"
              | .Reached_end_of_proc => "Reached_end_of_proc"
              | .Unknown_impl => "Unknown_impl"
              | .Unresolved_symbol loc (Symbol _ n _) =>
                s!"Unresolved_symbol: Symbol(_, {n}, _) at {CerbLocation.stringFromLocation loc}"
            IO.println s!"  result: Killed (core_run error: {causeStr})"
          | .DErr_memory merr =>
            match merr with
            | .MerrInternal s => IO.println s!"  result: Killed (memory internal: {s})"
            | .MerrOther s => IO.println s!"  result: Killed (memory other: {s})"
            | .MerrOutsideLifetime s => IO.println s!"  result: Killed (outside lifetime: {s})"
            | .MerrAccess _ _ => IO.println s!"  result: Killed (memory access error)"
            | _ => IO.println s!"  result: Killed (memory error)"
          | .DErr_concurrency s => IO.println s!"  result: Killed (concurrency: {s})"
          | .DErr_other s => IO.println s!"  result: Killed (other: {s})"
    return 0

/-- Convert and execute a linked, elaborated Core file using the CLI's output
    and exit conventions. Use the same profile, switches and address-space top
    as elaboration. Pass its remaining fresh supply and the run digest.
    A named call requires the normal calling convention, a non-variadic
    definition with integer parameters and a signed int return type, and
    one integer per parameter. Unsupported signatures are driver errors.
    Without a named call, execution starts at main with "cmdname" prepended
    to progArgs.

    Clients must validate inputs before linking. In particular, apply
    Main.refuseLibraryLocations or its equivalent at Cabs import, when the
    runtime root and original source paths are still available.

    This is a process entry point. Admission refusals write to stderr and exit
    2. Launch with LEAN_ABORT_ON_PANIC=1. In batch mode all UB payloads are
    checked before the first verdict or node label is emitted. -/
def runLinked [LemFuel] [CerberusImpl.ImplProfile] [CerbGlobal.Switches]
    (batch firstTrace : Bool) (addressSpaceTop : Int)
    (callFn : Option (String × List Int)) (traceNodes : Bool)
    (progArgs : List String) (supply : Nat) (digest : String) (coreFile : file Unit) : IO UInt8 :=
  RunLinked.withTraceMode CerbUtils.libraryTrace batch firstTrace addressSpaceTop callFn
    traceNodes progArgs supply digest coreFile
