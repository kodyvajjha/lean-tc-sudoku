/-
  LeanTcSudoku.Basic
  ------------------
  Solving 4×4 Sudoku puzzles *purely* through Lean's typeclass inference.

  The idea: model the puzzle and its constraints as a `class`, then let Lean's
  instance resolution engine perform the search. Typeclass resolution in Lean 4
  is effectively a Prolog-like backtracking search, so if we expose "choose a
  digit" as a typeclass with one instance per digit, the elaborator will try
  each and backtrack when downstream constraints fail.
-/

namespace LeanTcSudoku

/-- Type-level digits 1..4 for a 4×4 Sudoku. -/
inductive D where
  | d1 | d2 | d3 | d4
  deriving DecidableEq, Repr

instance : ToString D where
  toString
    | .d1 => "1"
    | .d2 => "2"
    | .d3 => "3"
    | .d4 => "4"

/-! ## Distinctness constraints -/

/-- `Ne4 a b`: digits `a` and `b` are distinct. An unsolvable subgoal if equal. -/
class Ne4 (a b : D) : Prop

-- One instance per ordered distinct pair — 12 in total.
instance : Ne4 .d1 .d2 := ⟨⟩
instance : Ne4 .d1 .d3 := ⟨⟩
instance : Ne4 .d1 .d4 := ⟨⟩
instance : Ne4 .d2 .d1 := ⟨⟩
instance : Ne4 .d2 .d3 := ⟨⟩
instance : Ne4 .d2 .d4 := ⟨⟩
instance : Ne4 .d3 .d1 := ⟨⟩
instance : Ne4 .d3 .d2 := ⟨⟩
instance : Ne4 .d3 .d4 := ⟨⟩
instance : Ne4 .d4 .d1 := ⟨⟩
instance : Ne4 .d4 .d2 := ⟨⟩
instance : Ne4 .d4 .d3 := ⟨⟩

/-- All four digits pairwise distinct. -/
class AllDiff4 (a b c d : D) : Prop

instance [Ne4 a b] [Ne4 a c] [Ne4 a d]
         [Ne4 b c] [Ne4 b d] [Ne4 c d] :
    AllDiff4 a b c d := ⟨⟩

/-! ## The search driver

`ChooseD` has four instances. When TC search is asked for `ChooseD ?d` with `?d`
a metavariable, it tries each in turn. Combined with downstream constraints
(e.g. `AllDiff4`) this gives us generate-and-test search with backtracking.
-/

class ChooseD (d : outParam D) : Prop

instance : ChooseD .d1 := ⟨⟩
instance : ChooseD .d2 := ⟨⟩
instance : ChooseD .d3 := ⟨⟩
instance : ChooseD .d4 := ⟨⟩

/-! ## The puzzle

A puzzle is specified by a family of `Cell n i j d` instances: one per given
cell. A low-priority fallback resolves any missing cell via `ChooseD`, turning
it into a variable to be determined by search.
-/

/-- Cell `(i, j)` of puzzle `n` holds digit `d`. -/
class Cell (n i j : Nat) (d : outParam D) : Prop

/-- Any unspecified cell becomes a search variable. -/
instance (priority := low) freeCell
    {n i j : Nat} {d : D} [ChooseD d] : Cell n i j d := ⟨⟩

/-! ## Example puzzle

Puzzle 1 (dots are blanks):
```
2 3 1 4
4 1 2 .
. . . .
. . . .
```
-/
instance : Cell 1 1 1 .d2 := ⟨⟩
instance : Cell 1 1 2 .d3 := ⟨⟩
instance : Cell 1 1 3 .d1 := ⟨⟩
instance : Cell 1 1 4 .d4 := ⟨⟩
instance : Cell 1 2 1 .d4 := ⟨⟩
instance : Cell 1 2 2 .d1 := ⟨⟩
instance : Cell 1 2 3 .d2 := ⟨⟩

/-! ## The solution

A `Solved n` witnesses a fully-filled 4×4 grid that satisfies all row, column,
and 2×2 box constraints — and matches puzzle `n`'s givens.

The *entire* search happens inside instance synthesis for this class.
-/

/-- A filled 4×4 Sudoku grid. -/
structure Grid where
  a00 : D
  a01 : D
  a02 : D
  a03 : D
  a10 : D
  a11 : D
  a12 : D
  a13 : D
  a20 : D
  a21 : D
  a22 : D
  a23 : D
  a30 : D
  a31 : D
  a32 : D
  a33 : D
  deriving Repr

instance : ToString Grid where
  toString g :=
    s!"{g.a00} {g.a01} {g.a02} {g.a03}\n" ++
    s!"{g.a10} {g.a11} {g.a12} {g.a13}\n" ++
    s!"{g.a20} {g.a21} {g.a22} {g.a23}\n" ++
    s!"{g.a30} {g.a31} {g.a32} {g.a33}"

class Solved (n : Nat) where
  grid : Grid

/-
  Instance arguments are resolved left-to-right. We interleave constraints
  with cell resolution so that a bad partial assignment is rejected as soon
  as it's detectable, rather than only after all 16 cells are chosen. This
  prunes the search dramatically.
-/
instance solveInstance
    {n : Nat}
    {a00 a01 a02 a03 a10 a11 a12 a13 a20 a21 a22 a23 a30 a31 a32 a33 : D}
    -- Row 1: fill, then enforce distinctness within the row.
    [Cell n 1 1 a00] [Cell n 1 2 a01] [Cell n 1 3 a02] [Cell n 1 4 a03]
    [AllDiff4 a00 a01 a02 a03]
    -- Row 2: fill, row constraint, plus both top boxes (now resolvable).
    [Cell n 2 1 a10] [Cell n 2 2 a11] [Cell n 2 3 a12] [Cell n 2 4 a13]
    [AllDiff4 a10 a11 a12 a13]
    [AllDiff4 a00 a01 a10 a11]   -- top-left box
    [AllDiff4 a02 a03 a12 a13]   -- top-right box
    -- Row 3: fill and row constraint.
    [Cell n 3 1 a20] [Cell n 3 2 a21] [Cell n 3 3 a22] [Cell n 3 4 a23]
    [AllDiff4 a20 a21 a22 a23]
    -- Row 4: fill, row constraint, bottom boxes.
    [Cell n 4 1 a30] [Cell n 4 2 a31] [Cell n 4 3 a32] [Cell n 4 4 a33]
    [AllDiff4 a30 a31 a32 a33]
    [AllDiff4 a20 a21 a30 a31]   -- bottom-left box
    [AllDiff4 a22 a23 a32 a33]   -- bottom-right box
    -- All cells resolved: enforce column constraints.
    [AllDiff4 a00 a10 a20 a30]
    [AllDiff4 a01 a11 a21 a31]
    [AllDiff4 a02 a12 a22 a32]
    [AllDiff4 a03 a13 a23 a33] :
    Solved n where
  grid :=
    { a00 := a00, a01 := a01, a02 := a02, a03 := a03
    , a10 := a10, a11 := a11, a12 := a12, a13 := a13
    , a20 := a20, a21 := a21, a22 := a22, a23 := a23
    , a30 := a30, a31 := a31, a32 := a32, a33 := a33 }

/-- Convenience accessor: the solution grid for puzzle `n`. -/
def solutionOf (n : Nat) [s : Solved n] : Grid := s.grid


end LeanTcSudoku
