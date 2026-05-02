# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project purpose

Solve Sudoku puzzles **purely through Lean 4's typeclass inference** — no tactics, no `decide`, no runtime search. Instance resolution itself is the solver. This is a deliberately offbeat experiment to probe what TC elaboration can do, not a practical tool.

Currently scoped to **4×4 Sudoku**. 9×9 is likely intractable under Lean's synthesis budget and should not be attempted without a redesign.

## Commands

- `lake build` — compile the library and executable
- `lake exe leantcsudoku` — run the demo, which prints the solution to puzzle 1
- Single-file checking: `lake env lean LeanTcSudoku/Basic.lean`

Toolchain is pinned in `lean-toolchain` (Lean 4.12.0). No Mathlib dependency; stdlib only.

## Architecture

The solver lives entirely in `LeanTcSudoku/Basic.lean`. Understanding it requires holding the whole pipeline in mind:

1. **`D`** — the digit type (`d1..d4`). Type-level; TC search unifies on it.
2. **`Ne4 a b`** — 12 concrete instances, one per ordered distinct pair. Absent pairs (e.g. `Ne4 .d1 .d1`) are unsolvable, which is how constraint violations manifest.
3. **`AllDiff4 a b c d`** — one generic instance requiring all six `Ne4` pairs.
4. **`ChooseD d`** with `outParam` — four instances, one per digit. This is the **search primitive**: asking for `ChooseD ?d` makes the elaborator pick a digit and backtrack on downstream failure.
5. **`Cell n i j d`** — puzzle cell. Givens are high-priority instances; missing cells fall through to a low-priority `freeCell` that pulls in a `ChooseD`, converting the cell into a search variable.
6. **`Solved n`** — the output class. Its single instance (`solveInstance`) demands all 16 cells plus 12 `AllDiff4` constraints. TC search fills the grid and verifies it as a single resolution problem.

**Critical design note: instance-argument order matters.** Lean resolves `[...]` arguments left-to-right. `solveInstance` interleaves `Cell` fills with the `AllDiff4` checks that become resolvable at that point (row, then partial boxes, etc.) so bad partial assignments fail fast. Reordering these arguments into a simple "fill all, check all" layout will silently explode the search. Preserve the interleaving when editing.

## Adding a puzzle

Add `Cell n i j d` instances for each given in puzzle `n`, then ask for `solutionOf n`. No other wiring — the generic `solveInstance` handles any `n`.

## Working on this repo

- TC search budget is tuned via `set_option synthInstance.maxHeartbeats` / `maxHeartbeats` in `Basic.lean`. If adding harder puzzles causes "maxHeartbeats exceeded," raise these — but first check whether constraint ordering can be improved instead, since better pruning beats more fuel.
- Avoid introducing `Mathlib` or tactics — the whole point is to keep the solver inside TC resolution.
- If scaling up (e.g. 9×9 digits), the `Ne4` instance list, `AllDiff` arity, and per-cell fan-out all grow; don't just expand `D` and hope.
