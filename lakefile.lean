import Lake
open Lake DSL

package «lean-tc-sudoku» where

lean_lib «LeanTcSudoku» where

@[default_target]
lean_exe «leantcsudoku» where
  root := `Main
