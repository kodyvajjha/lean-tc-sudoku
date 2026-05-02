import LeanTcSudoku

open LeanTcSudoku
-- TC search may need more fuel than the default budget to backtrack.
set_option synthInstance.maxHeartbeats 400000
set_option maxHeartbeats 1000000

def main : IO Unit := do
  IO.println "Puzzle 1 solution (found by typeclass resolution):"
  IO.println (toString (solutionOf 1))
