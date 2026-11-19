# Next steps

Where each line of work left off. Work items live in GitHub issues; this file points at them.
Maintained by /checkpoint: one thread per branch, pruned when the branch merges.

## At a glance

- main — #1 — next: timed run-through with `make present`
- This run: rewrote all speaker notes (spoken lines plus coloured stage directions), host-intro opener on slide 1, pushed the deck to the public site

## main

- **Last touched**: 2026-11-19 01:27 (Srirams-MacBook-Pro:~/personal/talks)
- **Ticket**: #1 (pre-talk prep for code-got-cheap); upstream slyds asks: panyam/slyds#120 (strip notes), panyam/slyds#5 (steps)
- **Why**: get the Code Got Cheap webinar deck ready to present and keep the public site current.
- **Where it stopped**: numbers, stories (slides 8–10), title and section slides, "Where I land" statements and speaker notes are done and published. A host introduces me, so slide 1 notes open with thanks and the talk's topics, then hand off to slide 2 ("A brief history of developer anxiety"). The site publishes without speaker notes, on purpose.
- **Next action**: time a run-through with `make present`. `slyds check` estimates ~30 min, but #1 budgets ~40 plus Q&A. The estimate tracks note word count, so trust the stopwatch.
- **Open questions**: name the AI agent on slide 34? Set the real date and event in talk.yaml. Bundle a local xkcd image for slide 15? When slyds#120 lands, swap the notes-stripping in scripts/build-site.py for the built-in flag.
