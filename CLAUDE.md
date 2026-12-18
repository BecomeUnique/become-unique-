# CLAUDE.md

For any game-development task, load the `router` skill first and follow the skill it points to.

## Installed skills

`.claude/skills/` contains the 82 game-development skills plus the `router` from
[gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills)
(commit `47ad654`, Apache-2.0: see `.claude/skills/LICENSE.awesome-gamedev-agent-skills`
and `.claude/skills/NOTICE.awesome-gamedev-agent-skills`).

To update them, clone the repository again and re-copy every folder that contains a
`SKILL.md`, plus `router/`, into `.claude/skills/`.
