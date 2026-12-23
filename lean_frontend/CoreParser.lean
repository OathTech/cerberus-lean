import CerbStopSites
/-
  Core text parser for Cerberus .core and .impl files.
  Uses Lean's Std.Internal.Parsec.String combinator library.

  Parses the Core IR text format as defined by parsers/core/core_parser.mly.
-/

import Std.Internal.Parsec
import Std.Internal.Parsec.String
import Std.Data.HashMap
import Core
import Ctype

set_option autoImplicit true

namespace CoreParser

abbrev P := Std.Internal.Parsec.String.Parser

open Std.Internal.Parsec Std.Internal.Parsec.String

/-! ## Lexer -/

section Lexer

private def isIdentStart (c : Char) : Bool := c.isAlpha || c == '_'
private def isIdentCont (c : Char) : Bool :=
  c.isAlpha || c.isDigit || c == '_'

/-- Skip line comment (-- to end of line) -/
partial def skipLineComment : P Unit := do
  match ← peek? with
  | some '\n' | none => return
  | _ => skip; skipLineComment

/-- Skip block comment ({- ... -}), no nesting (matches OCaml lexer) -/
partial def skipBlockComment : P Unit := do
  match ← peek? with
  | none => fail "unterminated block comment"
  | some '-' => skip; match ← peek? with
    | some '}' => skip
    | _ => skipBlockComment
  | _ => skip; skipBlockComment

/-- Skip whitespace and comments -/
partial def lexWs : P Unit := do
  ws
  -- Try to consume a line comment (--)
  let commentFound ← attempt (do
    skipChar '-'; skipChar '-'; skipLineComment; pure true) <|> pure false
  if commentFound then lexWs; return
  -- Try to consume a block comment ({- ... -})
  let blockFound ← attempt (do
    skipChar '{'; skipChar '-'; skipBlockComment; pure true) <|> pure false
  if blockFound then lexWs; return

/-- Is c in [a-zA-Z_]? Uses explicit ranges to avoid compiler char-class interference. -/
@[noinline] private def isIdentStartChar (c : Char) : Bool :=
  (c.val ≥ 97 && c.val ≤ 122) || (c.val ≥ 65 && c.val ≤ 90) || c.val == 95

/-- Is c in [a-zA-Z0-9_]? Uses explicit ranges. -/
@[noinline] private def isIdentContChar (c : Char) : Bool :=
  (c.val ≥ 97 && c.val ≤ 122) || (c.val ≥ 65 && c.val ≤ 90) ||
  (c.val ≥ 48 && c.val ≤ 57) || c.val == 95

/-- Parse an identifier: [a-zA-Z_][a-zA-Z0-9_]* -/
def lexIdent : P String := do
  let c ← satisfy isIdentStartChar
  let rest ← manyChars (satisfy isIdentContChar)
  let name := String.singleton c ++ rest
  lexWs
  return name

/-- Parse a keyword (identifier that must match exactly) -/
def lexKw (s : String) : P Unit := do
  let id ← attempt lexIdent
  if id != s then fail s!"expected '{s}', got '{id}'"

/-- Parse a symbol/punctuation and skip trailing whitespace -/
def lexSym (s : String) : P Unit := do
  let _ ← pstring s
  lexWs

/-- Result of parsing a numeric literal: either integer or floating-point. -/
inductive NumLit where
  | int : Int → NumLit
  | float : Float → NumLit

private def decimalDigits (s : String) : Nat :=
  s.foldl (fun acc c => acc * 10 + (c.toNat - '0'.toNat)) 0

/-- In library source an integer token ends at the first non-digit
    (core_lexer.mll:290–291). In particular `17else` and `17end` do
    not begin an exponent. A preceding minus is a separate operator. -/
private def lexSourceInt : P Int := do
  let digits ← many1Chars digit
  lexWs
  return ↑(decimalDigits digits)

