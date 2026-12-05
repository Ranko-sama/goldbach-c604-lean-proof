import Lean.CoreM
import Lean.Replay

open Lean

namespace AuditC604LeafClosure

abbrev Constants := Std.HashMap Name ConstantInfo

def groupedRefs (ci : ConstantInfo) : NameSet :=
  let refs := ci.getUsedConstantsAsSet
  match ci with
  | .inductInfo i => refs ++ NameSet.ofList i.all
  | .ctorInfo i => refs.insert i.induct
  | .recInfo i => refs ++ NameSet.ofList i.all
  | _ => refs

partial def visit (decls : Constants) (n : Name) : StateM NameSet Unit := do
  if (← get).contains n then return
  let some ci := decls[n]? | return
  modify (·.insert n)
  for dep in groupedRefs ci do visit decls dep

unsafe def artifact (name : Name) : IO ModuleData := do
  let path ← findOLean name
  let mut files := #[path]
  for level in [OLeanLevel.server, OLeanLevel.private] do
    let part := level.adjustFileName path
    if ← part.pathExists then files := files.push part
  let parts ← readModuleDataParts files
  let some (data, _) := parts.back? | throw (IO.userError "missing final artifact data")
  return data

def kind : ConstantInfo → String
  | .thmInfo _ => "theorem"
  | .defnInfo _ => "definition"
  | .inductInfo _ => "inductive"
  | .axiomInfo _ => "axiom"
  | .opaqueInfo _ => "opaque"
  | .ctorInfo _ => "constructor"
  | .recInfo _ => "recursor"
  | .quotInfo _ => "quotient"

def addKind (counts : Std.HashMap String Nat) (ci : ConstantInfo) : Std.HashMap String Nat :=
  let label := kind ci
  counts.insert label (counts[label]?.getD 0 + 1)

unsafe def check (module goal : Name) (outPath : System.FilePath) : IO Unit := do
  let started ← IO.monoMsNow
  let data ← artifact module
  let mut decls : Constants := {}
  for n in data.constNames, ci in data.constants do
    decls := decls.insert n ci
  unless decls.contains goal do throw (IO.userError "target theorem missing in its own compiled module")
  let live := ((visit decls goal).run {}).2
  let mut total : Std.HashMap String Nat := {}
  let mut kept : Std.HashMap String Nat := {}
  let mut table := "kept\tkind\tname\n"
  for n in data.constNames, ci in data.constants do
    total := addKind total ci
    let yes := live.contains n
    if yes then kept := addKind kept ci
    table := table ++ s!"{if yes then 1 else 0}\t{kind ci}\t{n}\n"
  IO.FS.writeFile outPath table
  let done ← IO.monoMsNow
  let liveCount := kept.toList.foldl (fun sum entry => sum + entry.2) 0
  IO.println s!"declarations={decls.size} reachable={liveCount} seconds={(done-started)/1000}"
  for label in #["theorem","definition","inductive","axiom","opaque","constructor","recursor","quotient"] do
    IO.println s!"{label} reachable={kept[label]?.getD 0} total={total[label]?.getD 0}"

end AuditC604LeafClosure



open Lean AuditC604LeafClosure

namespace ReplayC604ByPhase

def record (path : System.FilePath) (event : String) : IO Unit :=
  IO.FS.withFile path .append fun f => do
    f.putStrLn event
    f.flush

unsafe def moduleParts (name : Name) : IO (ModuleData × ModuleData) := do
  let path ← findOLean name
  let mut files := #[path]
  for level in [OLeanLevel.server, OLeanLevel.private] do
    let part := level.adjustFileName path
    if ← part.pathExists then files := files.push part
  let parts ← readModuleDataParts files
  let some (pub, _) := parts[0]? | throw (IO.userError "missing public artifact part")
  let some (priv, _) := parts.back? | throw (IO.userError "missing final artifact part")
  return (pub, priv)

structure AxiomCheck where
  seen : NameSet := {}
  axioms : Array Name := #[]
  missing : Array Name := #[]

