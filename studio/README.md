# Studio

Games meant to ship. Each is a self-contained Godot 4.7 project following the `studio` skill's intent:
traceable assets (`assets/` + `asset_manifest.json`), `ART_STYLE.md`, feature folders for scenes
and scripts, and explicit approval before generated art is used.

Start one with:

```
py tools/new_project.py <kebab-name> --title "Display Name" --kind studio-2d   # or studio-3d
```

A lab that grows into a real game can move here: `git mv labs/<name> studio/<name>`, then bring
it up to the studio intent and update `.vscode/launch.json` and the README tables.

Empty for now; everything so far is an experiment in `labs/`.
