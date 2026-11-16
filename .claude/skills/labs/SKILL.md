---
name: labs
description: The intent behind labs - free-form experiments in the repo's labs/ folder for playing with the medium (a mechanic, a feel, a shader, a pipeline, a quick demo). Use for any "let's try / prototype / experiment with / make a quick demo of" request and when working on any project in labs/. Technical standards live in the 2D and 3D skills.
---

# Labs

Labs are where we play with the medium. Each lab is a small, self-contained project in
`labs/<name>/` that asks one question ("what does a grappling hook feel like?", "can a 2D rig
walk as well as a 3D one?") and answers it by being playable. Any subject, tone or genre is fair
game. Curiosity, speed and fun matter; polish and scope don't.

The spirit of it:
- **One question per lab.** Get the smallest playable version on screen first, then grow it.
- **Leave knobs to play with**, and point out the interesting ones.
- **Write down what was learned**, in the lab's `CLAUDE.md` or in the skill it changes.
- **Not templates.** Existing labs are records of past experiments; start each new one from its
  own question.
- **Family mode** is an option, not the default: when a lab is made with my son, keep it short,
  cheerful and never stuck, and explain the ideas in words a kid can follow.

Start one with `py tools/new_project.py <name> --title "<Name>" --kind lab-2d` (or `lab-3d`).
A lab that grows into a real game moves to `studio/`.

How to build it is in `2D` or `3D`.
