---
name: imagegen
description: Generate and edit raster images with AI.
disable-model-invocation: true
argument-hint: "[image to generate or edit]"
---

# Image generation

Use a **render loop**: prompt → render → inspect → refine → deliver. Run generative raster work through [the helper](scripts/imagegen.mjs). Resolve relative paths against this skill directory.

This skill produces bitmaps, including mockups and logo concepts. Use native code for editable SVGs, existing-system icons, and HTML/CSS/canvas visuals.

## 1. Prompt

Write a self-contained brief for each image or variant, including the subject and any specified style, composition, intended use, exact text, and constraints. Preserve detailed prompts; augment generic prompts only with context-supported framing or intended-use cues.

For input-guided work, open every input with `Read`, then attach its local file with a repeated `--input` flag in brief order (`Image 1: edit target; Image 2: style reference`). Separate **change** from **preserve**; reference-only inputs guide a new image rather than becoming edit targets. Only `--input` files reach the helper, so ask for a local file when a required conversation image has none.

Load all applicable references before finalizing the brief:

- [Prompting](references/prompting.md): photography and products, exact text, asset types (mockups, infographics, charts, ads, logos, illustrations), game assets, or edits and references.
- [Transparency](references/transparency.md): transparent backgrounds and alpha validation.

Proceed per image when its brief is self-contained and its required inputs are readable. Ask only for missing inputs or facts that block correctness; leave unspecified creative choices open.

## 2. Render

Before the first render, read the helper's usage, the source of truth for its flags and limits:

```bash
node <skill-directory>/scripts/imagegen.mjs --help
```

Use a requested model when the helper supports it; when it does not, report that and let the user pick a supported one. Otherwise choose by the brief, since both models generate and edit:

- **Flare** (`gpt-image-2.6-flare`): fast iteration, everyday images, concepts, and variants.
- **Sunburst** (`gpt-image-2.6-sunburst`): detailed compositions, or edits where precision and consistency across refinements matter most.

The helper's only controls are model, prompt, and inputs; express size, quality, and background requirements in the prompt.

Run one helper call per image through `Bash`, with a timeout of at least 180 seconds.

The helper already retries transient failures. On a helper error, stay on the selected model and this helper: report the error verbatim, with its request ID and login hint. Quota and moderation errors end the run.

Proceed to inspection only when the helper returns an output path whose image can be opened.

## 3. Inspect and refine

Open every output with `Read` and check the full brief and applicable reference checks. Verify required pixel dimensions or file properties with image tooling rather than inferring them from the preview.

For a failed requirement, attach the output as the edit target and rerun with a targeted correction plus the complete brief. Relabel inputs to match the new attachment order, retain needed references, and compare with originals for drift.

Per image, stop refining when all verifiable requirements pass or the same requirement fails in two consecutive inspected outputs. Only inspected outputs count toward that bound. Report persistent defects, and checks you lack the tooling to verify, as limitations.

## 4. Deliver

Copy selected images from the helper's returned paths to the requested destination. For project use, keep them in the workspace and update their consumers; previews may stay at the helper path.

Preserve originals and version existing destinations unless replacement is authorized. Verify copied files and updated project references resolve.

Return final paths and any limitations or failures; include prompts or model details when requested. Finish when every requested image is inspected and delivered, or explicitly reported as unsuccessful.
