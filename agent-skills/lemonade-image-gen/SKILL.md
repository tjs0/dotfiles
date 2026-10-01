---
name: lemonade-image-gen
description: >
  Generate images locally with a Lemonade Server running on this machine (its
  OpenAI-compatible image API at http://localhost:13305). Use this skill
  whenever the user wants to create, generate, render, or make an image, art,
  a picture, an illustration, an icon, a logo concept, or visual from a text
  description — and especially when they mention Lemonade, local/offline image
  generation, SD-Turbo, or Stable Diffusion. Prefer this over any cloud image
  service when the user wants it done locally/privately on their own hardware.
---

# Lemonade Image Generation

Generate images from text prompts using the local Lemonade Server's
OpenAI-compatible endpoint (`POST /v1/images/generations`). Everything runs on
the user's own machine — no cloud, no upload of the prompt.

## How it works

A bundled script handles the request, base64 decoding, and file writing. Use it
rather than hand-rolling `curl`, because it also checks the server is up and
gives a clear error if it isn't:

```bash
python3 scripts/generate_image.py "PROMPT" [options]
```

Resolve the script path relative to this SKILL.md (it lives in
`scripts/generate_image.py` next to this file).

On success the script prints the absolute path of the saved image and nothing
else, so you can capture that path and report it to the user.

### Common options

- `-o, --output PATH` — where to save. **Default: the current working directory**,
  named `lemonade-<slug>-<timestamp>.png`. Only override if the user asks for a
  specific location or name.
- `-m, --model NAME` — model id (default `SD-Turbo`).
- `--size WxH` — e.g. `768x768` (default `512x512`).
- `--steps N` — diffusion steps (default `4`, which is SD-Turbo's sweet spot;
  more steps rarely help SD-Turbo and just slow things down).
- `--cfg-scale F` — guidance scale (default `1.0`).
- `--negative-prompt "..."` — things to avoid in the image.
- `--host URL` — Lemonade base URL (default `http://localhost:13305`).

## Workflow

1. Run the script with the user's prompt. Keep the prompt faithful to what they
   asked — expand it with helpful detail only if they invite you to.
2. Report the saved file path back to the user. **Do not auto-open the image** —
   the user prefers to open it themselves.
3. If the user wants variations or a different look, re-run with an adjusted
   prompt, `--size`, or `--negative-prompt`.

**Example**

```bash
python3 scripts/generate_image.py "a watercolor fox sleeping under a maple tree" --size 768x768
```

→ prints something like `/home/tyler/temp/lemonade-a-watercolor-fox-sleeping-under-1718600000.png`

## If the server isn't running

The script detects this and exits with instructions. Relay them to the user
rather than guessing — typically they need to start it with:

```bash
lemonade-server serve
```

Then it's reachable at `http://localhost:13305` (which also has a web UI).

## Discovering available models

`SD-Turbo` is the default. To see what image models are actually installed:

```bash
curl -s http://localhost:13305/api/v1/models
```

Models with `"labels": ["image"]` are the image-generation ones. If the user
asks for a model that isn't installed, point them to the Lemonade UI/docs to
pull it rather than failing silently.
