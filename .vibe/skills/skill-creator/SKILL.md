---
name: skill-creator
description: Guide for creating effective Vibe skills. Use when the user wants to create, update, or delete a skill that extends the agent's capabilities with specialized knowledge, workflows, or tool integrations.
user-invocable: true
---

# Skill Creator

This skill provides guidance for creating effective Vibe skills.

## About Skills

Skills are modular, self-contained packages that extend the agent's capabilities by providing specialized knowledge, workflows, and tools. Think of them as "onboarding guides" for specific domains or tasks — they transform the agent from a general-purpose agent into a specialized agent equipped with procedural knowledge that no model can fully possess.

### What Skills Provide

1. Specialized workflows — multi-step procedures for specific domains
2. Tool integrations — instructions for working with specific file formats or APIs
3. Domain expertise — company-specific knowledge, schemas, business logic
4. Bundled resources — scripts, references, and assets for complex and repetitive tasks

## Core Principles

### Concise is Key

The context window is a public good. Skills share the context window with everything else the agent needs: system prompt, conversation history, other skills' metadata, and the actual user request.

**Default assumption: the agent is already very smart.** Only add context the agent doesn't already have. Challenge each piece of information: "Does the agent really need this explanation?"

Prefer concise examples over verbose explanations.

### Set Appropriate Degrees of Freedom

Match the level of specificity to the task's fragility and variability:

- **High freedom (text-based instructions)**: when multiple approaches are valid, decisions depend on context, or heuristics guide the approach.
- **Medium freedom (pseudocode or scripts with parameters)**: when a preferred pattern exists, some variation is acceptable, or configuration affects behavior.
- **Low freedom (specific scripts, few parameters)**: when operations are fragile and error-prone, consistency is critical, or a specific sequence must be followed.

### Anatomy of a Skill

Every skill is a directory containing a `SKILL.md` file plus optional bundled resources:

```
skill-name/
├── SKILL.md (required)
│   ├── YAML frontmatter (required): name, description
│   └── Markdown instructions (required)
└── Bundled resources (optional)
    ├── scripts/          — executable code
    ├── references/       — documentation loaded into context as needed
    └── assets/           — files used in output (templates, icons, etc.)
```

#### SKILL.md frontmatter

- `name` (required): lowercase letters, numbers, hyphens only; must match the directory name.
- `description` (required): 1–1024 chars. Say *when* to load the skill — this is the only text the model sees before selecting it. Include all "when to use" information here, not in the body.
- `user-invocable` (optional, default `true`): when `false`, the skill is model-only — hidden from the `/` menu.
- `allowed-tools` (optional, experimental): space-delimited list of pre-approved tools.

Do not invent frontmatter keys; unknown fields are ignored.

#### Bundled resources

- **scripts/**: deterministic, repeatedly-rewritten code. Must output LLM-friendly stdout; suppress tracebacks; paginate/truncate output.
- **references/**: documentation loaded on demand. Keep SKILL.md lean; move detailed reference material here and link to it from SKILL.md. Keep references one level deep from SKILL.md.
- **assets/**: files used in the output the agent produces (templates, boilerplate, fonts).

Do not include README.md, INSTALLATION_GUIDE.md, CHANGELOG.md, or similar auxiliary files — a skill should only contain what the agent needs to do the job.

### Progressive Disclosure

Skills load in three levels: metadata (name + description, always visible), SKILL.md body (when the skill triggers), and bundled resources (on demand). Keep the SKILL.md body under ~500 lines; split variant-specific detail into references files.

## Skill Creation Process

1. **Understand the skill with concrete examples.** What should trigger it? What would a user say? Avoid interrogation loops — propose a concrete list of features/examples and ask the user to refine.
2. **Plan reusable contents.** For each example, identify scripts, references, and assets that would help.
3. **Choose the scope.** Project scope: `.vibe/skills/<name>/` (requires a trusted folder). User global: `~/.vibe/skills/<name>/`. Ask the user when not obvious.
4. **Write the skill.** Create `<skills-dir>/<name>/SKILL.md` with valid frontmatter and the instructions in the body. Add support files under the same directory only when useful, referenced by relative path.
5. **Verify.** Use the skill on a real task, notice struggles, and iterate.

### Naming

- Lowercase letters, digits, and hyphens only; under 64 characters.
- Prefer short, verb-led phrases that describe the action.
- Namespace by tool when it improves triggering (e.g. `gh-address-comments`).
- Name the directory exactly after the skill name.

### Writing Guidelines

- Use imperative/infinitive form in the body.
- Put all triggering context in `description`, not in a "When to Use" body section.
- Test bundled scripts by actually running them before finishing.

## Applying Changes

Writing under a skills directory goes through normal file-write permissions. A running session picks up new or edited skills on its own; if it does not, run `/reload`.
