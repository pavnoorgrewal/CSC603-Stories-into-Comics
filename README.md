# Draw Me a Story

A Python localhost app that turns a short story into a comic storyboard. `index.html` is the story-studio frontend; `server.py` is a standard-library HTTP server that asks a story planner (Gemini in the cloud, or Qwen 2.5 7B running locally through Ollama) to break the story into panels and, when Gemini images are available, draws each panel.

## Run locally

Requires Python 3.9+. No third-party packages are needed.

```bash
python3 server.py
```

Open [http://localhost:8000](http://localhost:8000), write a story, pick a panel count (3–6), a style and a **Story planner**, and click **Make my comic**.

### Story planners

| Planner | What runs | Needs |
| --- | --- | --- |
| **Gemini (cloud AI)** | `GEMINI_TEXT_MODEL` through the Gemini API | `GEMINI_API_KEY` and internet |
| **Local Qwen 2.5 7B** | `qwen2.5:7b-instruct` through Ollama's local API on this computer | Ollama running (`ollama serve`) with the model pulled (`ollama pull qwen2.5:7b-instruct`); no internet |
| **Rule-based preview** | No AI: the story is split into panels by sentences | Nothing |

Both AI planners use the same prompt, the same storyboard schema and the same validation (`validate_plan()`). For Qwen, the page shows **temperature**, **top-p** and **seed** (defaults 0.1, 0.9, 42). If a Qwen plan fails validation, the single retry uses seed + 1.

Every result says how it was made, in the preview badge and note, in the server log and in both exports: **Live AI** (with the model, settings and planning time), **Rule-based sentence split: not AI-generated**, or **Pre-recorded replay** (for offline demo files). The rule-based split is never labelled as AI output. Choosing Gemini when the server has no key returns an error instead of silently falling back.

- **My stories** saves comics in SQLite and lets the same browser reopen or delete them.
- **Download** saves the comic as an HTML page; **Download storyboard (JSON)** saves the full storyboard.

The site has dedicated `/create`, `/stories`, `/inspiration`, `/guide`, and `/help` pages. Inspiration prompts open in the editor. Browser back and forward navigation work across pages.

## Deploy with Docker

```bash
docker build -t draw-me-a-story .
docker run -p 8000:8000 -e GEMINI_API_KEY=your-key -v comic-data:/app/data draw-me-a-story
```

To use Local Qwen from the container, run Ollama on the host and add `-e OLLAMA_URL=http://host.docker.internal:11434`.

The container listens on `0.0.0.0:8000`. Mount `/app/data` to keep saved comics when the container restarts. Set `COOKIE_SECURE=on` behind HTTPS (the Docker image does this by default). The app uses anonymous browser cookies for separate libraries; it does not provide user accounts or cross-device sync.

## Configuration

Put settings in a local `.env` file (ignored by Git) or in the server environment:

```bash
GEMINI_API_KEY=your-key-here
GEMINI_IMAGES=off
```

| Setting | Default | What it does |
| --- | --- | --- |
| `GEMINI_API_KEY` | none | Gemini API key. Without it, Gemini is unavailable; requests that do not name a planner get the clearly labelled rule-based preview. |
| `GEMINI_IMAGES` | `on` | Set to `off` (or `false`, `0`, `no`) to skip all image requests. Panels are then shown as scene cards. |
| `GEMINI_TEXT_MODEL` | `gemini-3.5-flash` | Model used for the story plan. |
| `GEMINI_IMAGE_MODEL` | `gemini-3.1-flash-image` | Model used for panel images (for either planner). |
| `GEMINI_IMAGE_CONDITIONING` | `text` | Default way to keep characters consistent across panel images: `text` (baseline: each panel prompt describes the characters in words) or `reference` (first draw one character reference sheet, then send it as an image with every panel prompt; one extra image request per comic). The page can choose per comic. |
| `GEMINI_RETRY_DELAY` | `2` | Seconds before retrying a transient Gemini plan error (HTTP 500/503/504); up to 3 attempts, with the delay growing each time. |
| `OLLAMA_URL` | `http://127.0.0.1:11434` | Where Ollama's API is. |
| `QWEN_MODEL` | `qwen2.5:7b-instruct` | Ollama model used by the Local Qwen planner. |
| `QWEN_TEMPERATURE`, `QWEN_TOP_P`, `QWEN_SEED` | `0.1`, `0.9`, `42` | Default Qwen sampling settings (the page can override them per comic). |
| `HOST`, `PORT` | `127.0.0.1`, `8000` | Listen address and port. |
| `COMIC_DB_PATH` | `data/comics.sqlite3` | Path to the SQLite story library. |
| `COOKIE_SECURE` | `off` | Set to `on` when serving over HTTPS. |

`.env` takes one `NAME=value` per line. Don't paste shell commands such as `echo ... >> .env` into it; run them in a terminal instead.

Never put the key in `index.html` or commit it to GitHub. When the server starts, it logs which planners are available and whether images are on, without printing the key.

### Gemini free tier: no images

Gemini's free tier has no quota for image generation, so image requests return HTTP 429. Without billing, **text-only mode is expected**: the story plan works, and each panel is shown as a scene card with its setting, mood, characters and dialogue bubbles. Set `GEMINI_IMAGES=off` to skip the image request entirely. If image requests are left on and Gemini returns 429, the server stops requesting more images for that comic. Other image errors only skip the affected panel.

## Storyboard format

`POST /api/comic` with `{"story": "...", "count": 4, "style": "Storybook color", "planner": "qwen", "qwen": {"temperature": 0.1, "top_p": 0.9, "seed": 42}}` returns the same structure for every planner. `planner` is `gemini`, `qwen` or `rule-based`; `qwen` is optional. Optional `"image_conditioning": "text"` or `"reference"` picks how characters are kept consistent in the images. `GET /api/config` lists which planners are available.

```json
{
  "title": "Milo and the Moon Rabbit",
  "main_character": "Milo",
  "character_guide": "A small orange fox with a green scarf.",
  "characters": [
    {"id": "milo", "name": "Milo", "appearance": "small orange fox, green scarf"}
  ],
  "panels": [
    {
      "panel_number": 1,
      "setting": "Old apple tree at dusk",
      "mood": "curious",
      "scene": "Milo kneels beside a tiny door in the roots.",
      "caption": "Milo found a tiny door.",
      "character_ids": ["milo"],
      "dialogue": [{"speaker_id": "milo", "text": "Is anyone in there?"}],
      "image": "data:image/png;base64,... (only when an image was generated)"
    }
  ],
  "mode": "qwen-text-only",
  "planner": "qwen",
  "inference": "live",
  "planner_model": "qwen2.5:7b-instruct",
  "plan_attempts": 1,
  "plan_seconds": 12.7,
  "qwen_options": {"temperature": 0.1, "top_p": 0.9, "seed": 42, "seed_used": 42},
  "warning": null
}
```

`inference` is `live` (an AI model planned it) or `rule-based` (no AI). `mode` is `<planner>` (all images), `<planner>-partial` (some images), `<planner>-text-only` (no images), or `local-preview` (the rule-based split, which has empty `characters`, `dialogue` and `character_ids`). `qwen_options` appears only for Qwen. When images were attempted, the result also has `image_model`, `image_conditioning`, `image_calls` (the number of Gemini image requests, including a reference sheet), `image_seconds` and, for `reference`, `reference_image`. If the reference sheet cannot be made, the panels are drawn with the text baseline and `image_conditioning` says so.

The server checks every AI plan (Gemini or Qwen) with `validate_plan()`. It verifies the panel count, panel numbering 1..N, non-empty scenes, unique lowercase character ids, that panel characters and dialogue speakers exist and appear in the panel, at most 2 dialogue lines per panel, and reasonable text lengths. An invalid plan is requested once more; if it is still invalid, the API returns a clear error.

## Tests

```bash
python3 -m unittest discover -s tests -v
```

The tests fake every Gemini and Ollama call, so they need no API key, no running model and no internet.
