# Skills partagés

Codex découvre les entrées dans `.agents/skills/`. Claude Code découvre les entrées dans `.claude/skills/`. Les descriptions orientent le choix du skill selon la tâche.

| Sous-module | Source | Révision | Licence |
| --- | --- | --- | --- |
| `.ai-tools/gamedev-skills/upstream` | [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/c6ca6c41c839b68319ffc08430b99ab768debc32) | `c6ca6c41c839b68319ffc08430b99ab768debc32` | Apache-2.0 |
| `.ai-tools/upstream/3dviz-pro-max` | [viettranx/3dviz-pro-max](https://github.com/viettranx/3dviz-pro-max/tree/d077e0e68915c25be8e71d74684d3144fd1c2aca) | `d077e0e68915c25be8e71d74684d3144fd1c2aca` | MIT |

Depuis un clone du dépôt, initialiser les deux catalogues pour accéder aux guides complets et à leurs ressources.

```sh
git submodule update --init .ai-tools/gamedev-skills/upstream .ai-tools/upstream/3dviz-pro-max
```

Le routeur GameDev permet de repérer les guides `skills/godot/` et les disciplines pertinentes. La [provenance d’Obscura](obscura/source.json) est fournie avec la licence dans chaque dossier du skill. Les guides CodeGraph, Obscura, Sand3D, SpriteCast et Spec Kit décrivent leurs prérequis locaux.
