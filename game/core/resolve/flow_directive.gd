extends RefCounted
## What the command router must do after a command handler applied its effects.

## The current step keeps waiting for more input.
const STAY := 0
## The current step is complete: emit `done` and advance.
const FINISH_STEP := 1
## Re-enter the current step's handler (multi-stage steps such as REVEAL).
const CONTINUE_STEP := 2
## All plans are in: reveal them and start resolving the round.
const START_RESOLVE := 3
