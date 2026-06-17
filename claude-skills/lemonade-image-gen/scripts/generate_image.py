#!/usr/bin/env python3
"""Generate an image with a local Lemonade Server and save it as a PNG.

Talks to Lemonade's OpenAI-compatible image endpoint
(POST /v1/images/generations) using only the Python standard library, so
there are no dependencies to install. The image comes back as base64 JSON,
which we decode and write to disk.

Run with --help for the full list of options.
"""

import argparse
import base64
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

DEFAULT_HOST = "http://localhost:13305"
DEFAULT_MODEL = "SD-Turbo"


def slugify(text, max_words=6):
    """Turn a prompt into a short, filename-safe slug."""
    words = re.findall(r"[a-z0-9]+", text.lower())
    slug = "-".join(words[:max_words])
    return slug or "image"


def server_is_up(host, timeout=5):
    """Return True if the Lemonade Server responds on its models endpoint."""
    try:
        req = urllib.request.Request(f"{host}/api/v1/models")
        with urllib.request.urlopen(req, timeout=timeout):
            return True
    except (urllib.error.URLError, OSError):
        return False


def server_down_message(host):
    return (
        f"Could not reach Lemonade Server at {host}.\n\n"
        "Start it first, then try again. Typically:\n"
        "    lemonade-server serve\n\n"
        "Once it's running you can confirm with:\n"
        f"    curl -s {host}/api/v1/models\n"
        f"or open the UI at {host}"
    )


def generate(host, payload, timeout):
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        f"{host}/v1/images/generations",
        data=data,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def main():
    parser = argparse.ArgumentParser(
        description="Generate an image via a local Lemonade Server."
    )
    parser.add_argument("prompt", help="Text description of the image to generate.")
    parser.add_argument(
        "-o", "--output",
        help="Output file path. Defaults to lemonade-<slug>-<timestamp>.png "
             "in the current directory.",
    )
    parser.add_argument("-m", "--model", default=DEFAULT_MODEL,
                        help=f"Model id (default: {DEFAULT_MODEL}).")
    parser.add_argument("--size", default="512x512",
                        help="Image size as WxH (default: 512x512).")
    parser.add_argument("--steps", type=int, default=4,
                        help="Number of diffusion steps (default: 4, SD-Turbo's sweet spot).")
    parser.add_argument("--cfg-scale", type=float, default=1.0,
                        help="Classifier-free guidance scale (default: 1.0).")
    parser.add_argument("--negative-prompt", default=None,
                        help="Optional negative prompt (things to avoid).")
    parser.add_argument("--host", default=DEFAULT_HOST,
                        help=f"Lemonade Server base URL (default: {DEFAULT_HOST}).")
    parser.add_argument("--timeout", type=int, default=300,
                        help="Request timeout in seconds (default: 300).")
    args = parser.parse_args()

    if not server_is_up(args.host):
        print(server_down_message(args.host), file=sys.stderr)
        return 1

    payload = {
        "model": args.model,
        "prompt": args.prompt,
        "size": args.size,
        "steps": args.steps,
        "cfg_scale": args.cfg_scale,
        "response_format": "b64_json",
    }
    if args.negative_prompt:
        payload["negative_prompt"] = args.negative_prompt

    try:
        result = generate(args.host, payload, args.timeout)
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="replace")
        print(f"Server returned HTTP {e.code}: {body}", file=sys.stderr)
        return 1
    except (urllib.error.URLError, OSError) as e:
        print(f"Request failed: {e}\n\n{server_down_message(args.host)}",
              file=sys.stderr)
        return 1

    data = result.get("data") or []
    if not data or not data[0].get("b64_json"):
        print(f"No image returned. Full response:\n{json.dumps(result)[:1000]}",
              file=sys.stderr)
        return 1

    image_bytes = base64.b64decode(data[0]["b64_json"])

    ext = (result.get("output_format") or "png").lstrip(".")
    output = args.output or os.path.join(
        os.getcwd(),
        f"lemonade-{slugify(args.prompt)}-{int(time.time())}.{ext}",
    )

    with open(output, "wb") as f:
        f.write(image_bytes)

    print(os.path.abspath(output))
    return 0


if __name__ == "__main__":
    sys.exit(main())