partial def checkAxioms (find : Name → Option ConstantInfo) (name : Name) : StateM AxiomCheck Unit := do
  if (← get).seen.contains name then return
  modify fun s => {s with seen := s.seen.insert name}
  match find name with
  | none => modify fun s => {s with missing := s.missing.push name}
  | some ci =>
    if ci matches .axiomInfo _ then modify fun s => {s with axioms := s.axioms.push name}
    for n in ci.getUsedConstantsAsSet do checkAxioms find n

def allowedAxioms : List Name := [``propext, ``Classical.choice, ``Quot.sound]

def phases (goal : Name) : Array (String × Array String) := #[
  ("root_witnesses", #["GoldbachC604.CompactWindow.Mixture.Primary13.DirectRice.Corpus.Full245.checkedWitness"]),
  ("spectrum", #["GoldbachC604.CompactWindow.Mixture.Primary13.Replay.Direct245.chunksRows",
     "GoldbachC604.CompactWindow.Mixture.Primary13.Replay.Direct245.roundedExact"]),
  ("continuous_windows", #["GoldbachC604.CompactWindow.Mixture.Primary13.Direct245Check.windows"]),
  ("moments", #["GoldbachC604.CompactWindow.Mixture.Uniform245.raw245Actual"]),
  ("frozen_statement", #[goal.toString])]

unsafe def run (module goal frozenModule frozenName : Name) (path : System.FilePath) : IO Unit := do
  let started ← IO.monoMsNow
  let (pub, priv) ← moduleParts module
  let frozen ← artifact frozenModule
  let mut expected : Option Expr := none
  for n in frozen.constNames, ci in frozen.constants do
    if n == frozenName then expected := ci.value?
  let some statement := expected | throw (IO.userError "missing frozen statement")
  let (_, state) ← importModulesCore pub.imports |>.run
  let base ← finalizeImport state pub.imports {} 0 false false (isModule := true)
  unless (base.find? goal).isNone do throw (IO.userError "target exists in dependency environment")
  let mut decls : Constants := {}
  for n in priv.constNames, ci in priv.constants do decls := decls.insert n ci
  let full := ((visit decls goal).run {}).2
  let mut seen : NameSet := {}
  let mut checkedEnv := base.toKernelEnv
  record path s!"import_ms={(← IO.monoMsNow)-started} declarations={decls.size}"
  for (label, names) in phases goal do
    let mut needed : NameSet := {}
    for raw in names do
      let n := raw.toName
      unless full.contains n do throw (IO.userError s!"phase {label} has no target declaration {n}")
      needed := ((visit decls n).run needed).2
    let mut stage : Constants := {}
    for n in needed do
      if !seen.contains n then stage := stage.insert n decls[n]!
    let phaseStarted ← IO.monoMsNow
    record path s!"stage={label} state=started count={stage.size}"
    checkedEnv ← checkedEnv.replay stage
    seen := seen ++ needed
    record path s!"stage={label} state=checked count={stage.size} ms={(← IO.monoMsNow)-phaseStarted}"
  let find (n : Name) : Option ConstantInfo := do
    let ci ← checkedEnv.find? n
    if ci.isUnsafe || ci.isPartial then none else some ci
  let some (.thmInfo proof) := find goal | throw (IO.userError "checked proof not found")
  let ax := ((checkAxioms find goal).run {}).2
  unless ax.missing.isEmpty && ax.axioms.all allowedAxioms.contains do
    throw (IO.userError s!"unexpected missing declarations {ax.missing.toList} or axioms {ax.axioms.toList}")
  let frozenDecl := Declaration.thmDecl {
    name := `ReplayC604ByPhase.FrozenChecked
    levelParams := proof.levelParams
    type := statement
    value := mkConst goal (proof.levelParams.map mkLevelParam) }
  match checkedEnv.addDeclCore 0 0 frozenDecl (cancelTk? := none) with
  | .error e => throw (IO.userError (← (e.toMessageData {}).toString))
  | .ok _ => record path s!"proof=checked axioms={ax.axioms.toList} total_ms={(← IO.monoMsNow)-started}"

end ReplayC604ByPhase

unsafe def main (args : List String) : IO UInt32 := do
  let [module, goal, frozenModule, frozenName, report] := args
    | throw (IO.userError "expected module, theorem, frozen module and definition, report")
  ReplayC604ByPhase.run module.toName goal.toName frozenModule.toName frozenName.toName (System.FilePath.mk report)
  return 0