---
name: imagegen
description: Generate and edit raster images with AI.
disable-model-invocation: true
argument-hint: "[image to generate or edit]"
---

# Image generation

Run a **render loop** for each requested image: brief → render → inspect → deliver. All generative work, including edits and background extraction, goes through [the helper](scripts/imagegen.mjs).

## 1. Brief

Write one self-contained **brief** per image or variant. Keep a detailed user prompt as written; extend a sparse one only with framing or intended use the context supports. Ask only for inputs or facts that block correctness, such as missing chart data, and leave open creative choices to the model.

- **Exact text:** quote every literal string, give its placement and hierarchy, and require verbatim rendering with only that copy. Spell uncommon words letter by letter.
- **Realism:** describe visible states (`unretouched skin texture`, `plain white backdrop`) rather than quality claims (`stunning`, `high quality`).
- **Sets:** render screens, panels, and sprites separately unless the user wants a single sheet.
- **Transparency:** when the output needs an alpha channel, read [transparency.md](references/transparency.md) before writing the brief.

### Inputs

Open every input with `Read`, attach it with `--input`, and label it in the brief by attachment order and role: `Image 1: edit target; Image 2: style reference`. The helper sees only attached local files, so ask for a file when a conversation image has none.

- An **edit target** is changed in place. State the change, then its **invariants**: the features that must survive, such as identity, geometry, framing, lighting, or label text. Anything the change itself alters, like the pose in a new-pose edit, is not an invariant.
- A **reference** lends named properties to a new image. Say which ones: a style reference lends palette and brushwork, not its subject or composition.
- For a recurring character, attach an earlier render and list identity, proportions, and outfit as invariants.

## 2. Render

Read the helper's usage before the first render:

```bash
node <skill-directory>/scripts/imagegen.mjs --help
```

Use the model the user names; if the helper lacks it, say so and let them pick. Otherwise:

- **Flare** (`gpt-image-2.6-flare`): the default, for everyday images, concepts, and variants.
- **Sunburst** (`gpt-image-2.6-sunburst`): detailed compositions, and edits that must stay precise across refinements.

Make one call per image with a `Bash` timeout of at least 180 seconds. Pass briefs containing quotes or multiple lines with `--prompt-file`.

The helper already retries transient failures. When it reports an error, relay it verbatim, including any request ID and login hint, and stay on the same model and helper. Quota and moderation errors end the run.

## 3. Inspect

Open every output with `Read` and check it against each requirement in the brief: every string, every invariant, every requested element. Measure pixel dimensions and file properties with image tooling. View tileable textures as a repeated grid to expose seams.

When a requirement fails, attach the output as the edit target and rerun with a targeted correction plus the complete brief. Relabel inputs for the new attachment order, and compare against the original input for drift.

An image is done when every requirement passes, or when the same requirement fails in two consecutive outputs. Report a persistent failure, or a check you lack the tooling to run, as a limitation.

## 4. Deliver

Copy finished images from the helper's output path to the requested destination, or into the workspace when a project uses them, and update the files that reference them. Previews can stay where they are. Save beside an existing file under a versioned name unless the user authorized replacing it.

The run is complete when every requested image is delivered or reported as unsuccessful, and every updated reference resolves. Return the final paths with any limitations.