/-- Parse a numeric literal (integer or float).
    Integer: [0-9]+
    Float: [0-9]+.[0-9]* or [0-9]+[eE][+-]?[0-9]+ or [0-9]+.[0-9]*[eE][+-]?[0-9]+
    Matches what OCaml's string_of_float produces: 0., 3.14, 1e-06, 1e+308, etc.
    (The OCaml Core grammar has NO float literal — core_lexer.mll:290-291 lexes
    digits only; floats reach this parser solely through the pp dump.)
    NAMED DEVIATION N3 (VALIDATION.md §2b; Z2-CP-02, bug hunt BUG-5): `string_of_float` is `%.12g` (pp_core.ml:282), so
    the pinned dump is LOSSY for a double needing more than 12 significant digits. Measured (bug-hunt
    fixes record §S5): the ONE lossy literal is tests/libc/libc.core:60849 `1.84467440737e+19`, i.e.
    `0x1p64` (runtime/libc/src/internal.c:303), parsed back 9551872 below 2^64, so Lean's strtod sets
    ERANGE near DBL_MAX where the oracle does not. (This note used to blame FLT_MAX at `:41698`,
    wrongly: `3.40282347e+38` is FLT_MAX's 9-digit source spelling and round-trips.) Registered, not
    fixed ([USER 2026-09-30] option (3)): scripts/check_libc_float_literals.py pins every float
    literal of the dump to a reviewed register. No special printing mode for the dump ([USER
    2026-09-30]: no special-case fixes that work only for the dump); movers: a round-tripping Core printer everywhere, or
    building libc from its C sources instead of a text dump (TODO.md). -/
partial def lexNumLit : P NumLit := do
  let neg ← match ← peek? with
    | some '-' => skip; pure true
    | _ => pure false
  let intPart ← many1Chars digit
  -- Check for fractional part or exponent (makes it a float)
  let mut isFloat := false
  let mut acc := intPart
  match ← peek? with
  | some '.' =>
    skip; isFloat := true
    let fracPart ← manyChars digit
    acc := acc ++ "." ++ fracPart
  | _ => pure ()
  match ← peek? with
  | some 'e' | some 'E' =>
    skip; isFloat := true
    let sign ← match ← peek? with
      | some '+' => skip; pure "+"
      | some '-' => skip; pure "-"
      | _ => pure ""
    let expPart ← many1Chars digit
    acc := acc ++ "e" ++ sign ++ expPart
  | _ => pure ()
  lexWs
  if isFloat then
    let s := if neg then "-" ++ acc else acc
    return .float (CerbFloat.of_string s)
  else
    let n := decimalDigits intPart
    return .int (if neg then -↑n else ↑n)

/-- Parse an integer literal. Fails on float literals. -/
def lexInt : P Int := do
  match ← lexNumLit with
  | .int n => return n
  | .float _ => fail "expected integer, got float"

/-- Helper for lexStr: parse string body after opening quote — mirrors
    core_lexer.mll:257-274 `cstring`: an `s_char` is any char but `"`, `\\`
    and NEWLINE, or one of the escape sequences `\' \" \? \\ \a \b \f \n
    \r \t \v` (:257-259), each kept VERBATIM (the token is the concatenation
    of the lexemes, :296-297 — no decoding). Zero-discrepancy Z2-CP-07: this
    decoded `\n \t \\ \"` to their characters, mapped any other `\c` to `c`
    and accepted raw newlines. Fail-closed now: an unlisted escape or a
    newline is a lexer error, as on the oracle. -/
private partial def lexStrGo (acc : String) : P String := do
  let c ← any
  if c == '"' then lexWs; return acc
  else if c == '\n' then fail "CoreParser: newline inside a string literal (core_lexer.mll:266 s_char excludes '\\n'; zero-discrepancy Z2-CP-07)"
  else if c == '\\' then
    let c2 ← any
    if c2 == '\'' || c2 == '"' || c2 == '?' || c2 == '\\' || c2 == 'a' || c2 == 'b'
        || c2 == 'f' || c2 == 'n' || c2 == 'r' || c2 == 't' || c2 == 'v' then
      lexStrGo ((acc.push '\\').push c2)
    else fail s!"CoreParser: unknown escape sequence \\{c2} in a string literal (core_lexer.mll:257-259; zero-discrepancy Z2-CP-07)"
  else lexStrGo (acc.push c)

/-- Parse a double-quoted string -/
partial def lexStr : P String := do
  skipChar '"'
  lexStrGo ""

/-- Parse a triple-angle-bracket string <<<name>>> -/
def lexTripleAngle : P String := do
  lexSym "<<<"
  let name ← manyChars (satisfy (· != '>'))
  lexSym ">>>"
  return name

/-- Parse an angle-bracket string <<name>> -/
def lexDoubleAngle : P String := do
  lexSym "<<"
  let name ← manyChars (satisfy (· != '>'))
  lexSym ">>"
  return name

private def isDummyChar (c : Char) : Bool :=
  isIdentCont c || " .:-=<>()".contains c

/-- Library source uses a single lexer token for each of these names.
    Whitespace and comments immediately inside the angles are data.
    See core_lexer.mll, error_name and ub_name. -/
private def lexSourceAngle (isError : Bool) : P String := do
  let _ ← pstring (if isError then "<<<" else "<<")
  let name ← manyChars (satisfy (· != '>'))
  lexSym (if isError then ">>>" else ">>")
  if name.all isIdentCont then return name
  if !isError && name.startsWith "DUMMY(" && name.endsWith ")" && name.all isDummyChar then
    return name
  fail "invalid characters in library error or undefined behaviour name"

/-- Parse an impl constant <name> -/
def lexImpl : P String := do
  skipChar '<'
  let name ← manyChars (satisfy (· != '>'))
  skipChar '>'
  lexWs
  return name

end Lexer

/-! ## Helper utilities -/

/-- Column (0-based, in characters) of raw position `p` within `s`
    (layout-sensitive `;` sequencing — see the note above pExprSeq). -/
private partial def colOfAux (s : String) (p : _root_.String.Pos.Raw) (n : Nat) : Nat :=
  if p.byteIdx == 0 then n
  else
    let p' := String.Pos.Raw.prev s p
    if String.Pos.Raw.get s p' == '\n' then n else colOfAux s p' (n + 1)

/-- Current column (whitespace/comments already consumed by the previous
    token's trailing lexWs, so this is the next token's column). The
    parser state is `Sigma String.Pos` (Std.Internal.Parsec.String). -/
private def getCol : P Nat := fun it =>
  .success it (colOfAux it.1 it.2.offset 0)

/-- Current BYTE offset (zero-discrepancy Z-01 Pos row): the position the
    OCaml lexer's `pos_cnum` would report here — whitespace/comments before
    the next token were consumed by the previous token's trailing lexWs. -/
private def getByte : P Nat := fun it => .success it it.2.offset.byteIdx

/-- The byte offset just AFTER the last token (menhir's `$endpos`): the
    current position minus the trailing whitespace the last token's lexWs
    consumed. Exact whenever that trailing run is whitespace only; a `--`
    comment between the token and here would be included (the `$endpos`
    of a Core action in std.core is never followed by a comment on the same
    line — grep-verified on std.core; a corner inside the Z-01 residual). -/
private def backOverWs (s : String) (p : _root_.String.Pos.Raw) (fuel : Nat) : Nat :=
  match fuel with
  | 0 => p.byteIdx
  | fuel + 1 =>
    if p.byteIdx == 0 then 0
    else
      let p' := String.Pos.Raw.prev s p
      let c := String.Pos.Raw.get s p'
      if c == ' ' || c == '\t' || c == '\n' || c == '\r' then backOverWs s p' fuel else p.byteIdx

private def lastTokenEndByte : P Nat := fun it =>
  .success it (backOverWs it.1 it.2.offset it.2.offset.byteIdx)

/-- A position MARKER: `file = ""`, `line = 0`, `col = <byte offset>` — the
    parse-time form of a `region ($startpos, $endpos)`; resolved to
    (line, column) against the input's newline table by `stampLibraryFile`
    (library files) or erased back to `Loc.unknown` by `parseFile` (see
    the Z-01 section below). -/
private def markerLoc (b e : Nat) : CerbLocation.Loc :=
  .region { file := "", line := 0, col := b, lexingFile := "", lexingLine := 0 }
          { file := "", line := 0, col := e, lexingFile := "", lexingLine := 0 } .noCursor

/-- Intern a raw name. The collision check at parseRaw guards distinct
    spellings in one input. Library-local binders get fresh IDs later. -/
private def mkSym (name : String) : sym :=
  Symbol "" name.hash.toNat (SD_Id name)

/-- The symbol for a top-level name or import, and for every occurrence
    in the unscoped dump reader (`parseFile`). Used by the libc loader
    (Main.loadLibc, arc-6 S1) to rekey oracle-side metadata onto the
    symbols the parsed libc bodies reference. -/
def internSym (name : String) : sym := mkSym name

/-- The unknown location placeholder. -/
private def loc0 : CerbLocation.Loc := CerbLocation.unknown

/-- Default annotation list with unknown location. -/
private def annots0 : List annot := [Aloc loc0]

/-- The VALUE keywords — `True`/`False`/`Unit` (core_lexer.mll:70-72), the
    spellings that pPexprAtom reads as the constants `Vtrue`/`Vfalse`/`Vunit`.
    (Not the whole keyword table: the pretty-printer prints every symbol
    PLAIN (`to_string_pretty`), so a C identifier that happens to be a Core
    keyword is a legitimate binder in the dump — tests/libc/libc.core has
    `glob builtin` and 57 parameters named `alloc` — and the oracle never
    re-lexes the dump; refusing those would refuse the libc pin. Only the
    value keywords change a program's MEANING silently in atom position.) -/
private def coreValueKeywords : List String := ["True", "False", "Unit"]

/-! ## Runtime syntax and printed Core

The runtime is parsed from source by the OCaml driver. Its grammar is
independent of layout. The libc dump instead has to recover structure
lost by the printer. Pass the input kind through the mutually recursive
parsers, with no default instance. Only the public entry points select it. -/

private class inductive InputKind where
  | library
  | dump

private def InputKind.isDump : InputKind → Bool
  | .dump => true
  | .library => false

/-- Names which cannot be SYM in source (core_lexer.mll:9–206,
    303–328). Match whole identifiers. The printer has a different
    vocabulary. In particular, keep the dump's binder checks separate. -/
private def sourceKeywords : List String :=
  ["const", "_Atomic", "_Bool", "char", "double", "float", "int", "ichar", "long",
   "long_double", "long_long", "short", "signed", "struct", "union", "unsigned", "void",
   "int8_t", "int16_t", "int32_t", "int64_t", "uint8_t", "uint16_t", "uint32_t", "uint64_t",
   "intptr_t", "intmax_t", "uintptr_t", "uintmax_t", "size_t", "ptrdiff_t", "integer",
   "floating", "pointer", "array", "cfunction", "unit", "boolean", "ctype", "loaded",
   "storable", "eff", "NULL", "Unit", "True", "False", "Ivmax", "Ivmin", "Ivsizeof",
   "Ivalignof", "IvCOMPL", "IvAND", "IvOR", "IvXOR", "Specified", "Unspecified", "Cfunction",
   "Array", "Fvfromint", "Ivfromfloat", "IvMaxAlignment", "not", "undef", "error", "let", "in",
   "if", "then", "else", "pure", "unseq", "weak", "strong", "save", "run", "bound", "nd", "par",
   "array_shift", "member_shift", "case", "of", "end", "pcall", "ccall", "memop",
   "__conv_int__", "wrapI_add", "wrapI_sub", "wrapI_mul", "wrapI_shl", "wrapI_shr",
   "catch_exceptional_condition_add", "catch_exceptional_condition_sub",
   "catch_exceptional_condition_mul", "catch_exceptional_condition_shl",
   "catch_exceptional_condition_shr", "create", "create_readonly", "alloc", "free", "kill",
   "store", "store_lock", "load", "seq_rmw", "seq_rmw_with_forward", "rmw", "fence", "def",
   "glob", "fun", "proc", "seq_cst", "relaxed", "release", "acquire", "consume", "acq_rel",
   "is_scalar", "is_integer", "is_signed", "is_unsigned", "are_compatible", "PtrEq", "PtrNe",
   "PtrLt", "PtrGt", "PtrLe", "PtrGe", "Ptrdiff", "IntFromPtr", "PtrFromInt",
   "PtrValidForDeref", "PtrWellAligned", "PtrArrayShift", "PtrMemberShift", "Memcpy", "Memcmp",
   "Realloc", "Va_start", "Va_copy", "Va_arg", "Va_end", "Copy_alloc_id", "ailname",
   "ail_ctype", "builtin", "rem_t", "rem_f", "neg", "_"]

section
variable [inputKind : InputKind]

/-- Match SYM in source and the printer's identifiers in a dump. -/
private def lexName : P String := do
  let name ← lexIdent
  if !inputKind.isDump && sourceKeywords.contains name then
    fail s!"CoreParser: reserved symbol `{name}` in library source"
  return name

private def dumpOnly (parser : P α) : P α :=
  if inputKind.isDump then parser else fail "unexpected printer syntax in library source"

/-- The lexer validates impl_name before scan_impl handles the open
    builtin_ family. Keep this check at uses and declarations alike. -/
private def isImplChar (c : Char) : Bool := isIdentCont c || c == '.'

private def lexImplToken : P String := do
  let name ← lexImpl
  unless inputKind.isDump || name.all isImplChar do
    fail "invalid implementation name in library source"
  return name

/-- In source, contiguous [] is BRACKETS, never LBRACKET RBRACKET. -/
private def lexLeftBracket : P Unit := do
  skipChar '['
  unless inputKind.isDump do notFollowedBy (skipChar ']')
  lexWs

/-- Parse an identifier into a `sym`. -/
private def lexSymId : P sym := do
  let name ← lexName
  -- TRIPWIRE (zero-discrepancy Z2-CP-17): a binder/declaration spelled
  -- `True`/`False`/`Unit` (a C identifier reaching the dump plain) would be
  -- read as the VALUE wherever it is used in atom position — a silently
  -- different program; refuse the name instead.
  if coreValueKeywords.contains name then
    fail s!"CoreParser: the name `{name}` is a Core value keyword (core_lexer.mll:70-72) — its uses would parse as the constant, not the symbol (zero-discrepancy Z2-CP-17)"
  -- TRIPWIRE (zero-discrepancy Z2-CP-01): in atom position `inf`/`nan` are
  -- the pp's spellings of the IEEE infinities/NaN (pPexprAtom below), so a
  -- BINDER or declared name spelled that way would be silently shadowed
  -- by a float value. Refuse them in dumps. Library source can bind both.
  if inputKind.isDump && (name == "inf" || name == "nan") then
    fail s!"CoreParser: the name `{name}` is reserved — the pretty-printer renders the float infinities/NaN as this identifier (pp_core.ml:279-282 string_of_float; zero-discrepancy Z2-CP-01)"
  return mkSym name

/-- Parse a comma-separated list using the given element parser. -/
private partial def sepByComma (p : P α) : P (List α) := do
  match ← attempt (some <$> p) <|> pure none with
  | none => return []
  | some first =>
    let mut acc := [first]
    while true do
      match ← attempt (some <$> (do lexSym ","; p)) <|> pure none with
      | some x => acc := acc ++ [x]
      | none => break
    return acc

/-- Parse a non-empty comma-separated list using the given element parser. -/
private partial def sepByComma1 (p : P α) : P (List α) := do
  let first ← p
  let mut acc := [first]
  while true do
    match ← attempt (some <$> (do lexSym ","; p)) <|> pure none with
    | some x => acc := acc ++ [x]
    | none => break
  return acc

/-- Extract the element type of an annotated list type. OCaml
    `ensure_list_core_base_type` (core_parser.mly:68-71) FAILS on a non-list
    annotation; DECLARED divergence (zero-discrepancy Z2-CP-11, the one arm
    kept): the pretty-printer prints a `Cnil` as `[]: <ELEMENT bTy>`
    (pp_core.ml:464, `pp_core_base_type bTy` of the ctor's element type —
    libc.core ×3), which the oracle's own grammar would reject, so the
    element-type spelling MUST be accepted for the dump to load; the
    fallback is restricted to that input kind. -/
private def ensureListBTy : core_base_type → P core_base_type
  | BTy_list bTy => pure bTy
  | bTy => dumpOnly (pure bTy)

/-- Build a list pattern from a list of patterns. -/
private def mkListPat (bTy : core_base_type) : List (generic_pattern sym) → generic_pattern sym
  | [] => Pattern [] (CaseCtor (Cnil bTy) [])
  | p :: ps => Pattern [] (CaseCtor Ccons [p, mkListPat bTy ps])

/-- Map an impl constant name string to implementation_constant — the mirror
    of `scan_impl` (parsers/core/core_lexer.mll:209-219): the FULL lexeme
    `<name>` is looked up in `Implementation.impl_map` (implementation.lem:
    306-337, the generated `impl_map` — the same table both backends read);
    otherwise a `<builtin_…>` lexeme is `BuiltinFunction` of the stripped
    name (`remove_prefix ~prefix:"<builtin_" ~trim_end:1`); anything else
    raises `Core_lexer_invalid_implname` there and is an error here.
    Zero-discrepancy Z2-CP-08 / literal census #19: the hand table that stood
    here FAILED OPEN (an unknown name became `BuiltinFunction s`) and
    mis-mapped several impl_map keys (`<sizeof>`, `<Ctype.min>`, the dotted
    `<Characters.*>`/`<Environment.*>` forms, …) — unreachable on the
    shipped std.core/impl/libc.core token sets (arc-5 audit 1), fixed at the
    source now. -/
def pImplConstant (s : String) : Except String implementation_constant :=
  match fmapLookupBy defaultCompare ("<" ++ s ++ ">") impl_map with
  | some ic => .ok ic
  | none =>
    if s.startsWith "builtin_" then .ok (BuiltinFunction (s.drop "builtin_".length).toString)
    else .error s!"CoreParser: invalid implementation-constant name <{s}> (core_lexer.mll:209-219 Core_lexer_invalid_implname; zero-discrepancy Z2-CP-08)"

/-- The pre-Z2 hand table, kept ONLY as a cross-check of the generated
    map's coverage of the spellings the shipped std.core/.impl use
    (see `implTableAgrees`). -/
private def pImplConstantLegacy (s : String) : implementation_constant :=
  if s == "Sizeof" then Sizeof
  else if s == "Alignof" then Alignof
  else if s == "Ctype_min" then Ctype_min
  else if s == "Ctype_max" then Ctype_max
  else if s == "SHR_signed_negative" then SHR_signed_negative
  else if s == "Bitwise_complement" then Bitwise_complement
  -- Double-underscore format (legacy)
  else if s == "Integer__encode" then Integer__encode
  else if s == "Integer__decode" then Integer__decode
  else if s == "Integer__conv_nonrepresentable_signed_integer" then
    Integer__conv_nonrepresentable_signed_integer
  else if s == "Characters__bits_in_byte" then Characters__bits_in_byte
  else if s == "Characters__plain_char_is_signed" then Characters__plain_char_is_signed
  -- Dot format (actual file format)
  else if s == "Integer.encode" then Integer__encode
  else if s == "Integer.decode" then Integer__decode
  else if s == "Integer.conv_nonrepresentable_signed_integer" then
    Integer__conv_nonrepresentable_signed_integer
  else if s == "bits_in_byte" then Characters__bits_in_byte
  else if s == "plain_char_is_signed" then Characters__plain_char_is_signed
  else if s == "Plain_bitfield_sign" then Plain_bitfield_sign
  -- OCaml scan_impl (parsers/core/core_lexer.mll:209-219): names not in
  -- Implementation.impl_map must carry a `builtin_` prefix, which is
  -- STRIPPED (`remove_prefix ~prefix:"<builtin_"`) — `<builtin_printf>`
  -- lexes to `Impl (BuiltinFunction "printf")`. The run-time dispatchers
  -- match the STRIPPED name (core_reduction.lem:963-1084 "errno"/
  -- "generic_ffs"/..., core_reduction_aux.lem:8-42 is_fs_function
  -- "printf"/...); an unstripped "builtin_printf" matches nothing and
  -- falls into the process_impl_proc catch-all error.
  --
  -- PRECISE DIVERGENCE SCOPE (arc-5 audit 1, F3): the final fallback
  -- below FAILS OPEN — any unknown non-builtin name parses as
  -- `BuiltinFunction s`, where OCaml's scan_impl RAISES
  -- (Core_lexer_invalid_implname, core_lexer.mll:209-219). Moreover the
  -- OCaml impl_map keys beyond the ones matched above — `<sizeof>`,
  -- `<alignof>`, `<Ctype.min>`/`<Ctype.max>`, the dotted
  -- `<Characters.*>` forms, `<Environment.*>`, `<Bitfield_other_types>`,
  -- `<Atomic_bitfield_permitted>` (implementation.lem:306-337) — hit
  -- that fallback and parse to the WRONG constructor. All confirmed
  -- unreachable from the shipped std.core + gcc impl by exhaustive
  -- enumeration of the `<...>` tokens they contain (arc-5 audit 1).
  else if s.startsWith "builtin_" then
    BuiltinFunction (s.drop "builtin_".length).toString
  else BuiltinFunction s

/-- Helper for strContains: check substring match -/
private def strContainsGo : List Char → List Char → Nat → Bool
  | [], _, _ => false
  | hs, n, nLen =>
    if hs.length < nLen then false
    else if hs.take nLen == n then true
    else match hs with
      | [] => false
      | _ :: rest => strContainsGo rest n nLen

/-- Check if needle appears as a substring of haystack. -/
private def strContains (haystack needle : String) : Bool :=
  let h := haystack.toList
  let n := needle.toList
  let nLen := n.length
  h.length >= nLen && strContainsGo h n nLen

/-- The iop of a `wrapI_*` / `catch_exceptional_condition_*` keyword — EXACT
    suffix table, mirroring the five keywords of core_lexer.mll:119-128
    (`_add _sub _mul _shl _shr`, WRAPI/CATCH_EXCEPTIONAL_CONDITION tokens).
    Any other spelling — including the `_div`/`_rem_t` the pretty-printer
    CAN emit (pp_core.ml:418-419, a pp/lexer mismatch upstream) — lexes as
    a plain SYM on the oracle. Source resolves it as a variable or
    call. Dumps refuse unknown suffixes. Zero-discrepancy Z2-CP-09: the previous
    substring match defaulted anything unknown to `IOpAdd` (fail-open). -/
private def pIopFromStr (kw : String) (s : String) : Except String iop :=
  if s == kw ++ "_add" then .ok IOpAdd
  else if s == kw ++ "_sub" then .ok IOpSub
  else if s == kw ++ "_mul" then .ok IOpMul
  else if s == kw ++ "_shl" then .ok IOpShl
  else if s == kw ++ "_shr" then .ok IOpShr
  else .error s!"CoreParser: `{s}` is not one of the five {kw}_(add|sub|mul|shl|shr) keywords (core_lexer.mll:119-128; zero-discrepancy Z2-CP-09)"

-- Type abbreviations for readability
private abbrev PE := generic_pexpr Unit sym
private abbrev PE_ := generic_pexpr_ Unit sym
private abbrev Pat := generic_pattern sym
private abbrev Expr' := generic_expr Unit Unit sym
private abbrev Expr'_ := generic_expr_ Unit Unit sym
private abbrev Act := generic_action_ Unit sym
private abbrev PAct := generic_paction Unit Unit sym

/-- Make a pexpr node. -/
private def mkPE (pe_ : PE_) : PE :=
  Pexpr annots0 () pe_

/-- Make an expr node. -/
private def mkE (e_ : Expr'_) : Expr' :=
  Expr annots0 e_

/-- Build a list pexpr from element pexprs. -/
private def mkListPE (bTy : core_base_type) : List PE → PE
  | [] => mkPE (PEctor (Cnil bTy) [])
  | pe :: pes => mkPE (PEctor Ccons [pe, mkListPE bTy pes])

/-! ## Type Parsers -/

/-- Parse an integer base type (ichar/char, short, int, long, long_long).
    Note: cerberus --pp core generates "unsigned char" / "signed char"
    even though the source grammar only has "ichar" (core_parser.mly:
    1240–1253). We accept both for dumps.

    TWO printer dialects feed this parser (arc-6 S1): ctypes embedded in
    the Core AST print via Pp_core_ctype.pp_ctype ("long_long",
    pp_core_ctype.ml:24), but ctype VALUES (Vctype) print via
    Pp_ail.pp_ctype ("long long" with a space,
    pp_ail.ml string_of_integerBaseType). We accept the union: after
    "long", a second "long" token upgrades to LongLong. -/
private def pIntegerBaseType : P integerBaseType :=
      (attempt (lexKw "ichar") *> pure Ichar)
  <|> (dumpOnly (attempt (lexKw "char")) *> pure Ichar)
  <|> (attempt (lexKw "short") *> pure Short)
  <|> (attempt (lexKw "long_long") *> pure LongLong)
  <|> (attempt (do lexKw "long"
                   (dumpOnly (attempt (lexKw "long")) *> pure LongLong) <|> pure Long))
  <|> (attempt (lexKw "int") *> pure Int_)

private def pBuiltinIntegerType : P integerType :=
  -- Zero-discrepancy Z2-CP-16: the rest of `Builtins.translate_builtin_typenames`
  -- (builtins.lem:11-69), which the grammar applies to any SYM in ctype
  -- position with the `__cerbty_` prefix (core_parser.mly:1331-1338), and
  -- which pp_core_ctype.ml:25-27/44-47/89-90 prints back in exactly these
  -- spellings. The switched libc dump includes wchar_t.
      (attempt (lexKw "int128_t") *> pure (Signed (IntN_t 128)))
  <|> (attempt (lexKw "uint128_t") *> pure (Unsigned (IntN_t 128)))
  <|> (attempt (lexKw "int_fast8_t") *> pure (Signed (Int_fastN_t 8)))
  <|> (attempt (lexKw "int_fast16_t") *> pure (Signed (Int_fastN_t 16)))
  <|> (attempt (lexKw "int_fast32_t") *> pure (Signed (Int_fastN_t 32)))
  <|> (attempt (lexKw "int_fast64_t") *> pure (Signed (Int_fastN_t 64)))
  <|> (attempt (lexKw "uint_fast8_t") *> pure (Unsigned (Int_fastN_t 8)))
  <|> (attempt (lexKw "uint_fast16_t") *> pure (Unsigned (Int_fastN_t 16)))
  <|> (attempt (lexKw "uint_fast32_t") *> pure (Unsigned (Int_fastN_t 32)))
  <|> (attempt (lexKw "uint_fast64_t") *> pure (Unsigned (Int_fastN_t 64)))
  <|> (attempt (lexKw "int_least8_t") *> pure (Signed (Int_leastN_t 8)))
  <|> (attempt (lexKw "int_least16_t") *> pure (Signed (Int_leastN_t 16)))
  <|> (attempt (lexKw "int_least32_t") *> pure (Signed (Int_leastN_t 32)))
  <|> (attempt (lexKw "int_least64_t") *> pure (Signed (Int_leastN_t 64)))
  <|> (attempt (lexKw "uint_least8_t") *> pure (Unsigned (Int_leastN_t 8)))
  <|> (attempt (lexKw "uint_least16_t") *> pure (Unsigned (Int_leastN_t 16)))
  <|> (attempt (lexKw "uint_least32_t") *> pure (Unsigned (Int_leastN_t 32)))
  <|> (attempt (lexKw "uint_least64_t") *> pure (Unsigned (Int_leastN_t 64)))
  <|> (attempt (lexKw "wchar_t") *> pure Wchar_t)
  -- No wint_t alias in builtins.lem. ptraddr_t errors outside CHERI
  -- (ctype.lem:403–407). Both still occur in the printer vocabulary.
  <|> (dumpOnly (attempt (lexKw "wint_t")) *> pure Wint_t)
  <|> (dumpOnly (attempt (lexKw "ptraddr_t")) *> pure Ptraddr_t)
  -- `enum TAG` (2026-09-01 S-basket item 2): both printer dialects emit
  -- it — Pp_core_ctype.pp_integer_ctype (pp_core_ctype.ml:42,
  -- `| Enum sym -> !^ "enum" ^^^ pp_symbol sym`) and Pp_ail
  -- (pp_ail.ml:190-191). Tag symbol interned by name like the
  -- struct/union tag arms (pCtypeAtom; same to_string_pretty channel).
  -- DELIBERATE DIVERGENCE NOTE: upstream's own Core text parser has NO
  -- enum arm (core_lexer.mll:20 keeps the "enum" token commented out),
  -- so `--pp core` output containing enum ctypes is not
  -- oracle-reparseable; this parser consumes the pp output and accepts
  -- it (a documented superset of the OCaml core grammar, not a mirror
  -- gap).
  <|> dumpOnly (attempt (do lexKw "enum"; let tag ← lexIdent; return (Enum0 (mkSym tag))))

/-- Only ctype positions also accept the SYM aliases from builtins.lem
    (core_parser.mly:1254–1296, 1331–1338). The integer operators
    require integer_type. Dumps can spell the aliases in either place. -/
private def pIntegerType (ctypePos : Bool) : P integerType :=
      (attempt (lexKw "char") *> pure Char0)
  <|> (attempt (lexKw "_Bool") *> pure Bool0)
  <|> (attempt (lexKw "int8_t") *> pure (Signed (IntN_t 8)))
  <|> (attempt (lexKw "int16_t") *> pure (Signed (IntN_t 16)))
  <|> (attempt (lexKw "int32_t") *> pure (Signed (IntN_t 32)))
  <|> (attempt (lexKw "int64_t") *> pure (Signed (IntN_t 64)))
  <|> (attempt (lexKw "uint8_t") *> pure (Unsigned (IntN_t 8)))
  <|> (attempt (lexKw "uint16_t") *> pure (Unsigned (IntN_t 16)))
  <|> (attempt (lexKw "uint32_t") *> pure (Unsigned (IntN_t 32)))
  <|> (attempt (lexKw "uint64_t") *> pure (Unsigned (IntN_t 64)))
  <|> (attempt (lexKw "intmax_t") *> pure (Signed Intmax_t))
  <|> (attempt (lexKw "intptr_t") *> pure (Signed Intptr_t))
  <|> (attempt (lexKw "uintmax_t") *> pure (Unsigned Intmax_t))
  <|> (attempt (lexKw "uintptr_t") *> pure (Unsigned Intptr_t))
  <|> (attempt (lexKw "size_t") *> pure Size_t)
  <|> (attempt (lexKw "ptrdiff_t") *> pure Ptrdiff_t)
  <|> (attempt (do lexKw "signed"; let ibty ← pIntegerBaseType; return (Signed ibty)))
  <|> (attempt (do lexKw "unsigned"; let ibty ← pIntegerBaseType; return (Unsigned ibty)))
  <|> (do
    unless ctypePos || inputKind.isDump do fail "expected an integer type keyword"
    pBuiltinIntegerType)

/-- Parse a floating type. "long_double" is the Pp_core_ctype spelling
    (pp_core_ctype.ml:57); "long double" (space) is the Pp_ail spelling
    (pp_ail.ml pp_realFloatingType) appearing in Vctype literals. -/
private def pFloatingType : P floatingType :=
      (attempt (lexKw "long_double") *> pure (RealFloating LongDouble))
  <|> dumpOnly (attempt (do lexKw "long"; lexKw "double"; pure (RealFloating LongDouble)))
  <|> (attempt (lexKw "float") *> pure (RealFloating Float0))
  <|> (attempt (lexKw "double") *> pure (RealFloating Double))

/-- Parse a basic type (integer or floating). -/
private def pBasicType : P basicType :=
      (attempt (Floating <$> pFloatingType))
  <|> (Integer <$> pIntegerType true)

/-! ## Ctype Parser (mutual block for self-recursion)

TWO ctype printer dialects appear in `--pp core` output (arc-6 S1):

* CORE dialect — `Pp_core_ctype.pp_ctype` (pp_core.ml:227-228): ctypes
  embedded in the Core AST (kill/array_shift/Unspecified/NULL(...)
  [impl_mem.ml:565-566], struct/union def fields [pp_core.ml:760-762],
  ail_ctype glob attributes [pp_core.ml:837]). Spellings: `long_long`,
  `long_double`, `ichar`; qualifiers are NEVER printed
  (pp_core_ctype.ml — the qs TODOs); function types print POSTFIX
  (`ret (params)` then suffixes, pp_core_ctype.ml:73-84); an empty
  parameter list prints `()` for both `Function _ [] _` and
  `FunctionNoParams _` (irreducible ambiguity — we choose
  `Function [] false`, the only form C11-prototyped libc code produces).

* AIL dialect — `Pp_ail.pp_ctype no_qualifiers` (pp_core.ml:332): ctype
  VALUES (`Vctype`) inside pexprs, i.e. every quoted type in
  create/store/ccall/are_compatible argument position. C-declarator
  style (pp_ail.ml:238-317): `long long` / `long double` (spaces),
  `char` for Ichar, pointer-to-function prints `ret (*) (params)`,
  array-of-pointer-to-function prints `ret (*[N]) (params)`, a BARE
  function type prints `ret () (params)` (the empty declarator parens),
  empty parameter lists print `(void)` (pp_ail.ml:268-270), variadic
  prints `, ...`, and pointer qualifiers print AFTER the star
  (`char*restrict` — pp_ail.ml Pointer case: star ^^ pp_qualifiers qs,
  order const/restrict/volatile per pp_qualifiers, pp_ail.ml:119-124).
  `()` (empty params, no following parens) = `FunctionNoParams`
  (pp_ail.ml FunctionNoParams case).

The dump combines both dialects. Its `ail` flag selects the treatment
of empty parameter lists. Runtime source follows core_parser.mly:1317–1340,
where both () and (void) are parameter lists, respectively empty and
containing a single Void. Tags start with the spelling's hash. In library
type values the symbolification pass then resolves them in lexical scope.

Pointer-qualifier representation (mirrors Ctype.Pointer (qs, ty) where
qs are the qualifiers OF THE POINTED-TO type, and function-parameter
triples (qs, ty, _) where qs are the parameter's own qualifiers —
pp_ail.ml:266-292): the suffix loop carries `pend`, the qualifiers seen
since the last completed type; a following `*` makes them the new
pointer's pointee qualifiers; if the type ends inside a parameter list
they become the parameter-triple qualifiers; at top level they are
dropped (OCaml top-level positions always print with no_qualifiers, so
well-formed dump text never has them). -/

/-- Parse zero or more qualifier keywords (const/restrict/volatile) into
    a qualifiers record; backtracks on a non-qualifier identifier.
    Print order is const,restrict,volatile (pp_ail.ml:119-124) but we
    accept any order. -/
private partial def pCtypeQualsOpt : P qualifiers := do
  let mut qs : qualifiers := no_qualifiers
  while true do
    let q ← (attempt (do lexKw "const"; pure (some "c")))
        <|> (attempt (do lexKw "restrict"; pure (some "r")))
        <|> (attempt (do lexKw "volatile"; pure (some "v")))
        <|> pure none
    match q with
    | some "c" => qs := { qs with const := true }
    | some "r" => qs := { qs with restrict := true }
    | some "v" => qs := { qs with volatile := true }
    | _ => break
  return qs

namespace Reader

mutual

/-- Parse a ctype atom (base case). Leading qualifiers are handled by
    the caller (pCtypeQ). -/
private partial def pCtypeAtom (ail : Bool) : P ctype :=
      (attempt (lexKw "void") *> pure (Ctype [] Void0))
  <|> (dumpOnly (attempt (lexKw "byte")) *> pure (Ctype [] Byte)) -- pp_core_ctype.ml:89–90
  <|> (attempt (do
        lexKw "_Atomic"
        lexSym "("
        let ty ← pCtypeD ail
        lexSym ")"
        return (Ctype [] (Atomic ty))))
  <|> (attempt (do
        lexKw "struct"
        let tag ← lexName
        return (Ctype [] (Struct (mkSym tag)))))
  <|> (attempt (do
        lexKw "union"
        let tag ← lexName
        return (Ctype [] (Union0 (mkSym tag)))))
  <|> (attempt (do
        let bty ← pBasicType
        return (Ctype [] (Basic bty))))
  <|> (do -- fallback: try identifier as builtin typename
        let name ← attempt lexIdent
        fail s!"unknown ctype '{name}'")

/-- Parse a function parameter list body after the opening paren:
    comma-separated (qualified) ctypes, optionally terminated by `, ...`
    (variadic — pp_ail.ml:270-272 / pp_core_ctype.ml:78-80), closing
    paren consumed. `(void)` (single bare void, AIL spelling of an empty
    prototype, pp_ail.ml:268-269) yields ([], false). -/
private partial def pCtypeParams (ail : Bool) :
    P (List (qualifiers × ctype × Bool) × Bool) := do
  -- empty list?
  match ← attempt (some <$> lexSym ")") <|> pure none with
  | some _ => return ([], false)
  | none =>
  let mut params : List (qualifiers × ctype × Bool) := []
  let mut variadic := false
  while true do
    -- `...` (only valid as the last element)
    match ← attempt (some <$> lexSym "...") <|> pure none with
    | some _ =>
      -- The actual OCaml parser rejects DOTS here, despite the
      -- production in core_parser.mly:1347–1352. Dumps contain it.
      unless inputKind.isDump do fail "unexpected variadic marker in a library ctype"
      variadic := true
      break
    | none => pure ()
    let (qs, ty) ← pCtypeQ ail
    params := params ++ [(qs, ty, false)]
    match ← attempt (some <$> lexSym ",") <|> pure none with
    | some _ => pure ()
    | none => break
  lexSym ")"
  -- Only the printers use (void) to spell an empty prototype.
  unless inputKind.isDump do return (params, variadic)
  match params, variadic with
  | [(_, Ctype _ Void0, _)], false => return ([], false)
  | _, _ => return (params, variadic)

/-- Parse ctype suffixes: pointer (*), post-star qualifiers, array ([n]),
    function ((params)), fn-pointer declarators ((*) / (*[N]) / ()).
    In a dump `pend` holds one group of qualifiers. In source each
    leading const must match its own pointer star (core_parser.mly:
    1325–1328), including across array and function suffixes. -/
private partial def pCtypeSuffix (ail : Bool) (ty : ctype) (pend : List qualifiers) :
    P (ctype × qualifiers) := do
  let c? ← peek?
  match c? with
  | some '*' =>
    skip; lexWs
    -- post-star qualifiers belong to THIS pointer (pp_ail.ml Pointer
    -- case prints star ^^ pp_qualifiers qs); they become `pend` and are
    -- consumed by the NEXT star (as its pointee qualifiers), the
    -- enclosing parameter triple, or dropped at top level.
    let qs := pend.headD no_qualifiers
    let more ← if inputKind.isDump then do pure [← pCtypeQualsOpt] else pure pend.tail
    pCtypeSuffix ail (Ctype [] (Pointer qs ty)) more
  | some '[' =>
    lexLeftBracket
    let c2? ← peek?
    let nOpt ← match c2? with
      | some c =>
        if c.isDigit then do
          let n ← if inputKind.isDump then lexInt else lexSourceInt
          pure (some n)
        else
          pure none
      | none => pure none
    lexSym "]"
    pCtypeSuffix ail (Ctype [] (Array0 ty nOpt)) pend
  | some '(' =>
    skip; lexWs
    unless inputKind.isDump do
      let (params, variadic) ← pCtypeParams ail
      return ← pCtypeSuffix ail (Ctype [] (Function (no_qualifiers, ty) params variadic)) pend
    -- (*) or (*[N]) fn-pointer declarator (AIL dialect,
    -- pp_ail.ml:283-289: Pointer-to-Function prints
    -- `ret (* k) (params)` where k is the enclosing declarator — an
    -- array bound for array-of-fn-pointer)
    let fnPtr ← attempt (do
        lexSym "*"
        let arr ← (attempt (do
            lexSym "["
            let n ← lexInt
            lexSym "]"
            pure (some n))) <|> pure none
        lexSym ")"
        pure (some arr)) <|> pure none
    match fnPtr with
    | some arrOpt =>
      lexSym "("
      let (params, variadic) ← pCtypeParams ail
      let fnTy := Ctype [] (Function (no_qualifiers, ty) params variadic)
      let ptrTy := Ctype [] (Pointer no_qualifiers fnTy)
      let ty' := match arrOpt with
        | some n => Ctype [] (Array0 ptrTy (some n))
        | none => ptrTy
      pCtypeSuffix ail ty' []
    | none =>
      -- `ret () (params)`: AIL print of a BARE function type — the first
      -- () is the empty declarator (pp_ail.ml Function case:
      -- `aux ret ^^^ P.parens k ^^ P.parens (params)` with k empty)
      let bareFn ← if ail then
          attempt (do lexSym ")"; lexSym "("; pure true) <|> pure false
        else pure false
      if bareFn then
        let (params, variadic) ← pCtypeParams ail
        pCtypeSuffix ail (Ctype [] (Function (no_qualifiers, ty) params variadic)) []
      else
        let (params, variadic) ← pCtypeParams ail
        -- empty parens: AIL = FunctionNoParams (pp_ail.ml
        -- FunctionNoParams case); CORE = Function [] false (see module
        -- note on the pp_core_ctype ambiguity)
        let ty' := if ail && params.isEmpty && !variadic then
            Ctype [] (FunctionNoParams (no_qualifiers, ty))
          else
            Ctype [] (Function (no_qualifiers, ty) params variadic)
        pCtypeSuffix ail ty' pend
  | _ =>
    unless inputKind.isDump || pend.isEmpty do fail "expected a pointer star for const"
    return (ty, pend.headD no_qualifiers)

/-- Parse a C type with pending-qualifier result (parameter position). -/
private partial def pCtypeQ (ail : Bool) : P (qualifiers × ctype) := do
  let mut lead := []
  if inputKind.isDump then
    lead := [← pCtypeQualsOpt]
  else
    while (← attempt (lexKw "const" *> pure true) <|> pure false) do
      lead := { no_qualifiers with const := true } :: lead
  let base ← pCtypeAtom ail
  let (ty, pend) ← pCtypeSuffix ail base lead
  return (pend, ty)

/-- Parse a C type in the given dialect, dropping trailing qualifiers
    (top-level positions always print with no_qualifiers). -/
private partial def pCtypeD (ail : Bool) : P ctype := do
  let (_, ty) ← pCtypeQ ail
  return ty

end

/-- Parse a C type (CORE dialect — embedded AST ctypes). -/
private partial def pCtype : P ctype := pCtypeD false

end Reader

-- Standalone parsers retain their dump dialect and signatures.
def pCtypeAtom (ail : Bool) : P ctype := @Reader.pCtypeAtom .dump ail
def pCtypeParams (ail : Bool) : P (List (qualifiers × ctype × Bool) × Bool) :=
  @Reader.pCtypeParams .dump ail
def pCtypeSuffix (ail : Bool) (ty : ctype) (pend : qualifiers) : P (ctype × qualifiers) :=
  @Reader.pCtypeSuffix .dump ail ty [pend]
def pCtypeQ (ail : Bool) : P (qualifiers × ctype) := @Reader.pCtypeQ .dump ail
def pCtypeD (ail : Bool) : P ctype := @Reader.pCtypeD .dump ail
def pCtype : P ctype := @Reader.pCtype .dump

/-- Parse a ctype enclosed in single quotes: 'ctype' (CORE dialect —
    kill/array_shift/struct-field/ail_ctype positions, printed by
    Pp_core_ctype via pp_core.ml:227-228). -/
private partial def pCoreCtype : P ctype := do
  lexSym "'"
  let ty ← Reader.pCtype
  lexSym "'"
  return ty

/-- Parse a ctype enclosed in single quotes at ctype-VALUE (Vctype)
    position (AIL dialect — printed by Pp_ail.pp_ctype via
    pp_core.ml:332). The grammar accepts the spelling union of both
    dialects (Unspecified(...) values embed a Pp_core_ctype-printed type,
    pp_core.ml:308); the flag only resolves empty-parens ambiguity. -/
private partial def pCoreCtypeAil : P ctype := do
  lexSym "'"
  let ty ← pCtypeD true
  lexSym "'"
  return ty

/-- Parse an integer type enclosed in single quotes: 'integer_type' -/
private partial def pCoreIntegerType : P integerType := do
  lexSym "'"
  let ity ← pIntegerType false
  lexSym "'"
  return ity

/-- Zero-discrepancy Z2-CP-13 — anonymous aggregate tags. The pp prints an
    `SD_unnamed_tag` symbol TWO ways: `a_N` in core-object-type position
    (pp_symbol.ml:5-10 `to_string`, the non-SD_Id arm) and
    `__cerbty_unnamed_tag_N` in ctype/member_shift position
    (`to_string_pretty`), while the oracle's in-memory AST holds ONE symbol.
    By-name interning would split them (and the raw-suffix strip would
    collapse every `a_N` to `a`). Resolution at the OTy site: if the tag
    reads `a_<digits>` and THIS input declares `__cerbty_unnamed_tag_<digits>`
    (the `-- Aggregates` section of every pp dump), intern the OTy tag as
    that ctype-position name — the two spellings become the same symbol, as
    on the oracle; otherwise it is a NAMED tag whose name is `a` (printed
    `a_N` by `to_string`) and the ordinary suffix strip applies. Exercised
    by the `--pp core` dumps of tests/ci/0042-struct_namespace.c and
    0308-struct_global_with_dep.c (test_core.sh tests/ci) — the audit's
    "no Core text this parser loads has one" held only for std.core/impl/
    libc.core; a fail-stop here turned that lane red at the Z2 boundary and
    was replaced by this mirror. -/
private def anonymousTagDigits (s : String) : Option String :=
  if s.startsWith "a_" && s.length > 2 && (s.drop 2).toString.all Char.isDigit
  then some (s.drop 2).toString else none


/-- Strip the `_<num>` suffix from a raw-printed symbol name.
    OTy_struct/OTy_union tags print via Pp_symbol.to_string
    (pp_core.ml:186-189), which is `name ^ "_" ^ string_of_int n`
    (pp_symbol.ml:5-10) — unlike every other symbol position, which
    prints to_string_pretty (plain name). Stripping one trailing
    `_[0-9]+` group recovers the name so the tag interns to the SAME
    name-hash symbol as its ctype-position occurrences (`struct
    _IO_FILE_331` ≡ `'struct _IO_FILE'`). A tag whose source name itself
    ends in `_<digits>` would be mis-stripped — none exist in the
    shipped std.core/libc corpus (asserted by the libc unit test). -/
private def stripRawSymSuffix (s : String) : String :=
  let cs := s.toList.reverse
  let digits := cs.takeWhile (·.isDigit)
  if digits.isEmpty then s
  else match cs.drop digits.length with
    | '_' :: rest => if rest.isEmpty then s else String.ofList rest.reverse
    | _ => s

/-- Does `input` mention the anonymous tag `anon` as a WHOLE token, i.e. an
    occurrence not continued by another digit (`__cerbty_unnamed_tag_5` must
    not be found inside `__cerbty_unnamed_tag_50` — pre-merge audit F7)? -/
private def mentionsAnonymousTag (input anon : String) : Bool :=
  ((input.splitOn anon).drop 1).any fun rest =>
    rest.isEmpty || !(String.Pos.Raw.get rest 0).isDigit

/-- The OTy tag resolution of Z2-CP-13 (doc above `anonymousTagDigits`). -/
private def resolveOTyTag (tag : String) : P sym := fun it =>
  match anonymousTagDigits tag with
  | some digits =>
    let anon := "__cerbty_unnamed_tag_" ++ digits
    if mentionsAnonymousTag it.1 anon then .success it (mkSym anon)
    else .success it (mkSym (stripRawSymSuffix tag))
  | none => .success it (mkSym (stripRawSymSuffix tag))

namespace Reader

/-- Only dumps need to recover suffixed or anonymous object tags. Preserve
    genuine suffixes in source (core_parser.mly:1383–1389). -/
private def objectTag (tag : String) : P sym :=
  if inputKind.isDump then resolveOTyTag tag else pure (mkSym tag)

/-- Parse a core object type. -/
private partial def pCoreObjectType : P core_object_type :=
      (attempt (lexKw "integer") *> pure OTy_integer)
  <|> (attempt (lexKw "floating") *> pure OTy_floating)
  <|> (attempt (lexKw "pointer") *> pure OTy_pointer)
  <|> (attempt (do
        lexKw "array"
        lexSym "("
        let oTy ← pCoreObjectType
        lexSym ")"
        return (OTy_array oTy)))
  <|> (attempt (do
        lexKw "struct"
        let tag ← lexName
        return (OTy_struct (← objectTag tag))))
  <|> (attempt (do
        lexKw "union"
        let tag ← lexName
        return (OTy_union (← objectTag tag))))

/-- Parse a core base type. -/
private partial def pCoreBaseType : P core_base_type :=
      (attempt (lexKw "unit") *> pure BTy_unit)
  <|> (attempt (lexKw "boolean") *> pure BTy_boolean)
  <|> (attempt (lexKw "ctype") *> pure BTy_ctype)
  <|> (attempt (lexKw "storable") *> pure BTy_storable)
  <|> (attempt (do
        lexKw "loaded"
        let oTy ← pCoreObjectType
        return (BTy_loaded oTy)))
  <|> (attempt (do
        -- list type: [baseTy]
        lexSym "["
        let bTy ← pCoreBaseType
        lexSym "]"
        return (BTy_list bTy)))
  <|> (attempt (do
        -- tuple type: (bTy1, bTy2, ...)
        lexSym "("
        let bTys ← sepByComma pCoreBaseType
        lexSym ")"
        return (BTy_tuple bTys)))
  <|> (BTy_object <$> pCoreObjectType)

/-- Parse a core type (base or effectful). -/
private partial def pCoreType : P core_base_type :=
      (attempt (do lexKw "eff"; pCoreBaseType))
  <|> pCoreBaseType

end Reader

def pCoreObjectType : P core_object_type := @Reader.pCoreObjectType .dump
def pCoreBaseType : P core_base_type := @Reader.pCoreBaseType .dump
def pCoreType : P core_base_type := @Reader.pCoreType .dump

/-! ## Constructor Keyword Parser -/

/-- Parse a constructor keyword. -/
private def pCtorKw : P ctor :=
      (attempt (lexKw "Array") *> pure Carray)
  <|> (attempt (lexKw "Ivmax") *> pure Civmax)
  <|> (attempt (lexKw "Ivmin") *> pure Civmin)
  <|> (attempt (lexKw "Ivsizeof") *> pure Civsizeof)
  <|> (attempt (lexKw "Ivalignof") *> pure Civalignof)
  <|> (attempt (lexKw "Specified") *> pure Cspecified)
  <|> (attempt (lexKw "Unspecified") *> pure Cunspecified)
  <|> (attempt (lexKw "Fvfromint") *> pure Cfvfromint)
  <|> (attempt (lexKw "Ivfromfloat") *> pure Civfromfloat)
  -- Zero-discrepancy Z2-CP-21 (found by the Z2 fix phase): the pretty-printer
  -- spells these two ctors `Cfvfromint`/`Civfromfloat` (pp_core.ml:367-370
  -- pp_datactor) while the OCaml lexer's keywords are `Fvfromint`/
  -- `Ivfromfloat` (core_lexer.mll:83-84) — the oracle cannot re-read its
  -- own dump here (tray candidate). The pinned dump tests/libc/libc.core
  -- carries the pp spelling at 29 sites (e.g. :53901 `Cfvfromint(a_26866)`
  -- in proc decfloat); the oracle's in-memory libc.co holds `PEctor
  -- Cfvfromint`, so the pp spelling is given that AST here.
  <|> (if inputKind.isDump then
         (attempt (lexKw "Cfvfromint") *> pure Cfvfromint) <|>
         (attempt (lexKw "Civfromfloat") *> pure Civfromfloat)
       else fail "expected a Core constructor")
  <|> (attempt (lexKw "IvCOMPL") *> pure CivCOMPL)
  <|> (attempt (lexKw "IvAND") *> pure CivAND)
  <|> (attempt (lexKw "IvOR") *> pure CivOR)
  <|> (attempt (lexKw "IvXOR") *> pure CivXOR)

/-! ## Name Parser -/

/-- Parse a name (symbol or impl constant). -/
private partial def pName : P (generic_name sym) :=
      (attempt (do
        let iCst ← lexImplToken
        match pImplConstant iCst with
        | .ok ic => return (Impl ic)
        | .error e => fail e))
  <|> (do
        let s ← lexSymId
        return (generic_name.Sym s))

/-! ## Identifier Parser -/

/-- Parse a cabs_id (.name) -/
private def pCabsId : P identifier := do
  let name ← lexName
  return (Identifier loc0 name)

/-! ## Binary Operator Parser -/

/-- Get (precedence, nextMinPrec) for a binop.
    Precedence matches OCaml Menhir (higher = tighter binding):
    \/ (1,right) /\ (2,right) =><>=<= (3,left) +- (4,left) :: (5,right) */rem (6,left) ^ (7,nonassoc) -/
private def opPrecInfo : binop → Nat × Nat
  | OpOr => (1, 1)              -- right-assoc: nextMin = prec
  | OpAnd => (2, 2)             -- right-assoc
  | OpEq | OpGt | OpLt
  | OpGe | OpLe => (3, 4)       -- left-assoc: nextMin = prec + 1
  | OpAdd | OpSub => (4, 5)     -- left-assoc
  | OpMul | OpDiv
  | OpRem_t | OpRem_f => (6, 7) -- left-assoc
  | OpExp => (7, 8)             -- nonassoc: nextMin = prec + 1

/-- Parse a binary operator token. -/
private def pBinop : P binop :=
      (attempt (lexSym "/\\" *> pure OpAnd))
  <|> (attempt (lexSym "\\/" *> pure OpOr))
  <|> (attempt (lexSym ">=" *> pure OpGe))
  <|> (attempt (lexSym "<=" *> pure OpLe))
  <|> (attempt (lexSym "+" *> pure OpAdd))
  <|> (attempt (lexSym "-" *> pure OpSub))
  <|> (attempt (lexSym "*" *> pure OpMul))
  <|> (attempt (lexKw "rem_t" *> pure OpRem_t))
  <|> (attempt (lexKw "rem_f" *> pure OpRem_f))
  <|> (attempt (lexSym "/" *> pure OpDiv))
  <|> (attempt (lexSym "^" *> pure OpExp))
  <|> (attempt (lexSym "=" *> pure OpEq))
  <|> (attempt (lexSym ">" *> pure OpGt))
  <|> (attempt (do
         skipChar '<'
         -- Maximal munch gives <name> priority over the two comparisons,
         -- even if scan_impl will subsequently reject that name.
         unless inputKind.isDump do
           notFollowedBy (manyChars (satisfy isImplChar) *> skipChar '>')
           -- Likewise <<name>> is one UB token, even in 1<<builtin_x>>3.
           notFollowedBy (skipChar '<' *> manyChars (satisfy isIdentCont) *> skipString ">>")
         lexWs
         return OpLt))

/-! ## Memory Order Parser -/

private def pMemoryOrder : P memory_order :=
      (attempt (lexKw "seq_cst") *> pure Seq_cst)
  <|> (attempt (lexKw "relaxed") *> pure Relaxed)
  <|> (attempt (lexKw "release") *> pure Release)
  <|> (attempt (lexKw "acquire") *> pure Acquire)
  <|> (attempt (lexKw "consume") *> pure Consume)
  <|> (attempt (lexKw "acq_rel") *> pure Acq_rel)

/-! ## IOP Parser -/

private def pIop : P iop :=
      (attempt (lexKw "IOpAdd") *> pure IOpAdd)
  <|> (attempt (lexKw "IOpSub") *> pure IOpSub)
  <|> (attempt (lexKw "IOpMul") *> pure IOpMul)
  <|> (attempt (lexKw "IOpShl") *> pure IOpShl)
  <|> (attempt (lexKw "IOpShr") *> pure IOpShr)
  <|> (attempt (lexKw "IOpDiv") *> pure IOpDiv)
  <|> (attempt (lexKw "IOpRem_t") *> pure IOpRem_t)

/-! ## Memop Parser -/

private partial def pMemopOp : P (generic_memop sym) :=
      (attempt (lexKw "PtrEq") *> pure PtrEq)
  <|> (attempt (lexKw "PtrNe") *> pure PtrNe)
  <|> (attempt (lexKw "PtrLt") *> pure PtrLt)
  <|> (attempt (lexKw "PtrGt") *> pure PtrGt)
  <|> (attempt (lexKw "PtrLe") *> pure PtrLe)
  <|> (attempt (lexKw "PtrGe") *> pure PtrGe)
  <|> (attempt (lexKw "Ptrdiff") *> pure Ptrdiff)
  <|> (attempt (lexKw "IntFromPtr") *> pure IntFromPtr)
  <|> (attempt (lexKw "PtrFromInt") *> pure PtrFromInt)
  <|> (attempt (lexKw "PtrValidForDeref") *> pure PtrValidForDeref)
  <|> (attempt (lexKw "PtrWellAligned") *> pure PtrWellAligned)
  <|> (attempt (lexKw "PtrArrayShift") *> pure PtrArrayShift)
  <|> (attempt (lexKw "Memcpy") *> pure Memcpy)
  <|> (attempt (lexKw "Memcmp") *> pure Memcmp)
  <|> (attempt (lexKw "Realloc") *> pure Realloc)
  <|> (attempt (lexKw "Va_start") *> pure Va_start)
  <|> (attempt (lexKw "Va_copy") *> pure Va_copy)
  <|> (attempt (lexKw "Va_arg") *> pure Va_arg)
  <|> (attempt (lexKw "Va_end") *> pure Va_end)
  <|> (attempt (lexKw "Copy_alloc_id") *> pure Copy_alloc_id)
  <|> (attempt (do
        lexKw "PtrMemberShift"
        lexSym "["
        let s ← lexSymId
        lexSym ","
        lexSym "."
        let cid ← pCabsId
        lexSym "]"
        return (PtrMemberShift s cid)))

/-- Parse a pure_memop. -/
private def pPureMemop : P pure_memop :=
      (attempt (lexKw "CapAssignValue") *> pure CapAssignValue)
  <|> (attempt (lexKw "Ptr_tIntValue") *> pure Ptr_tIntValue)
  <|> (attempt (lexKw "ByteFromInt") *> pure ByteFromInt)
  <|> (attempt (lexKw "IntFromByte") *> pure IntFromByte)

/-! ## Value Parser -/

/-- Parse a Core value. -/
partial def pValue : P value :=
      (attempt (do lexKw "Unit"; return Vunit))
  <|> (attempt (do lexKw "True"; return Vtrue))
  <|> (attempt (do lexKw "False"; return Vfalse))
  -- (zero-discrepancy Z2-CP-18: a dead `lexKw "Cfunction_value"` arm — a
  -- misspelling of the `Cfunction` keyword, core_lexer.mll:80 — was deleted here)
  <|> (attempt (do
        lexKw "NULL"
        lexSym "("
        let ty ← pCtype
        lexSym ")"
        return (Vobject (OVpointer (CerbMem.nullPtrval ty)))))
  -- (zero-discrepancy Z2-CP-18: two DEAD value arms were deleted here — a
  -- `lexKw "Cfunction_value"` arm (the keyword is `Cfunction`, core_lexer.mll:80;
  -- the live arm is pPexprAtom's) and a `lexKw "Ivmax_alignment"` arm
  -- (the keyword is `IvMaxAlignment`, :88) that returned the pre-Z-76
  -- literal 16 — fail-open if ever reached)
  <|> (attempt (do
        let ty ← pCoreCtypeAil
        return (Vctype ty)))
  <|> (do
        match ← attempt lexNumLit with
        | .int n => return (Vobject (OVinteger (CerbMem.integerIval n)))
        | .float f => return (Vobject (OVfloating (f))))

/-! ## Pattern pair helper -/

/-- Parse a pattern pair: | pat => body -/
private partial def pPatternPair (pBody : P α) (pPat : P Pat) : P (Pat × α) := do
  -- PIPE in core_lexer.mll includes one literal space.
  lexSym (if inputKind.isDump then "|" else "| ")
  let pat ← pPat
  lexSym "=>"
  let body ← pBody
  return (pat, body)

namespace Reader

/-! ## Pattern mutual block -/

mutual

-- Pattern helpers

private partial def pPatternNamed : P Pat := do
  let s ← lexSymId
  lexSym ":"
  let bTy ← pCoreBaseType
  -- Fix 3: wildcard pattern `_`
  let base := match s with
    | Symbol _ _ (SD_Id "_") => CaseBase (none, bTy)
    | _ => CaseBase (some s, bTy)
  return (Pattern annots0 base)

private partial def pPatternWildcard : P Pat := do
  lexSym "_"
  lexSym ":"
  let bTy ← pCoreBaseType
  return (Pattern annots0 (CaseBase (none, bTy)))

private partial def pPatternTuple : P Pat := do
  lexSym "("
  let first ← pPattern
  lexSym ","
  let rest ← sepByComma1 pPattern
  lexSym ")"
  return (Pattern annots0 (CaseCtor Ctuple (first :: rest)))

private partial def pPatternCtor : P Pat := do
  let c ← pCtorKw
  lexSym "("
  let pats ← sepByComma pPattern
  lexSym ")"
  return (Pattern annots0 (CaseCtor c pats))

private partial def pPatternListEmpty : P Pat := do
  lexSym "[]"
  lexSym ":"
  let bTy ← pCoreBaseType
  let innerBTy ← ensureListBTy bTy
  return (Pattern annots0 (CaseCtor (Cnil innerBTy) []))

private partial def pPatternListLiteral : P Pat := do
  lexSym "["
  let pats ← sepByComma pPattern
  lexSym "]"
  lexSym ":"
  let bTy ← pCoreBaseType
  let innerBTy ← ensureListBTy bTy
  return (mkListPat innerBTy pats)

/-- Parse a pattern atom (everything except ::). -/
private partial def pPatternAtom : P Pat :=
      (attempt pPatternTuple)
  <|> (attempt pPatternCtor)
  <|> (attempt pPatternListLiteral)
  <|> (attempt pPatternListEmpty)
  <|> (attempt pPatternNamed)
  <|> pPatternWildcard

/-- Parse a pattern. Handles right-associative :: cons. -/
private partial def pPattern : P Pat := do
  let p1 ← pPatternAtom
  match ← attempt (some <$> lexSym "::") <|> pure none with
  | some _ =>
    let p2 ← pPattern
    return (Pattern annots0 (CaseCtor Ccons [p1, p2]))
  | none => return p1

end

end Reader

/-- Parse a value as a pexpr. Defined outside the mutual block since it only calls pValue. -/
partial def pPexprValue : P (generic_pexpr Unit sym) := do
  let v ← pValue
  return (mkPE (PEval v))

namespace Reader

/-! ## Pexpr mutual block -/

mutual

-- Pexpr helpers (only those called from pPexprAtom dispatch)

private partial def pPexprParen : P PE := do
  lexSym "("
  let pe ← pPexpr
  lexSym ")"
  return pe

private partial def pPexprMinus : P PE := do
  lexSym "-"
  -- Zero-discrepancy Z2-CP-01: `-inf` / `-nan` are single float VALUES in the
  -- pp's output (`string_of_float neg_infinity` = "-inf"), not `0 - inf`.
  if inputKind.isDump then
    let special ← attempt (do
        let id ← lexIdent
        if id == "inf" then pure (some (-(1.0 / 0.0 : Float)))
        else if id == "nan" then pure (some (-(0.0 / 0.0 : Float)))
        else fail "not a float special") <|> pure none
    if let some f := special then
      return (mkPE (PEval (Vobject (OVfloating f))))
  -- core_parser.mly:1595-1597 `MINUS _pe= pexpr`: the production's precedence
  -- is MINUS's (`%left PLUS MINUS`, :1192), so the operand extends over
  -- every HIGHER-precedence operator — `::` (:1193), `* / rem_t rem_f`
  -- (:1194), `^` (:1195) — and stops at `+ -`, the comparisons and the
  -- logical ops: `- a rem_f b` = `0 - (a rem_f b)`, `- a + b` = `(0 - a) + b`.
  -- Zero-discrepancy Z2-CP-03: this took an ATOM only. Precedence 5 is
  -- `::`'s level in opPrecInfo (everything tighter than `+ -`).
  let pe ← pPexprPrec 5
  return (mkPE (PEop OpSub (mkPE (PEval (Vobject (OVinteger (CerbMem.integerIval 0))))) pe))

private partial def pPexprStruct : P PE := do
  lexSym "("
  lexKw "struct"
  let s ← lexSymId
  lexSym ")"
  lexSym "{"
  let mems ← sepByComma (do
    lexSym "."
    let cid ← pCabsId
    lexSym "="
    let pe ← pPexpr
    return (cid, pe))
  lexSym "}"
  return (mkPE (PEstruct s mems))

private partial def pPexprUnion : P PE := do
  lexSym "("
  lexKw "union"
  let s ← lexSymId
  lexSym ")"
  lexSym "{"
  lexSym "."
  let cid ← pCabsId
  lexSym "="
  let pe ← pPexpr
  lexSym "}"
  return (mkPE (PEunion s cid pe))

private partial def pPexprListEmpty : P PE := do
  lexSym "[]"
  lexSym ":"
  let bTy ← pCoreBaseType
  let innerBTy ← ensureListBTy bTy
  return (mkPE (PEctor (Cnil innerBTy) []))

private partial def pPexprListLiteral : P PE := do
  lexSym "["
  let pes ← sepByComma pPexpr
  lexSym "]"
  lexSym ":"
  let bTy ← pCoreBaseType
  let innerBTy ← ensureListBTy bTy
  return (mkListPE innerBTy pes)

private partial def pPexprTuple : P PE := do
  lexSym "("
  let first ← pPexpr
  lexSym ","
  let rest ← sepByComma1 pPexpr
  lexSym ")"
  return (mkPE (PEctor Ctuple (first :: rest)))

/-- List literal WITHOUT a `: type` annotation. pp_value prints Vlist as
    bare brackets (pp_core.ml:327-329 — no type annotation), unlike the
    grammar's annotated list form (which the two parsers above handle);
    this occurs for variadic argument lists in `--pp core` output of
    elaborated code (`[('signed int', a_9552)]`). The element base type
    is not recoverable from the text; we record BTy_unit in the Cnil —
    consumers never read it (match_pattern ignores the Cnil/Vlist type
    arguments, core_aux.lem:2028-2035, 2426-2429). -/
private partial def pPexprListNoAnnot : P PE := do
  lexSym "["
  let pes ← sepByComma pPexpr
  lexSym "]"
  return (mkListPE BTy_unit pes)

private partial def pPexprAtom (minPrec : Nat := 0) : P PE := do
  -- Dispatch on first character to avoid trying all alternatives
  let c ← peek?
  match c with
  | some '(' => (attempt pPexprParen) <|> (attempt pPexprTuple) <|> (attempt pPexprStruct) <|> pPexprUnion
  | some '[' => (attempt pPexprListLiteral) <|> (attempt pPexprListEmpty) <|> dumpOnly pPexprListNoAnnot
  | some '-' => pPexprMinus
  | some '<' =>
      -- Fix 4: impl constant or impl function call <name>(args)
      let iCst ← lexImplToken
      let ic ← match pImplConstant iCst with
        | .ok ic => pure ic
        | .error e => fail e
      match ← peek? with
      | some '(' =>
        lexSym "("
        let args ← sepByComma pPexpr
        lexSym ")"
        return (mkPE (PEcall (Impl ic) args))
      | _ => return (mkPE (PEimpl ic))
  | some '\'' => do
    -- A printed Vctype uses the AIL dialect. Source uses the Core
    -- grammar, in which () is an empty prototype (mly:1320–1327).
    if inputKind.isDump then pPexprValue
    else return (mkPE (PEval (Vctype (← pCoreCtype))))
  | _ =>
    -- Keyword-based dispatch
    let startB ← getByte   -- `$startpos` of the production (Z-01 Pos row)
    let id ← attempt (some <$> lexIdent) <|> pure none
    -- The pp-only ctor spellings are ordinary identifiers in library
    -- source (core_lexer.mll:83–84, Z2-CP-21).
    let keyword := match inputKind, id with
      | .dump, some "Cfvfromint" => some "Fvfromint"
      | .dump, some "Civfromfloat" => some "Ivfromfloat"
      | _, _ => id
    match keyword with
    | some "undef" =>
      lexSym "("
      let ubStr ← if inputKind.isDump then lexDoubleAngle else lexSourceAngle false
      let _ ← pstring ")"
      let endB ← getByte     -- `$endpos` = just after `)`
      lexWs
      -- core_parser.mly:1571 `PEundef (region ($startpos, $endpos) NoCursor, ub)`:
      -- the node carries ITS OWN region (Z-01 Pos row: it was `loc0`,
      -- resolved to a file-only region by stampLibraryFile) — resolved to
      -- line/column against the input's newline table at stamping.
      let undefLoc := markerLoc startB endB
      -- Mirror OCaml scan_ub (parsers/core/core_lexer.mll:221-232): the
      -- <<...>> payload is first looked up in Undefined.ub_str_bimap (known
      -- UB names round-trip to their constructors); an unknown name is
      -- accepted only in the DUMMY(<str>) spelling, unwrapping to DUMMY
      -- <str> (remove_prefix "<<DUMMY(" / trim_end 3 there ≡ dropping
      -- "DUMMY(" and ")" here, since lexDoubleAngle already stripped the
      -- angles); anything else raises Core_lexer_invalid_ubname there and
      -- fails here. Previously we wrapped the payload in DUMMY
      -- unconditionally, so std.core's undef(<<DUMMY(align_alloc)>>)
      -- rendered DUMMY(DUMMY(align_alloc)) — the cn_coverage mask_ptr.c
      -- UB_DIFF.
      -- The library reader deliberately refuses '>' in DUMMY payloads.
      -- A later )>> can even span two apparent calls. The input scan
      -- rules that out before committing to the shorter token.
      match lookupR ubStr ub_str_bimap with
      | some ub => return (mkPE (PEundef undefLoc ub))
      | none =>
        if ubStr.startsWith "DUMMY(" && ubStr.endsWith ")" then
          return (mkPE (PEundef undefLoc (DUMMY ((ubStr.drop 6).dropEnd 1).toString)))
        else
          fail s!"invalid ub name: <<{ubStr}>>"
    | some "error" =>
      lexSym "("
      -- pp_core.ml prints a quoted message. Library source requires
      -- the lexer's STRING token, spelled <<<name>>>.
      let msg ← if inputKind.isDump then do
          match ← peek? with
          | some '"' => lexStr
          | _ => lexTripleAngle
        else lexSourceAngle true
      lexSym ","
      let pe ← pPexpr
      lexSym ")"
      return (mkPE (PEerror msg pe))
    | some "not" =>
      lexSym "("
      let pe ← pPexpr
      lexSym ")"
      return (mkPE (PEnot pe))
    | some "memop" =>
      lexSym "("
      -- core_parser.mly:1608 requires PURE_MEMOP_OP here. The lexer
      -- emits no such token. Effectful memop uses a separate production.
      let memop ← dumpOnly pPureMemop
      lexSym ","
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEmemop memop pes))
    | some "array_shift" =>
      lexSym "("
      let pe1 ← pPexpr
      lexSym ","
      let ty ← pCoreCtype
      lexSym ","
      let pe2 ← pPexpr
      lexSym ")"
      return (mkPE (PEarray_shift pe1 ty pe2))
    | some "member_shift" =>
      lexSym "("
      let pe1 ← pPexpr
      lexSym ","
      let s ← lexSymId
      lexSym ","
      lexSym "."
      let cid ← pCabsId
      lexSym ")"
      return (mkPE (PEmember_shift pe1 s cid))
    | some "is_scalar" =>
      lexSym "("
      let pe ← pPexpr
      lexSym ")"
      return (mkPE (PEis_scalar pe))
    | some "is_integer" =>
      lexSym "("
      let pe ← pPexpr
      lexSym ")"
      return (mkPE (PEis_integer pe))
    | some "is_signed" =>
      lexSym "("
      let pe ← pPexpr
      lexSym ")"
      return (mkPE (PEis_signed pe))
    | some "is_unsigned" =>
      lexSym "("
      let pe ← pPexpr
      lexSym ")"
      return (mkPE (PEis_unsigned pe))
    | some "are_compatible" =>
      lexSym "("
      let pe1 ← pPexpr
      lexSym ","
      let pe2 ← pPexpr
      lexSym ")"
      return (mkPE (PEare_compatible pe1 pe2))
    | some "let" =>
      let pat ← pPattern
      lexSym "="
      let pe1 ← pPexpr
      lexKw "in"
      let pe2 ← pPexpr
      return (mkPE (PElet pat pe1 pe2))
    | some "if" =>
      pPexprIfTail (inputKind.isDump && minPrec > 0)
    | some "case" =>
      let pe ← pPexpr
      lexKw "of"
      let mut pairs := #[]
      while true do
        match ← attempt (some <$> pPatternPair pPexpr pPattern) <|> pure none with
        | some p => pairs := pairs.push p
        | none => break
      lexKw "end"
      return (mkPE (PEcase pe pairs.toList))
    | some "True" => return (mkPE (PEval Vtrue))
    | some "False" => return (mkPE (PEval Vfalse))
    | some "Unit" => return (mkPE (PEval Vunit))
    -- Constructor keywords (must match OCaml lexer keywords exactly)
    | some "Specified" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor Cspecified pes))
    | some "Unspecified" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor Cunspecified pes))
    | some "Ivmax" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor Civmax pes))
    | some "Ivmin" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor Civmin pes))
    | some "Ivsizeof" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor Civsizeof pes))
    | some "Ivalignof" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor Civalignof pes))
    | some "IvCOMPL" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor CivCOMPL pes))
    | some "IvAND" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor CivAND pes))
    | some "IvOR" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor CivOR pes))
    | some "IvXOR" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor CivXOR pes))
    | some "Fvfromint" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor Cfvfromint pes))
    | some "Ivfromfloat" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor Civfromfloat pes))
    | some "Array" =>
      lexSym "("
      let pes ← sepByComma pPexpr
      lexSym ")"
      return (mkPE (PEctor Carray pes))
    -- Value keywords
    | some "NULL" =>
      lexSym "("
      let ty ← pCtype
      lexSym ")"
      return (mkPE (PEval (Vobject (OVpointer (CerbMem.nullPtrval ty)))))
    | some "Cfunction" =>
      lexSym "("
      let nm ← pName
      lexSym ")"
      -- Hand-written Core uses the OCaml parser's null placeholder
      -- (core_parser.mly:1540–1541, Z2-CP-19). In a dump this is the
      -- printer's representation of a real function pointer
      -- (impl_mem.ml:567–568), needed to execute libc-internal calls.
      match inputKind, nm with
      | .library, _ => return (mkPE (PEval (Vobject (OVpointer (CerbMem.nullPtrval (Ctype [] Void0))))))
      | .dump, generic_name.Sym s => return (mkPE (PEval (Vobject (OVpointer (CerbMem.funPtrval s)))))
      | .dump, Impl _ => fail "Cfunction of an impl constant"
    | some "IvMaxAlignment" =>
      -- core_parser.mly:1536-1537: `integer_ival (Z.of_int
      -- (Ocaml_implementation.(get ()).max_alignment))` — the IMPLEMENTATION
      -- record's value (DefaultImpl.max_alignment = 8,
      -- ocaml_implementation.ml:151-152; MorelloImpl's 16 only under CHERI,
      -- refused). Zero-discrepancy Z-76 (dynamic-addrs record §6): this was
      -- the literal 16 while CerberusImpl.max_alignment declared 8, so every
      -- Lean malloc/realloc (std.core `alloc(IvMaxAlignment, …)`) was
      -- 16-aligned against the oracle's 8 (da_offset.c 16 vs 8).
      return (mkPE (PEval (Vobject (OVinteger
        (CerbMem.integerIval (CerberusImpl.max_alignment : Int))))))
    -- Expression keywords
    | some "cfunction" =>
      lexSym "("
      let pe ← pPexpr
      lexSym ")"
      return (mkPE (PEcfunction pe))
    | some id =>
      -- Zero-discrepancy Z2-CP-01: the pp prints an `OVfloating` through
      -- OCaml `string_of_float` (pp_core.ml:279-282), which renders the
      -- IEEE infinities and NaN as the IDENTIFIER-shaped `inf`, `-inf`,
      -- `nan`; the OCaml Core grammar has NO float literal at all
      -- (core_lexer.mll:290-291 — the oracle never re-reads its own dumps,
      -- it runs the in-memory libc.co), so the pinned `--pp=core` dump
      -- tests/libc/libc.core carries `pure(Specified(inf))` at
      -- :53897/:53906/:64081/:64090 (proc decfloat's overflow path) and this
      -- parser lexed it as an UNBOUND symbol — every strtod/strtof overflow
      -- in libc mode was `Error {msg: "Unresolved_symbol: …"}` where the
      -- oracle answers a value (pin tests/immaculate/libc/zd-z2cp01-strtod-inf.c).
      -- Mapped to the value the oracle's AST holds. NaN payload/sign are not
      -- recoverable from the text (the pp loses them) — the sign of a printed
      -- `nan` is taken as positive, `-nan` as negative (pPexprMinus).
      -- core_lexer.mll:328 `"_" { T.UNDERSCORE }`: a bare `_` is a PATTERN
      -- token, a Parser.Error in pexpr position (zero-discrepancy Z2-CP-11:
      -- this made it `PEsym "_"`).
      if id == "_" then fail "CoreParser: `_` is not a pexpr (core_lexer.mll:328 UNDERSCORE; zero-discrepancy Z2-CP-11)"
      else if inputKind.isDump && id == "inf" then return (mkPE (PEval (Vobject (OVfloating (1.0 / 0.0 : Float)))))
      else if inputKind.isDump && id == "nan" then return (mkPE (PEval (Vobject (OVfloating (0.0 / 0.0 : Float)))))
      -- Handle __conv_int__
      else if id == "__conv_int__" then
        lexSym "("
        let ity ← pCoreIntegerType
        lexSym ","
        let pe ← pPexpr
        lexSym ")"
        return (mkPE (PEconv_int ity pe))
      -- Handle wrapI_* and catch_exceptional_condition_* variants
      else if id.startsWith "wrapI_" && (inputKind.isDump || sourceKeywords.contains id) then
        let iop' ← match pIopFromStr "wrapI" id with
          | .ok i => pure i
          | .error e => fail e
        lexSym "("
        let ity ← pCoreIntegerType
        lexSym ","
        let pe1 ← pPexpr
        lexSym ","
        let pe2 ← pPexpr
        lexSym ")"
        return (mkPE (PEwrapI ity iop' pe1 pe2))
      else if id.startsWith "catch_exceptional_condition_" && (inputKind.isDump || sourceKeywords.contains id) then
        let iop' ← match pIopFromStr "catch_exceptional_condition" id with
          | .ok i => pure i
          | .error e => fail e
        lexSym "("
        let ity ← pCoreIntegerType
        lexSym ","
        let pe1 ← pPexpr
        lexSym ","
        let pe2 ← pPexpr
        lexSym ")"
        return (mkPE (PEcatch_exceptional_condition ity iop' pe1 pe2))
      else
        -- Could be a symbol or a call
        let s := mkSym id
        match ← peek? with
        | some '(' => -- function call
          lexSym "("
          let args ← sepByComma pPexpr
          lexSym ")"
          return (mkPE (PEcall (Sym s) args))
        | _ => return (mkPE (PEsym s))  -- just a variable
    | none =>
      let number ← if inputKind.isDump then lexNumLit else NumLit.int <$> lexSourceInt
      match number with
      | .int n => return (mkPE (PEval (Vobject (OVinteger (CerbMem.integerIval n)))))
      | .float f => return (mkPE (PEval (Vobject (OVfloating (f)))))

/- ### The PEif reparse ambiguity (arc-6 S1)

`--pp core` NEVER parenthesizes a PEif: precedence_pexpr gives PEif
`None` (pp_core.ml:69-98) and `compare_precedence None _ = true`
(pp_core.ml:161-164), so `PEop(op, PEif …, rhs)` prints exactly like
`PEif(…, else-branch = PEop(op, …, rhs))`. The ONLY generator of
PEif-as-binop-operand in our corpora is the elaborator's integer
promotion wrapper `if all_values_representable_in(T1,T2) then
conv_int(…) else conv_int(…)` (its branches are always calls — atoms),
appearing either as a binop RHS (`conv_int(…) < if …`) or as the FIRST
atom of an if condition (`if if …`, 39 sites in the pinned libc dump).
In a dump, bound the branches of such an if to atoms (pPexprPrec 8,
no binops or cons). In library source, follow the OCaml grammar instead
(Z2-CP-05). ELSE has the lowest precedence (core_parser.mly:1118),
so the else branch of `a + if c then x else y * 2` includes the product.
The condition can itself be a complete conditional. -/

/-- Parse `cond then e1 else e2` after the `if` keyword; `bounded`
    restricts the branches to atoms (see the ambiguity note above). -/
private partial def pPexprIfTail (bounded : Bool) : P PE := do
  let pe1 ← if inputKind.isDump then pPexprCondChain else pPexpr
  lexKw "then"
  let pe2 ← if bounded then pPexprPrec 8 else pPexpr
  lexKw "else"
  let pe3 ← if bounded then pPexprPrec 8 else pPexpr
  return (mkPE (PEif pe1 pe2 pe3))

/-- Parse an if-condition: a leading `if` atom is the promotion wrapper
    (operand-bounded), continued by the ordinary binop chain. -/
private partial def pPexprCondChain : P PE := do
  match ← attempt (some <$> (do lexKw "if"; pPexprIfTail true)) <|> pure none with
  | some lhs => pPexprBinopLoop lhs 0
  | none => pPexpr

/-- Binop / cons precedence-climbing loop continuing from a parsed lhs. -/
private partial def pPexprBinopLoop (lhs0 : PE) (minPrec : Nat) : P PE := do
  let mut lhs := lhs0
  while true do
    -- Phase 1: try to match operator with sufficient precedence (with backtracking)
    let opOpt ← attempt (some <$> do
      -- Try :: first (precedence 5, right-associative)
      let isConsOp ← (attempt (lexSym "::" *> pure true)) <|> pure false
      if isConsOp then
        if 5 < minPrec then fail "prec"
        return (none, 5)  -- (none = cons op, nextMin = 5 for right-assoc)
      else
        let op ← pBinop
        let (prec, nextMin) := opPrecInfo op
        if prec < minPrec then fail "prec"
        return (some op, nextMin)
    ) <|> pure none
    -- Phase 2: parse RHS (committed) or break
    match opOpt with
    | none => break
    | some (opOpt, nextMin) =>
      let rhs ← pPexprPrec nextMin
      match opOpt with
      | none => lhs := mkPE (PEctor Ccons [lhs, rhs])
      | some op =>
        -- core_parser.mly:1195 `%nonassoc CARET`: a chained `a ^ b ^ c` is a
        -- Parser.Error on the oracle (zero-discrepancy Z2-CP-04: this
        -- accepted it left-associated) — refuse the second `^`.
        if op == OpExp then
          match ← peek? with
          | some '^' => fail "CoreParser: chained `^` is non-associative (core_parser.mly:1195 %nonassoc CARET; zero-discrepancy Z2-CP-04)"
          | _ => pure ()
        lhs := mkPE (PEop op lhs rhs)
  return lhs

/-- Precedence climbing parser for binary operators and :: cons. -/
private partial def pPexprPrec (minPrec : Nat) : P PE := do
  let lhs ← pPexprAtom minPrec
  pPexprBinopLoop lhs minPrec

/-- Parse a pure expression with full operator precedence. -/
private partial def pPexpr : P PE := pPexprPrec 0

end

/-! ## Action/Paction/Expr mutual block -/

mutual

-- Action helpers

private partial def pActionCreate : P Act := do
  lexKw "create"
  lexSym "("
  let pe1 ← pPexpr
  lexSym ","
  let pe2 ← pPexpr
  lexSym ")"
  return (Create pe1 pe2 (PrefOther "Core"))

private partial def pActionCreateReadOnly : P Act := do
  lexKw "create_readonly"
  lexSym "("
  let pe1 ← pPexpr
  lexSym ","
  let pe2 ← pPexpr
  lexSym ","
  let pe3 ← pPexpr
  lexSym ")"
  return (CreateReadOnly pe1 pe2 pe3 (PrefOther "Core"))

private partial def pActionAlloc : P Act := do
  lexKw "alloc"
  lexSym "("
  let pe1 ← pPexpr
  lexSym ","
  let pe2 ← pPexpr
  lexSym ")"
  return (Alloc0 pe1 pe2 (PrefOther "Core"))

private partial def pActionFree : P Act := do
  lexKw "free"
  lexSym "("
  let pe ← pPexpr
  lexSym ")"
  return (Kill Dynamic0 pe)

private partial def pActionKill : P Act := do
  lexKw "kill"
  lexSym "("
  let ct ← pCoreCtype
  lexSym ","
  let pe ← pPexpr
  lexSym ")"
  return (Kill (Static0 ct) pe)

private partial def pActionStore : P Act := do
  lexKw "store"
  lexSym "("
  let pe1 ← pPexpr
  lexSym ","
  let pe2 ← pPexpr
  lexSym ","
  let pe3 ← pPexpr
  let mo ← (attempt (do lexSym ","; pMemoryOrder)) <|> pure NA
  lexSym ")"
  return (Store0 false pe1 pe2 pe3 mo)

private partial def pActionStoreLock : P Act := do
  lexKw "store_lock"
  lexSym "("
  let pe1 ← pPexpr
  lexSym ","
  let pe2 ← pPexpr
  lexSym ","
  let pe3 ← pPexpr
  let mo ← (attempt (do lexSym ","; pMemoryOrder)) <|> pure NA
  lexSym ")"
  return (Store0 true pe1 pe2 pe3 mo)

private partial def pActionLoad : P Act := do
  lexKw "load"
  lexSym "("
  let pe1 ← pPexpr
  lexSym ","
  let pe2 ← pPexpr
  let mo ← (attempt (do lexSym ","; pMemoryOrder)) <|> pure NA
  lexSym ")"
  return (Load0 pe1 pe2 mo)

private partial def pActionSeqRMW : P Act := do
  lexKw "seq_rmw"
  lexSym "("
  let pe1 ← pPexpr
  lexSym ","
  let pe2 ← pPexpr
  lexSym ","
  let s ← lexSymId
  lexSym "=>"
  let pe3 ← pPexpr
  lexSym ")"
  -- Keep the actual address. The libc dump represents an elaborated
  -- AST. OCaml loses this operand when parsing library source, so
  -- relocAct rejects it at runtime admission (Z2-CP-15, tray 35).
  return (SeqRMW false pe1 pe2 s pe3)

private partial def pActionSeqRMWForward : P Act := do
  lexKw "seq_rmw_with_forward"
  lexSym "("
  let pe1 ← pPexpr
  lexSym ","
  let pe2 ← pPexpr
  lexSym ","
  let s ← lexSymId
  lexSym "=>"
  let pe3 ← pPexpr
  lexSym ")"
  return (SeqRMW true pe1 pe2 s pe3)

private partial def pActionRMW : P Act := do
  lexKw "rmw"
  lexSym "("
  let pe1 ← pPexpr
  lexSym ","
  let pe2 ← pPexpr
  lexSym ","
  let pe3 ← pPexpr
  lexSym ","
  let pe4 ← pPexpr
  lexSym ","
  let mo1 ← pMemoryOrder
  lexSym ","
  let mo2 ← pMemoryOrder
  lexSym ")"
  return (RMW0 pe1 pe2 pe3 pe4 mo1 mo2)

private partial def pActionFence : P Act := do
  lexKw "fence"
  lexSym "("
  let mo ← pMemoryOrder
  lexSym ")"
  return (Fence0 mo)

/-- Parse a memory action. -/
private partial def pAction : P Act := do
  -- Peek at first char to narrow alternatives
  let c ← peek?
  match c with
  | some 'c' => (attempt pActionCreate) <|> pActionCreateReadOnly
  | some 'a' => pActionAlloc
  | some 'f' => (attempt pActionFree) <|> pActionFence
  | some 'k' => pActionKill
  | some 's' => (attempt pActionStoreLock) <|> (attempt pActionStore) <|> (attempt pActionSeqRMWForward) <|> pActionSeqRMW
  | some 'l' => pActionLoad
  | some 'r' => pActionRMW
  | _ => fail "expected action keyword"

/-- Parse a paction (action with polarity). -/
private partial def pPaction : P PAct :=
      (attempt (do
        let startB ← getByte
        lexKw "neg"
        lexSym "("
        let act ← pAction
        let _ ← pstring ")"
        let endB ← getByte   -- `$endpos` = just after `)`
        lexWs
        -- core_parser.mly:1745-1746 `NEG _act= delimited(LPAREN, action, RPAREN)
        -- { Paction (Neg, Action (region ($startpos, $endpos) NoCursor, (), _act)) }`
        -- — the region spans `neg ( … )` (Z-01 Pos row; pre-merge audit F6: this
        -- spanned the inner action only; no `neg(` occurs in std.core/impls)
        return (Paction Neg0 (Action (markerLoc startB endB) () act))))
  <|> (do
        let startB ← getByte
        let act ← pAction
        let endB ← lastTokenEndByte
        return (Paction Pos (Action (markerLoc startB endB) () act)))   -- .mly:1746

-- Expr helpers

private partial def pExprParen : P Expr' := do
  lexSym "("
  let e ← pExpr
  lexSym ")"
  return e

private partial def pExprPure : P Expr' := do
  lexKw "pure"
  lexSym "("
  let pe ← pPexpr
  lexSym ")"
  return (mkE (Epure pe))

private partial def pExprMemop : P Expr' := do
  lexKw "memop"
  lexSym "("
  let memop ← pMemopOp
  lexSym ","
  let pes ← sepByComma pPexpr
  lexSym ")"
  return (mkE (Ememop memop pes))

private partial def pExprLet : P Expr' := do
  lexKw "let"
  let pat ← pPattern
  lexSym "="
  let pe ← pPexpr
  lexKw "in"
  let e ← pExpr
  return (mkE (Elet pat pe e))

private partial def pExprLetWeak : P Expr' := do
  lexKw "let"
  lexKw "weak"
  let pat ← pPattern
  lexSym "="
  let e1 ← pExpr
  lexKw "in"
  let e2 ← pExpr
  return (mkE (Ewseq pat e1 e2))

private partial def pExprLetStrong : P Expr' := do
  lexKw "let"
  lexKw "strong"
  let pat ← pPattern
  lexSym "="
  let e1 ← pExpr
  lexKw "in"
  let e2 ← pExpr
  return (mkE (Esseq pat e1 e2))

private partial def pExprIf : P Expr' := do
  lexKw "if"
  let pe ← pPexpr
  lexKw "then"
  let e2 ← pExpr
  lexKw "else"
  let e3 ← pExpr
  return (mkE (Eif pe e2 e3))

private partial def pExprCase : P Expr' := do
  lexKw "case"
  let pe ← pPexpr
  lexKw "of"
  let mut pairs := #[]
  while true do
    match ← attempt (some <$> pPatternPair pExpr pPattern) <|> pure none with
    | some p => pairs := pairs.push p
    | none => break
  lexKw "end"
  return (mkE (Ecase pe pairs.toList))

private partial def pExprPcall : P Expr' := do
  lexKw "pcall"
  lexSym "("
  let nm ← pName
  -- Arguments are optional
  let pes ← (attempt (do lexSym ","; sepByComma1 pPexpr)) <|> pure []
  lexSym ")"
  return (mkE (Eproc () nm pes))

private partial def pExprCcall : P Expr' := do
  lexKw "ccall"
  lexSym "("
  let peTy ← pPexpr
  lexSym ","
  let pe ← pPexpr
  let pes ← (attempt (do lexSym ","; sepByComma1 pPexpr)) <|> pure []
  lexSym ")"
  return (mkE (Eccall () peTy pe pes))

private partial def pExprUnseq : P Expr' := do
  lexKw "unseq"
  lexSym "("
  let es ← sepByComma pExpr
  lexSym ")"
  return (mkE (Eunseq es))

private partial def pExprBound : P Expr' := do
  lexKw "bound"
  lexSym "("
  let e ← pExpr
  lexSym ")"
  return (mkE (Ebound e))

private partial def pExprSave : P Expr' := do
  lexKw "save"
  let s ← lexSymId
  lexSym ":"
  let bTy ← pCoreBaseType
  lexSym "("
  let xs ← sepByComma (do
    let s' ← lexSymId
    lexSym ":"
    let bTy' ← pCoreBaseType
    lexSym ":="
    let pe ← pPexpr
    return (s', ((bTy', none), pe)))
  lexSym ")"
  lexKw "in"
  let e ← pExpr
  return (mkE (Esave (s, bTy) xs e))

private partial def pExprRun : P Expr' := do
  lexKw "run"
  let s ← lexSymId
  lexSym "("
  let pes ← sepByComma pPexpr
  lexSym ")"
  return (mkE (Erun () s pes))

private partial def pExprNd : P Expr' := do
  lexKw "nd"
  lexSym "("
  let es ← sepByComma pExpr
  lexSym ")"
  return (mkE (End es))

private partial def pExprPar : P Expr' := do
  lexKw "par"
  lexSym "("
  let es ← sepByComma pExpr
  lexSym ")"
  return (mkE (Epar es))

private partial def pExprNeg : P Expr' := do
  let startB ← getByte
  lexKw "neg"
  lexSym "("
  let act ← pAction
  let _ ← pstring ")"
  let endB ← getByte
  lexWs
  return (mkE (Eaction (Paction Neg0 (Action (markerLoc startB endB) () act))))   -- .mly:1745-1746, spans `neg ( … )`

private partial def pExprAction : P Expr' := do
  let pact ← pPaction
  return (mkE (Eaction pact))

private partial def pExprAtom : P Expr' := do
  -- First-char dispatch to reduce attempt chains
  let c ← peek?
  match c with
  | some '(' => pExprParen
  | some 'u' => (attempt pExprUnseq) <|> pExprAction
  | some 'p' => (attempt pExprPure) <|> (attempt pExprPcall) <|> (attempt pExprPar) <|> pExprAction
  | some 'm' => (attempt pExprMemop) <|> pExprAction
  | some 'l' => (attempt pExprLetWeak) <|> (attempt pExprLetStrong) <|> (attempt pExprLet) <|> pExprAction
  | some 'i' => (attempt pExprIf) <|> pExprAction
  | some 'c' => (attempt pExprCase) <|> (attempt pExprCcall) <|> pExprAction
  | some 'b' => (attempt pExprBound) <|> pExprAction
  | some 's' => (attempt pExprSave) <|> pExprAction
  | some 'r' => (attempt pExprRun) <|> pExprAction
  | some 'n' => (attempt pExprNeg) <|> (attempt pExprNd) <|> pExprAction
  | _ => pExprAction

/- ### Layout-sensitive `;` sequencing (arc-6 S1)

pp_expr prints unit-pattern Esseq as `(pp e1 ^^^ P.semi) ^^ P.hardline
^^ pp e2` (pp_core.ml:648-649) with NO parentheses ever placed around
e1, while Eif/Esave branch bodies are printed under `P.nest 2`
(pp_if/pp_let, pp_core.ml:655-664/619-629). The token stream alone is
therefore ambiguous: in

    if c then
      kill(…) ;
      run l(…)
    else
      pure(Unit) ;
    rest

the `; rest` sequel belongs to the SEQUENCE CONTAINING THE IF, not to
the else branch — distinguishable only by layout: hardline puts every
Esseq sequel on a new line at the SEQUENCE's own indentation, whereas
branch bodies sit strictly deeper (and one-lined groups keep the sequel
on the next line at the outer indent, since hardline never flattens).
A greedy `;` would silently re-associate the rest of a procedure body
into the else branch — wrong AST, wrong execution (found via the libc
fwrite path, arc-6 S1). RULE: a `;`-sequel is consumed only if its
first token's column is ≥ the column at which the current sequence's
first expression started; otherwise the `;` is left for the enclosing
(shallower) sequence.
This rule is for dumps alone (Z2-CP-06). In library source `;`
binds more tightly than IN and ELSE regardless of indentation
(core_parser.mly:1118, 1132–1134). Parentheses delimit the inner scope. -/

-- Handle semicolon sequencing: e1 ; e2 (layout rule above)
private partial def pExprSeq (startCol : Nat) (lhs : Expr') : P Expr' := do
  let seq ← attempt (do
      lexSym ";"
      if inputKind.isDump then
        if (← getCol) < startCol then fail "outdented ;-sequel belongs to an enclosing sequence"
      pure true) <|> pure false
  if seq then
    let rhs ← pExpr
    return (mkE (Esseq (Pattern [] (CaseBase (none, BTy_unit))) lhs rhs))
  else return lhs

/-- Parse an effectful expression. -/
private partial def pExpr : P Expr' := do
  let col ← if inputKind.isDump then getCol else pure 0
  let lhs ← pExprAtom
  pExprSeq col lhs

end

end Reader

/-! ## Top-level Declaration Parsers -/

/-- Result of parsing a single declaration.

    `procDecl` carries the optional `[ailname = "..."]` attribute string:
    OCaml's core parser attaches the attribute list to `Proc_decl`
    (core_parser.mly:39, grammar :1804) and registers it in the
    StdMode ailnames map at symbolification (core_parser.mly:1037-1041 →
    `register_ailname`, :157-159). -/
inductive Decl where
  | funDecl : sym → generic_fun_map_decl Unit Unit → Decl
  | procDecl : sym → Option String → generic_fun_map_decl Unit Unit → Decl
  | implDecl : String → generic_impl_decl Unit → Decl
  | globDecl : sym → generic_globs Unit Unit → Decl
  | tagDecl : sym → (CerbLocation.Loc × tag_definition) → Decl
  | builtinDecl : sym → generic_fun_map_decl Unit Unit → Decl

/-- Parse a parameter list: (sym1 : bTy1, sym2 : bTy2, ...) -/
private partial def pParamList : P (List (sym × core_base_type)) := do
  lexSym "("
  let params ← sepByComma (do
    let s ← lexSymId
    lexSym ":"
    let bTy ← Reader.pCoreBaseType
    return (s, bTy))
  lexSym ")"
  return params

/-- Parse a single struct/union field: name : 'ctype' (no dot prefix per OCaml grammar) -/
private partial def pDefField : P (identifier × (attributes × Option alignment × qualifiers × ctype)) := do
  let cid ← pCabsId
  lexSym ":"
  let ty ← pCoreCtype
  return (cid, (no_attributes, none, no_qualifiers, ty))

/-- Parse struct/union field definitions. Returns (fields, optional flex member). -/
private partial def pDefFields : P (List (identifier × (attributes × Option alignment × qualifiers × ctype)) × Option flexible_array_member) := do
  let mut fields : List (identifier × (attributes × Option alignment × qualifiers × ctype)) := []
  while true do
    match ← attempt (some <$> pDefField) <|> pure none with
    | some f => fields := fields ++ [f]
    | none => break
  -- core_parser.mly:1759-1761 `def_fields` is NON-EMPTY (zero-discrepancy
  -- Z2-CP-11: zero fields were accepted here)
  if fields.isEmpty then fail "CoreParser: `def struct/union` needs at least one field (core_parser.mly:1759-1761; zero-discrepancy Z2-CP-11)"
  -- Check if last field is a flexible array member
  match fields.getLast? with
  | some (ident, (attrs, _, qs, Ctype _ (Array0 elemTy none))) =>
    let init := fields.dropLast
    return (init, some (FlexibleArrayMember attrs ident qs elemTy))
  | _ => return (fields, none)

/-- Parse a fun declaration. -/
private partial def pFunDecl : P Decl := do
  -- Check if this is an impl fun (next token is <...>)
  let c? ← peek?
  match c? with
  | some '<' =>
    let iCst ← lexImplToken
    -- the oracle's LEXER validates every `<…>` lexeme (scan_impl, core_lexer.mll:
    -- 209-218 — Core_lexer_invalid_implname), declaration position included;
    -- mirror that here (pre-merge audit F2: this arm stored the raw name and
    -- Main.loadCoreImpl's fail-stop was reachable on an invalid `.impl` name)
    match pImplConstant iCst with
    | .error e => fail e
    | .ok _ => pure ()
    let params ← pParamList
    lexSym ":"
    let bTy ← Reader.pCoreBaseType
    lexSym ":="
    let body ← Reader.pPexpr
    return (Decl.implDecl iCst (IFun bTy params body))
  | _ =>
    let s ← lexSymId
    let params ← pParamList
    lexSym ":"
    let bTy ← Reader.pCoreBaseType
    lexSym ":="
    let body ← Reader.pPexpr
    return (Decl.funDecl s (Fun bTy params body))

/-- Parse a proc declaration.

    The optional `[ailname = "..."]` attribute is CAPTURED, not discarded:
    it binds a C name to this proc symbol for the stdlib ailnames map
    (OCaml: grammar core_parser.mly:1804 `PROC attrs_opt= attribute?`,
    attribute :1222-1227 = bracketed comma-separated `ailname = "str"`
    pairs; consumed by `hasAilname` :48-52, which takes the HEAD attribute,
    at Proc_decl symbolification :1037-1041). Spacing like `ailname= "x"`
    (std.core:398) is tolerated because lexing skips whitespace. -/
private partial def pProcDecl : P Decl := do
  -- optional attributes
  let attrs ← (attempt (do
    lexLeftBracket
    let pairs ← sepByComma (do
      lexKw "ailname"
      lexSym "="
      let s ← lexStr
      return s)
    lexSym "]"
    return pairs)) <|> pure []
  let s ← lexSymId
  -- Bodyless declaration form: `proc name (bTy, ...)` with UNNAMED
  -- parameter types, no return type, no body. This is how pp_core prints
  -- a ProcDecl fun-map entry (pp_core.ml:783-785: symbol + parens'd
  -- comma-list of core_base_types only) — a PP-ONLY form:
  -- core_parser.mly has NO production for it (proc_declaration
  -- :1803-1809 requires named params, `: eff bTy` and a body). The
  -- declared return base type is NOT printed and hence unrecoverable
  -- from text; we record BTy_unit. Consumers never read it: a decl-only
  -- symbol reaching call_proc yields Nothing (core_run.lem:46-51,
  -- ProcDecl is not a Proc), and for def+decl duplicate names
  -- (__strtox/__strtoxd) the loader's fun-map construction lets the
  -- Proc definition win (see Main.loadLibc).
  match ← attempt (some <$> (do
      lexSym "("
      let tys ← sepByComma Reader.pCoreBaseType
      lexSym ")"
      -- a following ':' would mean this was really a zero-arg full proc
      match ← peek? with
      | some ':' => fail "full proc, not a decl"
      | _ => pure tys)) <|> pure none with
  | some tys =>
    unless inputKind.isDump do fail "a library procedure must have a body"
    return (Decl.procDecl s attrs.head? (ProcDecl loc0 BTy_unit tys))
  | none =>
  let params ← pParamList
  lexSym ":"
  lexKw "eff"
  let bTy ← Reader.pCoreBaseType
  lexSym ":="
  let body ← Reader.pExpr
  -- hasAilname (core_parser.mly:48-52): first attribute wins
  return (Decl.procDecl s attrs.head? (Proc loc0 none bTy params body))

/-- Parse a struct definition: def struct name := fields -/
private partial def pDefStruct : P Decl := do
  lexKw "struct"
  let tag ← lexSymId
  lexSym ":="
  let (fields, flexOpt) ← pDefFields
  return (Decl.tagDecl tag (loc0, StructDef fields flexOpt))

/-- Parse a union definition: def union name := fields —
    core_parser.mly:1775-1777 `UnionDef (xs @ [last])`: for a UNION the
    last field is an ordinary member even when its type is an incomplete
    array (the flexible-array rule :1765-1770 is the STRUCT arm's).
    Zero-discrepancy Z2-CP-11: this dropped a trailing `T x[]` member. -/
private partial def pDefUnion : P Decl := do
  lexKw "union"
  let tag ← lexSymId
  lexSym ":="
  let (fields, flexOpt) ← pDefFields
  let fields := match flexOpt with
    | none => fields
    | some (FlexibleArrayMember attrs ident qs elemTy) =>
      fields ++ [(ident, (attrs, none, qs, Ctype [] (Array0 elemTy none)))]
  return (Decl.tagDecl tag (loc0, UnionDef fields))

/-- Parse a def declaration (impl constant or struct/union). -/
private partial def pDefDecl : P Decl := do
  -- Check what follows: <impl>, struct, union
  let c? ← peek?
  match c? with
  | some '<' =>
    let iCst ← lexImplToken
    match pImplConstant iCst with   -- scan_impl at the declaration too (audit F2, see pFunDecl)
    | .error e => fail e
    | .ok _ => pure ()
    lexSym ":"
    let bTy ← Reader.pCoreBaseType
    lexSym ":="
    let body ← Reader.pPexpr
    return (Decl.implDecl iCst (Def bTy body))
  | _ =>
    (attempt pDefStruct) <|> pDefUnion

/-- Parse a glob declaration. -/
private partial def pGlobDecl : P Decl := do
  let s ← lexSymId
  lexSym ":"
  let bTy ← Reader.pCoreType
  -- Parse required [ailctype = 'ctype'] attribute
  lexSym "["
  lexKw "ail_ctype"
  lexSym "="
  let ct ← pCoreCtype
  lexSym "]"
  lexSym ":="
  let body ← Reader.pExpr
  return (Decl.globDecl s (GlobalDef (bTy, ct) body))

/-- Parse a builtin declaration. -/
private partial def pBuiltinDecl : P Decl := do
  let s ← lexSymId
  lexSym "("
  let paramTys ← sepByComma Reader.pCoreBaseType
  lexSym ")"
  lexSym ":"
  lexKw "eff"
  let bTy ← Reader.pCoreBaseType
  return (Decl.builtinDecl s (BuiltinDecl loc0 bTy paramTys))

/-- Each declaration has a distinct leading keyword. Commit to its
    parser so a later error is reported at the offending token. -/
private def pDeclaration : P Decl := do
  match ← lexIdent with
  | "fun" => pFunDecl
  | "proc" => pProcDecl
  | "def" => pDefDecl
  | "glob" => pGlobDecl
  | "builtin" => pBuiltinDecl
  | name => fail s!"expected a declaration, got '{name}'"

/-! ## CoreFile output structure -/

/-- The parsed Core file result.

    `ailnames` mirrors the StdMode symbolify state's ailnames map
    (core_parser.mly:77, returned as `Rstd (st.ailnames, fun_map)`
    :1076-1080): C-name → proc symbol, populated ONLY from `[ailname]`
    attributes on proc declarations (`register_ailname`,
    core_parser.mly:157-159, invoked at :1037-1041). `fun`/`builtin`
    declaration names are never registered. -/
structure CoreFile where
  funs : List (sym × generic_fun_map_decl Unit Unit) := []
  procs : List (sym × generic_fun_map_decl Unit Unit) := []
  impls : List (String × generic_impl_decl Unit) := []
  tagDefs : List (sym × (CerbLocation.Loc × tag_definition)) := []
  globs : List (sym × generic_globs Unit Unit) := []
  builtins : List (sym × generic_fun_map_decl Unit Unit) := []
  ailnames : List (String × sym) := []

/-! The libc loader's parameter-shadowing speedbump (upstream tray 65).
The dump reader interns names file-wide. A binder reusing a procedure parameter
therefore conflates the two even when the printer's original symbols were
distinct. Check the parsed tree, including pure subexpressions and action
binders, before stitching metadata. This detects the observed printer loss;
it is not a proof of text transport fidelity or a general scope checker. -/

private def checkParameterBinder (params : List sym) (s : sym) : Except sym Unit :=
  if params.contains s then .error s else .ok ()

private partial def checkParameterPat (params : List sym) : Pat → Except sym Unit
  | Pattern _ (CaseBase (none, _)) => pure ()
  | Pattern _ (CaseBase (some s, _)) => checkParameterBinder params s
  | Pattern _ (CaseCtor _ pats) => pats.forM (checkParameterPat params)

private partial def checkParameterPE (params : List sym) : PE → Except sym Unit
  | Pexpr _ _ pe => do
    let go := checkParameterPE params
    match pe with
    | PEsym _ | PEimpl _ | PEval _ | PEundef _ _ => pure ()
    | PEconstrained xs => xs.forM fun (_, e) => go e
    | PEerror _ e | PEmember_shift e _ _ | PEnot e | PEconv_int _ e
    | PEunion _ _ e | PEcfunction e | PEmemberof _ _ e | PEis_scalar e
    | PEis_integer e | PEis_signed e | PEis_unsigned e | PEbmc_assume e => go e
    | PEctor _ es | PEmemop _ es | PEcall _ es => es.forM go
    | PEcase e alts =>
      go e
      alts.forM fun (pat, rhs) => do checkParameterPat params pat; go rhs
    | PEarray_shift a _ b | PEop _ a b | PEwrapI _ _ a b
    | PEcatch_exceptional_condition _ _ a b | PEare_compatible a b => do go a; go b
    | PEstruct _ fields => fields.forM fun (_, e) => go e
    | PElet pat a b => do checkParameterPat params pat; go a; go b
    | PEif a b c => do go a; go b; go c

private def checkParameterAct (params : List sym) (act : Act) : Except sym Unit := do
  let go := checkParameterPE params
  match act with
  | Create a b _ | Alloc0 a b _ | Load0 a b _ | LinuxLoad a b _ => do go a; go b
  | CreateReadOnly a b c _ | Store0 _ a b c _ | LinuxStore a b c _
  | LinuxRMW a b c _ => do go a; go b; go c
  | Kill _ a => go a
  | SeqRMW _ a b s c => do checkParameterBinder params s; go a; go b; go c
  | RMW0 a b c d _ _ | CompareExchangeStrong a b c d _ _
  | CompareExchangeWeak a b c d _ _ => do go a; go b; go c; go d
  | Fence0 _ | LinuxFence _ => pure ()

private partial def checkParameterE (params : List sym) : Expr' → Except sym Unit
  | Expr _ e => do
    let go := checkParameterE params
    let pe := checkParameterPE params
    match e with
    | Epure a => pe a
    | Ememop _ es | Eproc _ _ es | Erun _ _ es => es.forM pe
    | Eaction (Paction _ (Action _ _ act)) | Eexcluded _ (Action _ _ act) =>
      checkParameterAct params act
    | Ecase a alts =>
      pe a
      alts.forM fun (pat, rhs) => do checkParameterPat params pat; go rhs
    | Elet pat a b => do checkParameterPat params pat; pe a; go b
    | Eif a b c => do pe a; go b; go c
    | Eccall _ a b es => do pe a; pe b; es.forM pe
    | Eunseq es | End es | Epar es => es.forM go
    | Ewseq pat a b | Esseq pat a b => do checkParameterPat params pat; go a; go b
    | Ebound a | Eannot _ a => go a
    | Esave (s, _) bindings body =>
      checkParameterBinder params s
      bindings.forM fun (s', (_, rhs)) => do checkParameterBinder params s'; pe rhs
      go body
    | Ewait _ => pure ()

/-- Reject a body binder with the same interned name as a procedure parameter.
    The error identifies the procedure and the conflicting binder. Every
    procedure body is checked regardless of the selected calling convention. -/
def checkParameterBinders (file : CoreFile) : Except (sym × sym) Unit := do
  for (name, decl) in file.procs do
    match decl with
    | Proc _ _ _ params body =>
      match checkParameterE (params.map Prod.fst) body with
      | .ok () => pure ()
      | .error binder => throw (name, binder)
    | ProcDecl _ _ _ | Fun _ _ _ | BuiltinDecl _ _ _ => pure ()

/-- Recursive declaration loop — errors propagate immediately (no while-loop swallowing). -/
private partial def pCoreFileGo (result : CoreFile) : P CoreFile := do
  lexWs
  match ← peek? with
  | none => return result  -- EOF
  | some _ =>
    let decl ← pDeclaration
    let result := match decl with
      | Decl.funDecl s d => { result with funs := result.funs ++ [(s, d)] }
      | Decl.procDecl s ailname? d =>
        -- register_ailname (core_parser.mly:157-159, called :1037-1041):
        -- only attribute-carrying procs land in ailnames.
        -- Preserve file order. Main.loadCoreStdlib keeps the first
        -- occurrence of a repeated ailname as in OCaml's right fold.
        { result with
          procs := result.procs ++ [(s, d)],
          ailnames := match ailname? with
            | some str => result.ailnames ++ [(str, s)]
            | none => result.ailnames }
      | Decl.implDecl name d => { result with impls := result.impls ++ [(name, d)] }
      | Decl.globDecl s g => { result with globs := result.globs ++ [(s, g)] }
      | Decl.tagDecl s td => { result with tagDefs := result.tagDefs ++ [(s, td)] }
      | Decl.builtinDecl s d => { result with builtins := result.builtins ++ [(s, d)] }
    pCoreFileGo result

/-- Parse all declarations and collect into a CoreFile.
    Dies loudly if any declaration fails to parse. core_parser.mly:1215-1217
    `start: decls= nonempty_list(declaration) EOF` — an EMPTY input is a
    Parser.Error on the oracle (zero-discrepancy Z2-CP-11: this returned an
    empty CoreFile). -/
private partial def pCoreFile : P CoreFile := do
  let cf ← pCoreFileGo {}
  if cf.funs.isEmpty && cf.procs.isEmpty && cf.impls.isEmpty && cf.tagDefs.isEmpty
      && cf.globs.isEmpty && cf.builtins.isEmpty then
    fail "CoreParser: a Core file needs at least one declaration (core_parser.mly:1215-1217 nonempty_list; zero-discrepancy Z2-CP-11)"
  return cf

end

/-! ## Entry points

The standalone expression parsers keep the original dump dialect. -/

def pPattern : P Pat := @Reader.pPattern .dump
def pPexprAtom (minPrec : Nat := 0) : P PE := @Reader.pPexprAtom .dump minPrec
def pPexpr : P PE := @Reader.pPexpr .dump
def pExpr : P Expr' := @Reader.pExpr .dump


/-! ### The symbol-hash collision tripwire (arc-14 S1 F3, sem:G6)

Raw Core-text symbol identity is the name's 64-bit hash (`mkSym` above):
probabilistic injectivity, not an invariant. Lean's `String.hash` is
MurmurHash64A(seed=11), for which collisions are CONSTRUCTIBLE — the
arc-14 S0 probe (tests/immaculate/g6-hash-collision.lean) exhibits an
identifier-charset pair — so "distinct names get distinct numbers" is a
margin. The scan below makes the margin FAIL-CLOSED, in the
CERB_FRESH_BASE floor-probe pattern: before parsing, every
identifier-shaped token in the input (comments and quoted strings
skipped — the lexical classes lexWs and the string lexer consume) is
hashed; two DISTINCT names with EQUAL hash abort the parse loudly.
Sound over-approximation: every identifier the parser interns is such a
token — including the SUFFIX-STRIPPED tag names minted via
`mkSym (stripRawSymSuffix tag)`, whose stripped form is scanned
alongside the raw token (R1, arc-14 re-mark); the extra tokens scanned
(keywords, impl-constant bodies) only make the check stricter.
DECLARED (zero-discrepancy Z2-CP-12, Z2-CP-20): the dump reader `parseFile`
interns by NAME with no scoping, arity, duplicate or startup checks. The
library reader `parseLibraryFile` resolves lexical bindings in the location
walk below. Neither is a general Core validator. The OCaml parser's scoped
`register_sym`/`lookup_sym` and its `Core_parser_*` errors (core_parser.mly:
182-227, :236, :330, :364-496) refuse malformed text this parser accepts,
and two nested binders of the SAME name can still be conflated in the dump
(`Esseq(Esseq(pat,e1,body), rest)` vs `Esseq(pat,e1,Esseq(body,rest))`
print identically). Upstream tray 65
exposed a violation under inner_arg_temps: parameter values and addresses
printed alike. The fork printer now numbers SD_FunArgValue names and
rejects their collisions with bare names within a proc. The libc loader
also rejects any body binder reusing a formal parameter name, in either
mode. These checks are speedbumps, not general scope analysis: distinct
live symbols must still have distinct printed names. Full symbol numbering
or structured transport remains queued in TODO.md. Malformed hand-written
text outside these checks remains a declared parser boundary.
SCOPE (the second-preimage boundary, stated precisely): the tripwire
quantifies over ONE parseFile input — it rules out silent conflation
WITHIN each scanned file. A hash second preimage split ACROSS parseFile
calls (a name in std.core colliding with a different name in libc.core
or a TU) is outside this scan's premise; it is covered only by the
64-bit margin plus the fact that cross-file symbol AGREEMENT is
by-name interning (same name = same hash is intended there). Residual
envelope (documented, accepted): `internSym` calls that rekey
oracle-side metadata names (Main.loadLibc) are covered only insofar as
those names also appear in a scanned file — they do, by construction:
metadata names rekey onto symbols of parsed dumps. -/

private structure ScanSt where
  seen : Std.HashMap UInt64 String := {}
  collision : Option (String × String) := none
  sourceError? : Option String := none
  deriving Inhabited

/-- Skip a block comment body to past `-}` (no nesting, matching the
    lexer); structural recursion. -/
private def scanToBlockClose : List Char → List Char
  | [] => []
  | '-' :: '}' :: r => r
  | _ :: r => scanToBlockClose r

/-- Skip a string-literal body to past the closing quote (honoring
    backslash escapes); structural recursion. -/
private def scanToQuote : List Char → List Char
  | [] => []
  | '\\' :: [] => []
  | '\\' :: _ :: r => scanToQuote r
  | '"' :: r => r
  | _ :: r => scanToQuote r

/-- One scanner step, fuel-totalized (house pattern): every step consumes
    at least one char, so fuel = input length + 1 can never exhaust; the
    exhaustion arm is a loud panic, not a silent pass. -/
private def scanStep (fuel : Nat) (st : ScanSt) (l : List Char) : ScanSt :=
  match fuel with
  | 0 => failwithI (CerbStop.render (.invariant (CerbStopSites.scanHashFuel "CoreParser.scanHashCollisions: fuel exhausted (unreachable: fuel = input length + 1)")))
  | fuel + 1 =>
    match l with
    | [] => st
    | '<' :: '<' :: 'D' :: 'U' :: 'M' :: 'M' :: 'Y' :: '(' :: rest =>
      -- "--" inside the payload is data. The parser stops at the first
      -- '>', but ocamllex takes the longest eligible DUMMY token. Reject
      -- a longer match here so backtracking cannot mask the diagnostic.
      let close := rest.dropWhile (· != '>')
      let st := match close with
        | '>' :: '>' :: tail =>
          if st.sourceError?.isNone && (String.ofList (tail.takeWhile isDummyChar)).contains ")>>"
          then { st with sourceError? := some "unsupported DUMMY payload containing a closing angle bracket" }
          else st
        | _ => st
      scanStep fuel st close
    | '-' :: '-' :: rest =>
      scanStep fuel st (rest.dropWhile (· != '\n'))     -- line comment
    | '{' :: '-' :: rest =>
      scanStep fuel st (scanToBlockClose rest)          -- block comment
    | '"' :: rest =>
      scanStep fuel st (scanToQuote rest)               -- string literal
    | '\r' :: rest =>
      -- Parsec.ws accepts CR. Library source only permits it in comments
      -- and strings, which the scanner skips above (core_lexer.mll).
      scanStep fuel { st with sourceError? := some "carriage return outside comment or string" } rest
    | c :: rest =>
      if isIdentStart c then
        let tok : String := String.ofList (c :: rest.takeWhile isIdentCont)
        let rest' := rest.dropWhile isIdentCont
        -- R1 (arc-14 re-mark, professor A): the parser ALSO interns
        -- SUFFIX-STRIPPED names (mkSym (stripRawSymSuffix tag) on
        -- struct/union tags), so a raw token can mint a SECOND hash the
        -- raw-token scan alone would never see — both forms enter the
        -- seen-map.
        let checkOne (st : ScanSt) (t : String) : ScanSt :=
          match st.seen.get? t.hash with
          | some prev =>
            if prev != t && st.collision.isNone then
              { st with collision := some (prev, t) }
            else st
          | none => { st with seen := st.seen.insert t.hash t }
        let stripped := stripRawSymSuffix tok
        let st := checkOne st tok
        let st := if stripped == tok then st else checkOne st stripped
        scanStep fuel st rest'
      else if isIdentCont c then
        -- digit-led runs (number literals): consume the whole run so a
        -- trailing letter is not misread as an identifier start
        scanStep fuel st (rest.dropWhile isIdentCont)
      else
        scanStep fuel st rest

/-- Report conflicting identifier hashes and library token errors. -/
private def scanHashCollisions (input : String) : Option (String × String) × Option String :=
  let st := scanStep (input.length + 1) {} input.toList
  (st.collision, st.sourceError?)

/-- The raw parse (markers unresolved) — use `parseFile`/`parseLibraryFile`.
    Fails if parsing produces an error (an EMPTY file is a parse error,
    Z2-CP-11). FAIL-STOPS (arc-14 F3, sem:G6) if the input contains two
    distinct hash-colliding identifiers — see the tripwire note above. -/
private def parseRaw (kind : InputKind) (input : String) : Except String CoreFile :=
  let (collision, tokenError?) := scanHashCollisions input
  match collision, kind, tokenError? with
  | some (a, b), _, _ =>
    .error s!"SYMBOL-HASH COLLISION (fail-stop): distinct Core identifiers '{a}' and '{b}' share String.hash {a.hash}; CoreParser symbol identity (mkSym) would silently conflate them (arc-14 F3 tripwire, cf. the CERB_FRESH_BASE floor probe)"
  | none, .library, some msg => .error s!"parse error: {msg}"
  | none, _, _ =>
    match (@pCoreFile kind).run input with
    | .ok cf => .ok cf
    | .error e => .error s!"parse error: {e}"


/-! ## Library-file location stamping (zero-discrepancy Z-01, noodle D1)

The OCaml Core parser stamps every node of a parsed `.core` file with a
region located IN that file: `core_parser.mly:1571` `Aloc (region
($startpos, $endpos) NoCursor)` / `PEundef (region …, ub)`, `:1744/1746`
`Action (region …)`, and the `decl_loc`s of `Proc`/`ProcDecl`/tag
definitions. std.core is loaded from `Cerb_runtime.in_runtime
"libcore/std.core"`, so `Loc.is_library_location` holds for its nodes and
the shared model (a) substitutes the enclosing C location for a
library-located UB (`core_eval.lem:602`, `core_run.lem:476`) and (b)
refuses to overwrite a thread's `current_loc` with a library location
(`core_run.lem:781`). This parser stamped `Loc.unknown` everywhere
(`loc0`/`annots0`), so `isLibraryLocation` was false, (a) kept `unknown`
and (b) overwrote `current_loc` with `unknown` whenever std.core code ran:
every UB raised while executing std.core — UB017 (`loaded_ivfromfloat`),
the printf family (UB153a/b, UB158), the free proxy's UB179*, the 47
`undef(<<DUMMY>>)` sites, every memory-op UB inside a std.core proc —
reported `unknown location` where the oracle reports the C site.

`stampLibraryFile` is the post-parse mirror: every `Aloc unknown`,
`PEundef unknown`, `Action unknown`, `Proc`/`ProcDecl`/`BuiltinDecl` loc
and tag-definition loc of the parsed file becomes `Loc.region p p
.noCursor` with `p` in `file`.
Zero-discrepancy Z2 (the Z-01 Pos row, Z1 record §10): the `PEundef` and
`Action` nodes — the two classes whose OWN location can reach a verdict —
now carry the OCaml's exact `region ($startpos, $endpos)` line/column
(byte-offset markers captured at parse time, `markerLoc`, resolved against
the input's newline table in `stampLibraryFile`; `Cerb_position` line =
`pos_lnum`, column = `1 + pos_cnum - pos_bol`). DECLARED residual (Pos
payload only): every OTHER node's region is `⟨file, 0, 0⟩` — for those,
only the FILE component is behaviour-bearing: `is_library_location` tests
the path's directory alone (pristine `util/cerb_location.ml:512-520`; the fork's resolved rule since quotation hygiene Q1 reads the same directory), every
execution-path consumer of a library-located loc dispatches on that
predicate (the three cites above), and the shared model substitutes the
enclosing C location before any std.core position is printed
(`core_eval.lem:602`, `core_run.lem:476`); the EDGE where a PEundef/Action
position itself would print — a library-located UB whose evaluation
context carries no C location — is exactly what the exact positions now
cover (no C-reachable instance is known: the driver's own startup runs no
std.core code before main's first C-located node). Not stamped:
`Symbol.Identifier` locs inside member names/ctypes (never consulted on an
execution path). `--libc` bodies are NOT stamped (the oracle's libc.co
carries the libc C-source locations, which the Core text dump does not
preserve — a separate, recorded gap: UB raised inside a libc body prints
`unknown location` on Lean; both sides classify those locs non-library).
-/

/-- The relocation context: `none` = a NON-library parse (`parseFile`): the
    parse-time position markers are erased back to `Loc.unknown` (the
    `--libc` dump keeps the recorded Z1-A1 behaviour — its bodies are not
    library-located on either side); `some (file, resolve)` = a library
    parse (`parseLibraryFile`): markers resolve to (line, column) in `file`
    and every remaining `unknown` becomes the file-only region. -/
structure RelocCtx where
  lib : Option (String × (Nat → Nat × Nat))

/-- Every Core-text position mirrors `Cerb_position.from_lexing` (the Core
    lexer/parser build all of theirs with it: parsers/core/core_lexer.mll:205,
    core_parser.mly:18, core_parser_driver.ml:19): the lexing file and line ARE
    the source file and line (no `#line` mapping on Core text). -/
private def libLoc (file : String) : CerbLocation.Loc :=
  let p : CerbLocation.Pos := { file := file, line := 0, col := 0, lexingFile := file, lexingLine := 0 }
  .region p p .noCursor

private def relocLoc (ctx : RelocCtx) : CerbLocation.Loc → CerbLocation.Loc
  | .unknown => match ctx.lib with
    | some (file, _) => libLoc file
    | none => .unknown
  | .region ⟨"", 0, b, "", 0⟩ ⟨"", 0, e, "", 0⟩ cur => match ctx.lib with
    | some (file, resolve) =>
      let (l1, c1) := resolve b
      let (l2, c2) := resolve e
      -- `from_lexing` mirror (see `libLoc`): lexing (file, line) = source (file, line)
      .region { file := file, line := l1, col := c1, lexingFile := file, lexingLine := l1 }
              { file := file, line := l2, col := c2, lexingFile := file, lexingLine := l2 } cur
    | none => .unknown
  | l => l

private def relocAnnots (ctx : RelocCtx) (annots : List annot) : List annot :=
  annots.map fun a => match a with
    | Aloc l => Aloc (relocLoc ctx l)
    | a => a

/-- Both the library resolver and the dump loader visit the struct and
    union tags inside a ctype. Only the former needs lexical state. -/
private partial def mapCtypeTagsM {m : Type → Type} [Monad m]
    (tag : sym → m sym) : ctype → m ctype
  | Ctype annots ty => do
    let go := mapCtypeTagsM tag
    let ty' ← match ty with
      | Void0 | Basic _ | Byte => pure ty
      | Array0 t n => do pure (Array0 (← go t) n)
      | Function (qs, ret) params var => do
        let rt ← go ret
        let ps ← params.mapM fun (q, t, b) => do pure (q, ← go t, b)
        pure (Function (qs, rt) ps var)
      | FunctionNoParams (qs, ret) => do pure (FunctionNoParams (qs, ← go ret))
      | Pointer qs t => Pointer qs <$> go t
      | Atomic t => Atomic <$> go t
      | Struct s => Struct <$> tag s
      | Union0 s => Union0 <$> tag s
    return Ctype annots ty'

/-! ### Library bindings

Resolve local names during the location walk. Only the runtime readers
enable allocation. The raw dump loader still needs the name-interned
tree for its transport checks and metadata join.

`Symbol.symbol_compare` uses the digest and number, ignoring the description.
Keep the library digest and use unbounded Nat numbers above the entire
UInt64 range used by `mkSym`. The two independent inputs combined by Main
use disjoint sequences, even for the std declarations, odd for the impl
declarations. Numbering depends on the tree, never the runtime directory.
It is local to that pair of libraries, not a global ID across different
builds. As before, program symbols use the program's own nonempty digest.

The ordinary environment mirrors `register_sym`, `lookup_sym`, `under_scope`
(core_parser.mly:175–214). A scope restores the bindings, never the supply.
A name with no local binding keeps its interned identity, including imported
stdlib references in the implementation. OCaml also looks up certain tag
symbols in this same environment, even if a local shadows a top-level name.
Member identifiers are separate. This does not validate arbitrary Core. -/

private structure RelocState where
  next? : Option Nat := none
  vars : List (sym × sym) := []
  globals? : Option (List sym) := none
  error? : Option String := none

private abbrev RelocM := StateM RelocState

private def underScope (body : RelocM α) : RelocM α := do
  let outer := (← get).vars
  let result ← body
  modify fun st => { st with vars := outer }
  return result

private def bindLocal (s : sym) : RelocM sym := do
  let some n := (← get).next? | return s
  let (Symbol d _ desc) := s
  let id := Symbol d n desc
  modify fun st => { st with next? := some (n + 2), vars := (s, id) :: st.vars }
  return id

private def resolutionError (msg : String) : RelocM Unit :=
  modify fun st => { st with error? := st.error? <|> some msg }

private def resolveLocal (s : sym) : RelocM sym := do
  let st ← get
  if let some bound := st.vars.lookup s then return bound
  if let some names := st.globals? then
    unless names.contains s do
      let (Symbol _ _ desc) := s
      resolutionError s!"unresolved symbol {show_symbol_description desc}"
  return s

/-- Only quoted type values go through symbolify_ctype (core_parser.mly:
    247–289, 352–354). The types inside NULL, array_shift, static kills and
    Core base types keep their parsed tags. -/
private def resolveCtype (ty : ctype) : RelocM ctype := do
  if (← get).next?.isNone then return ty
  mapCtypeTagsM resolveLocal ty

private def resolveName : generic_name sym → RelocM (generic_name sym)
  | Sym s => Sym <$> resolveLocal s
  | Impl c => pure (Impl c)

/-- Only the general-file parser registers labels (core_parser.mly:941).
    The standard library goes through symbolify_std (1027–1046), so any
    save or run fails lookup_label (709–738). Keep the first offender for
    the runtime readers. Dump parsing and standalone stamping still succeed. -/
private def noteLabel (s : sym) : RelocM Unit := do
  if (← get).next?.isSome then
    let (Symbol _ _ desc) := s
    resolutionError s!"unresolved label {show_symbol_description desc} in runtime library (save/run)"

/-- Subpatterns bind left to right, so the last occurrence of a name
    wins (core_parser.mly:309–319, mapM). Each arm has its own scope. -/
private partial def relocPat (ctx : RelocCtx) : Pat → RelocM Pat
  | Pattern annots pat_ => do
    let node ← match pat_ with
      | CaseBase (s, ty) => do pure (CaseBase (← s.mapM bindLocal, ty))
      | CaseCtor c pats => CaseCtor c <$> pats.mapM (relocPat ctx)
    return Pattern (relocAnnots ctx annots) node

private def relocArm (ctx : RelocCtx) (go : α → RelocM α) (arm : Pat × α) : RelocM (Pat × α) :=
  underScope do
    let pat ← relocPat ctx arm.1
    return (pat, ← go arm.2)

/-- Source constructor arities enforced by symbolify_pexpr
    (core_parser.mly:364–496). Arrays and tuples are variadic. -/
private def ctorArity : ctor → Option Nat
  | Cnil _ | CivNULLcap _ => some 0
  | Cspecified | Cunspecified | Cfvfromint | Civmax | Civmin | Civsizeof | Civalignof => some 1
  | Ccons | CivCOMPL | Civfromfloat => some 2
  | CivAND | CivOR | CivXOR => some 3
  | Ctuple | Carray => none

private partial def relocPE (ctx : RelocCtx) : PE → RelocM PE
  | Pexpr annots bty pe_ => do
    let r := relocPE ctx
    let node ← match pe_ with
      | PEsym s => PEsym <$> resolveLocal s
      | PEimpl c => pure (PEimpl c)
      | PEval (Vctype ty) => do pure (PEval (Vctype (← resolveCtype ty)))
      | PEval v => pure (PEval v)
      | PEconstrained xs => PEconstrained <$> xs.mapM fun (c, pe) => do pure (c, ← r pe)
      | PEundef loc ub => pure (PEundef (relocLoc ctx loc) ub)
      | PEerror str pe => PEerror str <$> r pe
      | PEctor c pes => do
        if (← get).next?.isSome then
          if let some n := ctorArity c then
            unless pes.length == n do
              resolutionError s!"wrong number of constructor arguments (expected {n}, got {pes.length})"
        PEctor c <$> pes.mapM r
      | PEcase pe alts => do pure (PEcase (← r pe) (← alts.mapM (relocArm ctx r)))
      | PEarray_shift pe1 ty pe2 => do pure (PEarray_shift (← r pe1) ty (← r pe2))
      -- Like PEstruct and PEunion (core_parser.mly:511–518, 539–546).
      | PEmember_shift pe s id => do pure (PEmember_shift (← r pe) (← resolveLocal s) id)
      | PEmemop op pes => PEmemop op <$> pes.mapM r
      | PEnot pe => PEnot <$> r pe
      | PEop op pe1 pe2 => do pure (PEop op (← r pe1) (← r pe2))
      | PEconv_int ity pe => PEconv_int ity <$> r pe
      | PEwrapI ity iop pe1 pe2 => do pure (PEwrapI ity iop (← r pe1) (← r pe2))
      | PEcatch_exceptional_condition ity iop pe1 pe2 => do
        pure (PEcatch_exceptional_condition ity iop (← r pe1) (← r pe2))
      | PEstruct s fields => do
        let tag ← resolveLocal s
        PEstruct tag <$> fields.mapM fun (id, pe) => do pure (id, ← r pe)
      | PEunion s id pe => do pure (PEunion (← resolveLocal s) id (← r pe))
      | PEcfunction pe => PEcfunction <$> r pe
      | PEmemberof s id pe => PEmemberof s id <$> r pe
      | PEcall nm pes => do pure (PEcall (← resolveName nm) (← pes.mapM r))
      | PElet pat pe1 pe2 => do
        let init ← r pe1
        let (pat', body) ← relocArm ctx r (pat, pe2)
        pure (PElet pat' init body)
      | PEif pe1 pe2 pe3 => do pure (PEif (← r pe1) (← r pe2) (← r pe3))
      | PEis_scalar pe => PEis_scalar <$> r pe
      | PEis_integer pe => PEis_integer <$> r pe
      | PEis_signed pe => PEis_signed <$> r pe
      | PEis_unsigned pe => PEis_unsigned <$> r pe
      | PEbmc_assume pe => PEbmc_assume <$> r pe
      | PEare_compatible pe1 pe2 => do pure (PEare_compatible (← r pe1) (← r pe2))
    return Pexpr (relocAnnots ctx annots) bty node

private def relocAct (ctx : RelocCtx) (act : Act) : RelocM Act := do
  let r := relocPE ctx
  match act with
  | Create a b pref => return Create (← r a) (← r b) pref
  | CreateReadOnly a b c pref => return CreateReadOnly (← r a) (← r b) (← r c) pref
  | Alloc0 a b pref => return Alloc0 (← r a) (← r b) pref
  | Kill k pe => return Kill k (← r pe)
  | Store0 f a b c mo => return Store0 f (← r a) (← r b) (← r c) mo
  | Load0 a b mo => return Load0 (← r a) (← r b) mo
  | SeqRMW f a b s c =>
    -- OCaml substitutes the update for the address in both forms
    -- (core_parser.mly:767–774). A standard library containing this
    -- action can execute on Lean where OCaml fails. Preserve the operands
    -- for dumps and inspection, but do not admit such a runtime.
    if (← get).globals?.isSome then
      resolutionError "unsupported seq_rmw or seq_rmw_with_forward in library source (OCaml discards the address, tray 35)"
    let ty ← r a
    let addr ← r b
    underScope do
      let id ← bindLocal s
      return SeqRMW f ty addr id (← r c)
  | RMW0 a b c d mo1 mo2 => return RMW0 (← r a) (← r b) (← r c) (← r d) mo1 mo2
  | Fence0 mo => return Fence0 mo
  | CompareExchangeStrong a b c d mo1 mo2 =>
    return CompareExchangeStrong (← r a) (← r b) (← r c) (← r d) mo1 mo2
  | CompareExchangeWeak a b c d mo1 mo2 =>
    return CompareExchangeWeak (← r a) (← r b) (← r c) (← r d) mo1 mo2
  | LinuxFence mo => return LinuxFence mo
  | LinuxLoad a b mo => return LinuxLoad (← r a) (← r b) mo
  | LinuxStore a b c mo => return LinuxStore (← r a) (← r b) (← r c) mo
  | LinuxRMW a b c mo => return LinuxRMW (← r a) (← r b) (← r c) mo

private def relocAction (ctx : RelocCtx) : generic_action Unit Unit sym → RelocM (generic_action Unit Unit sym)
  | Action loc a act => Action (relocLoc ctx loc) a <$> relocAct ctx act

/-- A let or sequence binds only in its continuation (core_parser.mly:
    664–670, 688–702). -/
private partial def relocE (ctx : RelocCtx) : Expr' → RelocM Expr'
  | Expr annots e_ => do
    let r := relocE ctx
    let rp := relocPE ctx
    let node ← match e_ with
      | Epure pe => Epure <$> rp pe
      | Ememop (PtrMemberShift s id) pes => do -- core_parser.mly:598–604
        pure (Ememop (PtrMemberShift (← resolveLocal s) id) (← pes.mapM rp))
      | Ememop op pes => Ememop op <$> pes.mapM rp
      | Eaction (Paction pol act) => do pure (Eaction (Paction pol (← relocAction ctx act)))
      | Ecase pe alts => do pure (Ecase (← rp pe) (← alts.mapM (relocArm ctx r)))
      | Elet pat pe e => do
        let init ← rp pe
        let (pat', body) ← relocArm ctx r (pat, e)
        pure (Elet pat' init body)
      | Eif pe e1 e2 => do pure (Eif (← rp pe) (← r e1) (← r e2))
      | Eccall a pe1 pe2 pes => do pure (Eccall a (← rp pe1) (← rp pe2) (← pes.mapM rp))
      | Eproc a nm pes => do pure (Eproc a (← resolveName nm) (← pes.mapM rp))
      | Eunseq es => Eunseq <$> es.mapM r
      | Ewseq pat e1 e2 => do
        let init ← r e1
        let (pat', body) ← relocArm ctx r (pat, e2)
        pure (Ewseq pat' init body)
      | Esseq pat e1 e2 => do
        let init ← r e1
        let (pat', body) ← relocArm ctx r (pat, e2)
        pure (Esseq pat' init body)
      | Ebound e => Ebound <$> r e
      | End es => End <$> es.mapM r
      | Esave (s, ty) params e => do
        noteLabel s
        let defaults ← params.mapM fun (p, (info, pe)) => do pure (p, (info, ← rp pe))
        pure (Esave (s, ty) defaults (← r e))
      | Erun a s pes => do
        noteLabel s
        Erun a s <$> pes.mapM rp
      | Epar es => Epar <$> es.mapM r
      | Ewait tid => pure (Ewait tid)
      | Eannot dyns e => Eannot dyns <$> r e
      | Eexcluded n act => Eexcluded n <$> relocAction ctx act
    return Expr (relocAnnots ctx annots) node

/-- Register formals right to left, so the first of duplicate formal
    names wins (core_parser.mly:909–914, 929–935, 944–950, foldrM). -/
private def relocParams (ps : List (sym × core_base_type)) : RelocM (List (sym × core_base_type)) := do
  let rev ← ps.reverse.mapM fun (s, ty) => do pure (← bindLocal s, ty)
  return rev.reverse

private def relocFunDecl (ctx : RelocCtx) : generic_fun_map_decl Unit Unit → RelocM (generic_fun_map_decl Unit Unit)
  | Fun bty params pe => underScope do
    return Fun bty (← relocParams params) (← relocPE ctx pe)
  | Proc loc me bty params e => underScope do
    return Proc (relocLoc ctx loc) me bty (← relocParams params) (← relocE ctx e)
  | ProcDecl loc bty tys => pure (ProcDecl (relocLoc ctx loc) bty tys)
  | BuiltinDecl loc bty tys => pure (BuiltinDecl (relocLoc ctx loc) bty tys)

private def relocImplDecl (ctx : RelocCtx) : generic_impl_decl Unit → RelocM (generic_impl_decl Unit)
  | Def bty pe => Def bty <$> relocPE ctx pe
  | IFun bty params pe => underScope do
    return IFun bty (← relocParams params) (← relocPE ctx pe)

private def relocGlob (ctx : RelocCtx) : generic_globs Unit Unit → RelocM (generic_globs Unit Unit)
  | GlobalDef tys e => GlobalDef tys <$> relocE ctx e
  | GlobalDecl tys => pure (GlobalDecl tys)

private def relocCoreFile (ctx : RelocCtx) (cf : CoreFile) : RelocM CoreFile := do
  let fd := fun (s, d) => do pure (s, ← relocFunDecl ctx d)
  let funs ← cf.funs.mapM fd
  let procs ← cf.procs.mapM fd
  let builtins ← cf.builtins.mapM fd
  let globs ← cf.globs.mapM fun (s, g) => do pure (s, ← relocGlob ctx g)
  -- Main.loadCoreImpl consumes only impls, independently of loadCoreStdlib.
  modify fun st => { st with next? := st.next?.map fun _ => 2^64 + 1 }
  let impls ← cf.impls.mapM fun (n, d) => do pure (n, ← relocImplDecl ctx d)
  return { cf with funs, procs, builtins, impls, globs
                   tagDefs := cf.tagDefs.map fun (s, (loc, td)) => (s, (relocLoc ctx loc, td)) }

/-- Relocate positions only. In particular the libc dump keeps its symbols. -/
def relocFile (ctx : RelocCtx) (cf : CoreFile) : CoreFile :=
  (relocCoreFile ctx cf).run' {}

/-- Newline table of `input` (byte offsets of every `\n`), and the resolver
    byte offset → (line, column) with the OCaml lexer's conventions:
    `Cerb_position.line` = `pos_lnum` (1-based, bumped at each newline —
    `Lexing.new_line`, core_lexer.mll) and `Cerb_position.column` =
    `1 + pos_cnum - pos_bol` (util/cerb_position.ml:23-25), both in
    BYTES. -/
def lineTable (input : String) : Array Nat :=
  let (_, tbl) := input.toUTF8.foldl (fun (acc : Nat × Array Nat) (b : UInt8) =>
    let (i, tbl) := acc
    (i + 1, if b == 10 then tbl.push i else tbl)) ((0 : Nat), (#[] : Array Nat))
  tbl

def resolveByte (tbl : Array Nat) (b : Nat) : Nat × Nat :=
  -- number of newlines strictly before b (binary search), and the bol
  let rec go (lo hi : Nat) (fuel : Nat) : Nat :=
    match fuel with
    | 0 => lo
    | fuel + 1 =>
      if lo < hi then
        let mid := (lo + hi) / 2
        if tbl[mid]! < b then go (mid + 1) hi fuel else go lo mid fuel
      else lo
  let n := go 0 tbl.size tbl.size
  let bol := if n == 0 then 0 else tbl[n - 1]! + 1
  (n + 1, 1 + b - bol)

private def libraryCtx (file input : String) : RelocCtx :=
  { lib := some (file, resolveByte (lineTable input)) }

/-- Stamp a parsed LIBRARY file without changing symbol identities: markers → (line, column) in `file`,
    remaining `unknown`s → the file-only region (see the section comment). -/
def stampLibraryFile (file : String) (input : String) (cf : CoreFile) : CoreFile :=
  relocFile (libraryCtx file input) cf

/-- Parse a NON-library Core file (the `--libc` dump, `--parse-core`, the
    unit tests): every parse-time position marker is erased to
    `Loc.unknown`, so these nodes print and classify exactly as before the
    Z-01 Pos row (`relocFile`'s `lib := none`). -/
def parseFile (input : String) : Except String CoreFile :=
  (parseRaw .dump input).map (relocFile { lib := none })

/-- Resolve local bindings and stamp runtime positions. The driver
    supplies all visible declarations before resolving any bodies. -/
private def parseRuntime (file input : String)
    (visible : CoreFile → Except String (Option (List sym))) : Except String CoreFile := do
  let raw ← parseRaw .library input
  let names ← visible raw
  let (cf, st) := (relocCoreFile (libraryCtx file input) raw).run
    { next? := some (2^64), globals? := names }
  if let some msg := st.error? then throw ("CoreParser: " ++ msg)
  return cf

/-- Parse a single library without an import environment. Unbound names
    remain interned. For execution use parseStdFile and parseImplFile. -/
def parseLibraryFile (file input : String) : Except String CoreFile :=
  parseRuntime file input fun _ => pure none

private def stdNames (cf : CoreFile) : List sym :=
  (cf.funs ++ cf.procs ++ cf.builtins).map Prod.fst

/-- StdMode starts without imports and registers all declarations before
    resolving references (core_parser_driver.ml:38–39, core_parser.mly:981–1049). -/
def parseStdFile (file input : String) : Except String CoreFile :=
  parseRuntime file input fun cf => do
    unless cf.impls.isEmpty && cf.globs.isEmpty && cf.tagDefs.isEmpty do
      throw "CoreParser: invalid declaration in the standard library"
    let names := stdNames cf
    unless names.eraseDups.length == names.length do
      throw "CoreParser: duplicate declaration in the standard library"
    return some names

/-- The implementation imports the std symbols and may declare additional
    aggregate names. Register them before reading any definitions, even
    though only the implementation map is returned to the driver
    (core_parser_driver.ml:41–56, core_parser.mly:881–917, 970–979). -/
def parseImplFile (std : CoreFile) (file input : String) : Except String CoreFile :=
  parseRuntime file input fun cf => do
    unless !cf.impls.isEmpty && cf.globs.isEmpty && (stdNames cf).isEmpty do
      throw "CoreParser: expected an implementation file"
    let names := stdNames std ++ cf.tagDefs.map Prod.fst
    unless names.eraseDups.length == names.length do
      throw "CoreParser: duplicate declaration in the implementation"
    return some names

/-- Parse a .core file and return a human-readable summary. -/
def parseFileSummary (input : String) : Except String String :=
  match parseFile input with
  | .ok cf =>
    let nFun := cf.funs.length
    let nProc := cf.procs.length
    let nImpl := cf.impls.length
    let nTag := cf.tagDefs.length
    let nGlob := cf.globs.length
    let nBuiltin := cf.builtins.length
    .ok s!"Core file: {nFun} fun, {nProc} proc, {nImpl} def/impl, {nTag} struct/union, {nGlob} glob, {nBuiltin} builtin"
  | .error e => .error e

/-! ## Symbol renaming (zero-discrepancy Z3, census row Z-28)

The `--libc` loader (Main.loadLibc) parses the oracle's libc Core text dump,
whose symbols are NAME-interned here (`mkSym`: digest "", number = the
name's hash), and stitches it to the metadata it elaborates from the same
12 libc TUs through the shared lem pipeline — symbols carrying the oracle's
own (digest, number) identity. Symbol IDENTITY IS BEHAVIOUR in libc mode:
`Core_linking.merge_globs` (core_linking.lem:252-273) orders the linked
globals by a topological sort whose tie-break is `Set_extra.choose` =
`Pset.min_elt` under `symbol_compare` (digest, then number;
symbol.lem:157-160), and `Driver.driver_globals` (driver.lem:1577-1584)
allocates them in that order — so the (digest, number) of every libc
global decides every later address. The dump's hash symbols sorted every
libc global before every program global and in hash order among
themselves (detective RC-2 / Z-28). The stitch therefore renames the dump
ONTO the metadata symbols, with this traversal.

Two namespaces, as in C: `RenameCtx.onSym` for ordinary identifiers
(objects, functions, binders, labels — every `PEsym`/`PEcall (Sym ·)`/
`Eproc`/`Esave`/`Erun`/pattern/parameter position and the `funs`/`globs`
keys) and `RenameCtx.onTag` for struct/union tags (`Struct`/`Union0` inside
ctypes, `PEmember_shift`/`PEstruct`/`PEunion`/`PEmemberof`,
`PtrMemberShift`, `OVstruct`/`OVunion`/`MVstruct`/`MVunion`, `tagDefs`
keys). A `struct stat` and a function `stat` coexist in libc, so ONE map
would conflate them. The traversal is the reloc pass's shape (above) with
every symbol position the exec cone and the linker READ mapped; both
functions are applied uniformly, so a local binder that happens to share a
global's name is renamed consistently with its uses (the same conflation
the hash interning already had).

KNOWN NON-RENAMED SET (Z3 pre-merge audit F2): struct/union tags inside
`core_base_type` — `OTy_struct`/`OTy_union` (Core.lean:64-66) reachable
from `CaseBase (_, bty)`, the `Fun`/`Proc`/`ProcDecl`/`BuiltinDecl` and
parameter btys, `GlobalDef (bty, _)`/`GlobalDecl`, `Vlist bty`, `Cnil bty`,
`Esave (s, bty)`, `Def`/`IFun` — stay name-interned (`resolveOTyTag`,
Z2-CP-13) while the same tag in ctype position becomes the metadata
symbol. Inert: no exec-cone or linker `.lem` reads them (`grep -n
'BTy_object\|BTy_loaded\|OTy_\|core_object_type'` over core_run,
core_eval, core_reduction, driver, core_run_aux, core_linking is empty;
core_aux.lem:58-60/98-146 only DERIVES `OTy_*` from ctypes/values, and Core
typing — their only consumer — is not run by Main.lean), and the audit's
`div` plant (a libc `Proc` whose return bty is `OTy_struct`) agrees on
both engines. -/

structure RenameCtx where
  onSym : sym → sym
  onTag : sym → sym

/-- Rename the struct/union tag symbols inside a ctype (public: the libc
    stitch compares ctypes in a tags-by-name frame with it). -/
def renameCtype (ctx : RenameCtx) (ty : ctype) : ctype :=
  mapCtypeTagsM (m := Id) ctx.onTag ty

private def renamePtrVal (ctx : RenameCtx) : CerbMem.PointerValue → CerbMem.PointerValue
  | .PV prov base => .PV prov (match base with
    | .PVnull ty => .PVnull (renameCtype ctx ty)
    | .PVfunction s => .PVfunction (ctx.onSym s)
    | .PVconcrete m a => .PVconcrete m a)

private partial def renameMemVal (ctx : RenameCtx) : CerbMem.MemValue → CerbMem.MemValue
  | .MVunspecified ty => .MVunspecified (renameCtype ctx ty)
  | .MVinteger ity iv => .MVinteger ity iv
  | .MVfloating fty fv => .MVfloating fty fv
  | .MVpointer ty pv => .MVpointer (renameCtype ctx ty) (renamePtrVal ctx pv)
  | .MVarray vs => .MVarray (vs.map (renameMemVal ctx))
  | .MVstruct tag ms =>
    .MVstruct (ctx.onTag tag) (ms.map fun (i, t, v) => (i, renameCtype ctx t, renameMemVal ctx v))
  | .MVunion tag i v => .MVunion (ctx.onTag tag) i (renameMemVal ctx v)

mutual
private partial def renameOV (ctx : RenameCtx) : object_value → object_value
  | OVinteger iv => OVinteger iv
  | OVfloating fv => OVfloating fv
  | OVpointer pv => OVpointer (renamePtrVal ctx pv)
  | OVarray lvs => OVarray (lvs.map (renameLV ctx))
  | OVstruct tag ms =>
    OVstruct (ctx.onTag tag) (ms.map fun (i, t, mv) => (i, renameCtype ctx t, renameMemVal ctx mv))
  | OVunion tag i mv => OVunion (ctx.onTag tag) i (renameMemVal ctx mv)
private partial def renameLV (ctx : RenameCtx) : loaded_value → loaded_value
  | LVspecified ov => LVspecified (renameOV ctx ov)
  | LVunspecified ty => LVunspecified (renameCtype ctx ty)
end

private partial def renameVal (ctx : RenameCtx) : value → value
  | Vobject ov => Vobject (renameOV ctx ov)
  | Vloaded lv => Vloaded (renameLV ctx lv)
  | Vunit => Vunit
  | Vtrue => Vtrue
  | Vfalse => Vfalse
  | Vctype ty => Vctype (renameCtype ctx ty)
  | Vlist bty vs => Vlist bty (vs.map (renameVal ctx))
  | Vtuple vs => Vtuple (vs.map (renameVal ctx))

private def renameName (ctx : RenameCtx) : generic_name sym → generic_name sym
  | Sym s => Sym (ctx.onSym s)
  | Impl c => Impl c

private def renameAnnots (ctx : RenameCtx) (annots : List annot) : List annot :=
  annots.map fun a => match a with
    | Atypedef s => Atypedef (ctx.onSym s)
    | Ainlined_label (loc, s, la) => Ainlined_label (loc, ctx.onSym s, la)
    | a => a

private def renamePrefix (ctx : RenameCtx) : prefix0 → prefix0
  | PrefSource loc syms => PrefSource loc (syms.map ctx.onSym)
  | p => p

private partial def renamePat (ctx : RenameCtx) : Pat → Pat
  | Pattern annots pat_ =>
    Pattern (renameAnnots ctx annots) (match pat_ with
      | CaseBase (so, bty) => CaseBase (so.map ctx.onSym, bty)
      | CaseCtor c pats => CaseCtor c (pats.map (renamePat ctx)))

private partial def renamePE (ctx : RenameCtx) : PE → PE
  | Pexpr annots bty pe_ =>
    let r := renamePE ctx
    Pexpr (renameAnnots ctx annots) bty (match pe_ with
      | PEsym s => PEsym (ctx.onSym s)
      | PEimpl c => PEimpl c
      | PEval v => PEval (renameVal ctx v)
      | PEconstrained xs => PEconstrained (xs.map fun (c, pe) => (c, r pe))
      | PEundef loc ub => PEundef loc ub
      | PEerror str pe => PEerror str (r pe)
      | PEctor c pes => PEctor c (pes.map r)
      | PEcase pe alts => PEcase (r pe) (alts.map fun (pat, pe) => (renamePat ctx pat, r pe))
      | PEarray_shift pe1 ty pe2 => PEarray_shift (r pe1) (renameCtype ctx ty) (r pe2)
      | PEmember_shift pe s id => PEmember_shift (r pe) (ctx.onTag s) id
      | PEmemop op pes => PEmemop op (pes.map r)
      | PEnot pe => PEnot (r pe)
      | PEop op pe1 pe2 => PEop op (r pe1) (r pe2)
      | PEconv_int ity pe => PEconv_int ity (r pe)
      | PEwrapI ity iop pe1 pe2 => PEwrapI ity iop (r pe1) (r pe2)
      | PEcatch_exceptional_condition ity iop pe1 pe2 =>
        PEcatch_exceptional_condition ity iop (r pe1) (r pe2)
      | PEstruct s fields => PEstruct (ctx.onTag s) (fields.map fun (id, pe) => (id, r pe))
      | PEunion s id pe => PEunion (ctx.onTag s) id (r pe)
      | PEcfunction pe => PEcfunction (r pe)
      | PEmemberof s id pe => PEmemberof (ctx.onTag s) id (r pe)
      | PEcall nm pes => PEcall (renameName ctx nm) (pes.map r)
      | PElet pat pe1 pe2 => PElet (renamePat ctx pat) (r pe1) (r pe2)
      | PEif pe1 pe2 pe3 => PEif (r pe1) (r pe2) (r pe3)
      | PEis_scalar pe => PEis_scalar (r pe)
      | PEis_integer pe => PEis_integer (r pe)
      | PEis_signed pe => PEis_signed (r pe)
      | PEis_unsigned pe => PEis_unsigned (r pe)
      | PEbmc_assume pe => PEbmc_assume (r pe)
      | PEare_compatible pe1 pe2 => PEare_compatible (r pe1) (r pe2))

private def renameAct (ctx : RenameCtx) (act : Act) : Act :=
  let r := renamePE ctx
  match act with
  | Create pe1 pe2 pref => Create (r pe1) (r pe2) (renamePrefix ctx pref)
  | CreateReadOnly pe1 pe2 pe3 pref => CreateReadOnly (r pe1) (r pe2) (r pe3) (renamePrefix ctx pref)
  | Alloc0 pe1 pe2 pref => Alloc0 (r pe1) (r pe2) (renamePrefix ctx pref)
  | Kill k pe => Kill (match k with
      | Dynamic0 => Dynamic0
      | Static0 ty => Static0 (renameCtype ctx ty)) (r pe)
  | Store0 b pe1 pe2 pe3 mo => Store0 b (r pe1) (r pe2) (r pe3) mo
  | Load0 pe1 pe2 mo => Load0 (r pe1) (r pe2) mo
  | SeqRMW b pe1 pe2 s pe3 => SeqRMW b (r pe1) (r pe2) (ctx.onSym s) (r pe3)
  | RMW0 pe1 pe2 pe3 pe4 mo1 mo2 => RMW0 (r pe1) (r pe2) (r pe3) (r pe4) mo1 mo2
  | Fence0 mo => Fence0 mo
  | CompareExchangeStrong pe1 pe2 pe3 pe4 mo1 mo2 =>
    CompareExchangeStrong (r pe1) (r pe2) (r pe3) (r pe4) mo1 mo2
  | CompareExchangeWeak pe1 pe2 pe3 pe4 mo1 mo2 =>
    CompareExchangeWeak (r pe1) (r pe2) (r pe3) (r pe4) mo1 mo2
  | LinuxFence mo => LinuxFence mo
  | LinuxLoad pe1 pe2 mo => LinuxLoad (r pe1) (r pe2) mo
  | LinuxStore pe1 pe2 pe3 mo => LinuxStore (r pe1) (r pe2) (r pe3) mo
  | LinuxRMW pe1 pe2 pe3 mo => LinuxRMW (r pe1) (r pe2) (r pe3) mo

private def renameAction (ctx : RenameCtx) : generic_action Unit Unit sym → generic_action Unit Unit sym
  | Action loc a act => Action loc a (renameAct ctx act)

private def renameMemop (ctx : RenameCtx) : generic_memop sym → generic_memop sym
  | PtrMemberShift s id => PtrMemberShift (ctx.onTag s) id
  | op => op

private partial def renameE (ctx : RenameCtx) : Expr' → Expr'
  | Expr annots e_ =>
    let r := renameE ctx
    let rp := renamePE ctx
    Expr (renameAnnots ctx annots) (match e_ with
      | Epure pe => Epure (rp pe)
      | Ememop op pes => Ememop (renameMemop ctx op) (pes.map rp)
      | Eaction (Paction pol act) => Eaction (Paction pol (renameAction ctx act))
      | Ecase pe alts => Ecase (rp pe) (alts.map fun (pat, e) => (renamePat ctx pat, r e))
      | Elet pat pe e => Elet (renamePat ctx pat) (rp pe) (r e)
      | Eif pe e1 e2 => Eif (rp pe) (r e1) (r e2)
      | Eccall a pe1 pe2 pes => Eccall a (rp pe1) (rp pe2) (pes.map rp)
      | Eproc a nm pes => Eproc a (renameName ctx nm) (pes.map rp)
      | Eunseq es => Eunseq (es.map r)
      | Ewseq pat e1 e2 => Ewseq (renamePat ctx pat) (r e1) (r e2)
      | Esseq pat e1 e2 => Esseq (renamePat ctx pat) (r e1) (r e2)
      | Ebound e => Ebound (r e)
      | End es => End (es.map r)
      | Esave (s, bty) params e =>
        Esave (ctx.onSym s, bty)
          (params.map fun (s', ((bty', tyinfo), pe)) =>
            (ctx.onSym s', ((bty', tyinfo.map fun (ty, pb) => (renameCtype ctx ty, pb)), rp pe)))
          (r e)
      | Erun a s pes => Erun a (ctx.onSym s) (pes.map rp)
      | Epar es => Epar (es.map r)
      | Ewait tid => Ewait tid
      | Eannot dyns e => Eannot dyns (r e)
      | Eexcluded n act => Eexcluded n (renameAction ctx act))

private def renameParams (ctx : RenameCtx) (ps : List (sym × core_base_type)) : List (sym × core_base_type) :=
  ps.map fun (s, bty) => (ctx.onSym s, bty)

private def renameFunDecl (ctx : RenameCtx) : generic_fun_map_decl Unit Unit → generic_fun_map_decl Unit Unit
  | Fun bty params pe => Fun bty (renameParams ctx params) (renamePE ctx pe)
  | Proc loc me bty params e => Proc loc me bty (renameParams ctx params) (renameE ctx e)
  | ProcDecl loc bty tys => ProcDecl loc bty tys
  | BuiltinDecl loc bty tys => BuiltinDecl loc bty tys

private def renameImplDecl (ctx : RenameCtx) : generic_impl_decl Unit → generic_impl_decl Unit
  | Def bty pe => Def bty (renamePE ctx pe)
  | IFun bty params pe => IFun bty (renameParams ctx params) (renamePE ctx pe)

private def renameGlob (ctx : RenameCtx) : generic_globs Unit Unit → generic_globs Unit Unit
  | GlobalDef (bty, ct) e => GlobalDef (bty, renameCtype ctx ct) (renameE ctx e)
  | GlobalDecl (bty, ct) => GlobalDecl (bty, renameCtype ctx ct)

private def renameMember (ctx : RenameCtx) :
    identifier × (attributes × Option alignment × qualifiers × ctype) →
    identifier × (attributes × Option alignment × qualifiers × ctype)
  | (i, (attrs, al, qs, ty)) =>
    let al' := match al with
      | some (AlignType t) => some (AlignType (renameCtype ctx t))
      | x => x
    (i, (attrs, al', qs, renameCtype ctx ty))

/-- Rename the tag symbols inside a tag definition (member ctypes,
    alignment types, the flexible array member's type). -/
def renameTagDef (ctx : RenameCtx) : tag_definition → tag_definition
  | StructDef membrs flexOpt =>
    StructDef (membrs.map (renameMember ctx)) (match flexOpt with
      | some (FlexibleArrayMember a i q t) => some (FlexibleArrayMember a i q (renameCtype ctx t))
      | none => none)
  | UnionDef membrs => UnionDef (membrs.map (renameMember ctx))

/-- Rename every symbol occurrence of a parsed Core file — declaration keys
    included — through the two namespace maps of `ctx` (see the section
    comment). -/
def renameFile (ctx : RenameCtx) (cf : CoreFile) : CoreFile :=
  let fd := fun (p : sym × generic_fun_map_decl Unit Unit) => (ctx.onSym p.1, renameFunDecl ctx p.2)
  { funs := cf.funs.map fd
    procs := cf.procs.map fd
    builtins := cf.builtins.map fd
    impls := cf.impls.map fun (n, d) => (n, renameImplDecl ctx d)
    tagDefs := cf.tagDefs.map fun (s, (loc, td)) => (ctx.onTag s, (loc, renameTagDef ctx td))
    globs := cf.globs.map fun (s, g) => (ctx.onSym s, renameGlob ctx g)
    ailnames := cf.ailnames.map fun (n, s) => (n, ctx.onSym s) }

end CoreParser
