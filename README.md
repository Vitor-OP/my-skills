# skills

Personal agent skills for Mistral Vibe (and other agent CLIs that read
`~/.agents/skills/`).

- `vibe/` — Vibe skills, symlinked to `~/.vibe/skills/`
- `agents/` — shared agent skills, symlinked to `~/.agents/skills/`

## Restore on a new device

```bash
git clone https://github.com/Vitor-OP/skills ~/skills
ln -s ~/skills/vibe ~/.vibe/skills
ln -s ~/skills/agents ~/.agents/skills
```

## Layout

Each skill is a directory with a `SKILL.md` (YAML frontmatter + Markdown
instructions), possibly with support files. See Vibe's skill-creator docs for
the format.
Upstream: https://github.com/RinDig/icm-architect @ 8bc2f5610d3843b3ffa31a142effe6b6337fef3c
