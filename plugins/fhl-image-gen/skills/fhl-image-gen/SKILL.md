---
name: "fhl-image-gen"
description: "Generate or edit images using the FHL Image Gen plugin, or refresh the installed plugin from the FHL marketplace. Trigger when the user wants AI images through FHL Images API, plus multi-worker image generation, batch image generation, continuous image generation, images saved to disk, edits to existing images, or a plugin update."
---

# FHL Image Gen

Use this skill to generate or edit raster images through FHL. For ordinary user setup and usage, present FHL as the only supported provider.

Current `v0.3.2` routing rule:

- FHL public generation and edit routes use Images API
- Do not switch FHL tasks to Responses
- Do not suggest `--api-mode responses`, `--api-mode auto`, or `--fhl-api-mode responses`
- If Images API fails, retry Images API, lower concurrency, or rerun later
- Responses code can remain in the script for internal diagnostics, but it is not user-facing behavior
- `--legacy-edit` and `--edit-api images` remain invalid legacy entry points
- Transparent requests are model-aware: verified Flare and Sunburst models use native transparent PNG parameters and verify real alpha pixels; `gpt-image-2` uses the local green-screen processor.
- Multi-reference Images API edits upload every reference with the repeated `image` multipart field. Do not use mixed `image` and `image[]` fields for production requests.

All image models returned by the provider model catalog are selectable. Known models have curated descriptions; unknown image models must be shown with a warning that their capabilities require real request validation. Never claim that an unknown model supports native transparency, 4K, edits, GIF, or any other output only because it appears in `/v1/models`.

## Image model selection

The plugin keeps one fixed FHL image model in the local configuration. It does not silently switch models during generation.

After the first FHL API key is saved, the script automatically refreshes the model catalog and sets `imageModelSelectionRequired=true`. Present the returned models in Chinese using these descriptions:

- `gpt-image-2.5-flare`: speed-first; recommend for batch generation and high throughput; supports native transparent PNG.
- `gpt-image-2.5-sunburst`: high precision; recommend for detailed generation and fine editing; supports native transparent PNG.
- `gpt-image-2.6-sunburst`: high precision; current FHL account was verified to return native transparent PNG; use for detailed generation and fine editing.
- `gpt-image-2`: preserves the v2.0 workflow and uses the plugin's green-screen extraction for transparency.

If `--get-config` reports `imageModelSelectionRequired=true`, run:

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --list-image-models
```

Show the returned `imageModels` list and ask the user to choose one. Do not run ordinary image tasks until the choice is saved. After the user chooses one, validate and save it:

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --set-image-model "<MODEL_ID>"
```

Map natural requests such as "切换到 Flare", "切换到 Sunburst", and "切回 2.0" to the exact IDs above. Later model changes must be explicitly requested in the conversation and update the same global setting. A model appearing in `/v1/models` is a discovery result, not proof that generation succeeds; if validation fails, report it and keep the last fixed model.

## Plugin Update

When the user asks to update this plugin and provides the FHL marketplace URL, use the marketplace refresh flow instead of running an image-generation command:

```text
帮我更新插件[https://github.com/supart/FHL-Codex-Plugins]
```

The configured marketplace name is `fhl-plugins`; the installed plugin name is `fhl-image-gen@fhl-plugins`.

## Script

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs"
```

On Windows PowerShell:

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs"
```

## Entry Check

Every time this skill is triggered, run:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --get-config
```

The output is JSON with masked worker key previews. Never display a full API key.

- If `workerCount` is `0`, ask the user for their FHL API key and save it with:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --set-key "<USER_KEY>"
```

The command prints `API 已配置成功。`, automatically retrieves the image model catalog, and requests a global model choice. Never select a model on behalf of a new user.

- If `imageModelSelectionRequired` is `true`, complete the model selection flow above before generating.
- If it is `false`, use the existing global `imageModel` without asking again.

- If the user wants multiple independent FHL workers, add more keys with:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --add-worker-key "<USER_KEY>" --worker-name "<NAME>"
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --list-workers
```

Do not exceed 10 workers in this plugin.

## Worker Pool Rules

This plugin now supports one plugin with many independent API workers.

- Each worker is one API key with the same FHL base URL and model settings; FHL defaults to the tested 2K matrix and uses 4K only when the user explicitly asks for 4K
- The worker pool is capped at 10 API workers
- Single tasks use one worker only
- Multiple independent tasks run in parallel across multiple workers
- The plugin does **not** infer prompt difficulty and does **not** split one image request into many workers
- The plugin only scales out when there are many independent tasks, such as:
  - `--count`
  - `--repeat`
  - `--batch`
  - `--batch-inline`
  - `--batch-edit`
  - `--edit --count N`

Important image-edit rule:

- `--edit --image a --image b --prompt ...` without `--batch-edit` is still one combined multi-reference edit request and must stay on one worker
- `--batch-edit --edit --image a --image b ...` means each source image is its own task and may be distributed across many workers

If a retryable worker error occurs (`429`, `502`, `503`, `504`, `524`, rate limit, no available account, account pool busy, temporarily unavailable), that worker is cooled temporarily and queued work is retried on another healthy worker when possible.

If an auth/key error occurs, that worker is disabled for the current run. Other healthy workers continue.

## Codex Display Rule

This plugin must immediately show every successful saved image in the Codex conversation with an absolute-path Markdown image tag such as `![result](C:\absolute\path.png)`.

Apply this to all successful outputs from text-to-image, edit, `--count`, `--repeat`, batch, and batch edit runs. If multiple images succeed, show all successful images in the same reply and separately report any failed items. Include the worker label in the text summary when useful for troubleshooting.

Special case for large workflow batch-edit runs:

- Do not dump hundreds of images into one Codex reply
- Show the summary, failures, and only a small sample such as the first 8 successful images or one sample per scene
- The full result set stays on disk under the generated output folder

## Generate

For clear text-to-image requests, do not ask for confirmation:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --prompt "<PROMPT>"
```

The default FHL route is Images API. Do not add route-switching flags for normal user requests.

Generation requests default to the public 2K preset. If and only if the user explicitly asks for 4K, add `--quality 4K`. Do not use arbitrary `--size`.

Pass only `--ratio` or `--aspect` when the user asks for a shape. Do not use `--size` for normal generation or edit requests.

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --prompt "<PROMPT>" --aspect 16:9
```

For explicit 4K requests:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --prompt "<PROMPT>" --aspect 9:16 --quality 4K
```

Use the tested aspect matrix instead of guessing:

- FHL 2K text-to-image stable: `1:1`, `3:2`, `2:3`, `4:3`, `3:4`, `16:9`, `9:16`, `2:1`, `1:2`, `7:4`, `4:7`
- FHL 2K edit stable: `1:1`, `3:2`, `2:3`, `4:3`, `3:4`, `5:4`, `4:5`, `16:9`, `9:16`, `2:1`, `1:2`, `3:1`, `1:3`, `7:4`, `4:7`
- FHL 4K request examples: `1:1=2880x2880`, `16:9=3840x2160`, `9:16=2160x3840`
- Recorded real tests for future expansion:
  - `1K` generate/edit: all 15 ratios above are stable
  - `2026-11-05` Flare/Sunburst 4K text-to-image: all 15 ratios returned HTTP 200 and readable PNG files
  - `4:3`, `3:4`, `5:4`, and `4:5` may be provider-normalized to a different pixel size while preserving the requested aspect ratio
  - 4K image editing retains the prior 11-ratio whitelist until the edit endpoint is tested separately

Aliases are `square=1:1`, `landscape=4:3`, and `portrait=3:4`.

The saved result must keep the true upstream raster. The plugin now saves the raw upstream PNG first and does not resize it by default. If someone explicitly passes `--resize`, the plugin may create a separate sibling file like `__resized_WIDTHxHEIGHT.png`, but it must never overwrite the raw original.

For same-prompt multi-image requests, use `--count 1..9`. For longer continuous runs, use `--repeat 1..50`. Each image is a separate FHL request and can be distributed to different workers:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --prompt "涓€鍙挀楸肩殑灏忕尗" --count 9 --concurrency 3 --aspect 16:9
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --prompt "涓€鍙挀楸肩殑灏忕尗" --repeat 50 --concurrency 4 --adaptive
```

## Batch Generate

## Green Screen and Transparent PNG

When the user explicitly asks for a transparent PNG, transparent layer, alpha background, or an isolated subject with no background, add `--transparent`. Do not use it for ordinary generation.

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --prompt "<PROMPT>" --transparent --aspect 1:1
```

Routing is determined by the globally fixed model:

- `gpt-image-2.5-flare`, `gpt-image-2.5-sunburst`, and the verified `gpt-image-2.6-sunburst`: send `background=transparent`, `output_format=png`, and `response_format=b64_json`. The command must verify that the saved PNG has an alpha channel plus transparent and visible pixels. Treat RGB output, an opaque alpha channel, or a drawn checkerboard as failure.
- `gpt-image-2`: the same `--transparent` command automatically generates a green-screen source and runs the local edge-connected green removal processor. Tell the user this is the v2.0 compatibility rule.

For native transparent edits, Flare and Sunburst accept `--transparent` with `--edit`. `gpt-image-2` transparent edit is not supported; ask the user to switch globally to Flare or Sunburst.

For green-screen work, run `--doctor` to verify the Codex Python runtime, Pillow, and NumPy:

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --doctor
```

Generate a solid green source, then remove only edge-connected green locally:

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --green-screen --prompt "一个带白色描边的表情包角色" --aspect 1:1 --output-dir "C:\output"
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --remove-green --image "C:\input\green.png" --output-dir "C:\output"
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --split-green-grid --image "C:\input\grid.png" --columns 4 --rows 6 --output-dir "C:\output" --captions "caption1,caption2"
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --green-screen-batch --batch "tasks.json" --output-dir "C:\output"
```

The processor keeps closed green details inside the subject, writes RGBA PNG files, previews, manifests, quality reports, retry reports, and SHA-256 values. Missing local dependencies fail this workflow clearly and never delete the raw source. Native Flare/Sunburst output does not run through this processor.

For every successful `--green-screen` or `--green-screen-batch` task, show both the saved raw green source (`raw_green/source.png`) and the processed transparent PNG in the Codex conversation. For grid tasks, show the raw source and a small sample of processed outputs/contact sheet.

The batch file accepts either an array of task objects or `{ "tasks": [...] }`; every task needs `prompt`, while `id`, `aspect`, `quality`, and `count` are optional.

Use batch mode for multiple different prompts:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --batch-inline "<PROMPT_1>" "<PROMPT_2>" "<PROMPT_3>"
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --batch "<FILE.json>"
```

If batch config is missing, ask for ratio/aspect and concurrency, then save it:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --set-batch-mode --ratio 4:3 --concurrency 3
```

## 閫氱敤鎵归噺鍥剧敓鍥?Workflow

鐪熷疄鐢熶骇浠诲姟涓嶈鎶婃煇涓骇鍝佺被鍨嬪啓姝汇€備紭鍏堜娇鐢ㄩ€氱敤 `--workflow-batch-edit`锛?
```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --workflow-batch-edit --fixed-ref "<鍥哄畾鍙傝€冨浘.png>" --item-dir "<鍙橀噺鍥剧墖鐩綍>" --templates "<templates.json>" --limit 100 --concurrency 10 --aspect 9:16
```

杩欎釜 workflow 鐨勬ā鍨嬫槸锛?
- `--fixed-ref` 鍙噸澶嶏紝鐢ㄤ簬鍥哄畾浜虹墿銆佸搧鐗屻€佸満鏅€侀鏍笺€佸晢鍝佸熀鍑嗗浘
- `--item-dir` 鏄壒閲忓彉閲忓浘鐩綍锛屼緥濡備骇鍝併€佹湇瑁呫€侀亾鍏枫€佸寘瑁呫€佸鍏风瓑
- `--templates` 鎴?`--template-inline` 鍐冲畾姣忎釜鍙橀噺鍥捐鐢熸垚鍝簺鍦烘櫙
- 姣忎釜鍙橀噺鍥炬槸涓€涓换鍔＄粍锛屾瘡涓ā鏉挎槸涓€寮犵嫭绔?Responses edit 鍥?- 鍙傝€冨浘椤哄簭鍥哄畾涓猴細鎵€鏈?fixed refs 鍦ㄥ墠锛屽綋鍓嶅彉閲忓浘鍦ㄦ渶鍚?- 鎻掍欢涓嶅亣璁句骇鍝佺被鍨嬶紱浜у搧璇箟蹇呴』鏉ヨ嚜鐢ㄦ埛妯℃澘鍜屽弬鑰冨浘

妯℃澘 JSON 鏀寔鏁扮粍鎴?`{ "templates": [...] }`锛?
```json
{
  "templates": [
    {
      "key": "catalog_scene",
      "label": "Catalog Scene",
      "prompt": "Use the variable item as the main reference and create a clean catalog-style scene. Do not assume product category."
    },
    {
      "key": "lifestyle_scene",
      "label": "Lifestyle Scene",
      "prompt": "Place the variable item naturally into a lifestyle environment based on the fixed references."
    }
  ]
}
```

涔熷彲浠ヤ笉鐢?JSON锛岀洿鎺ヤ紶涓€涓垨澶氫釜 inline 妯℃澘锛?
```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --workflow-batch-edit --fixed-ref "<鍥哄畾鍙傝€冨浘.png>" --item-dir "<鍙橀噺鍥剧墖鐩綍>" --template-inline "<鍦烘櫙鎻愮ず璇?" --limit 20 --concurrency 5 --aspect 9:16
```

鐢熶骇缁忛獙宸茬粡鍥哄寲鍦?workflow 涓細

- 鑷姩鏂偣缁窇锛氬悓涓€杈撳嚭鐩綍閲屽凡鏈夋湁鏁?PNG 浼氳烦杩?- 鑷姩琛ユ礊锛氫富鎵规缁撴潫鍚庢壂鎻忕己鍥撅紝榛樿浣庡苟鍙戣ˉ璺戠己澶遍」
- 杈撳嚭瀹屾暣鎶ュ憡锛歚manifest.json`銆乣summary.csv`銆乣failures.json`銆乣sessions.json`
- 澶辫触鍒嗙被锛歚timeout_524`銆乣no_image_result`銆乣network`銆乣content_policy`銆乣auth`銆乣retryable`銆乣fatal`
- 榛樿鎸変换鍔＄粍缁戝畾 worker锛屼紭鍏堜繚璇佺ǔ瀹氾紱鍚屼竴涓彉閲忓浘鐨勫涓満鏅敖閲忎繚鎸佽皟搴︿竴鑷?
鍐呯疆缇庣敳璇曟埓鍙槸涓€涓?preset锛屼笉鏄簳灞傞粯璁ょ瓥鐣ワ細

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --workflow-batch-edit --fixed-ref "<人物参考图.png>" --item-dir "<产品图目录>" --preset nail-tryon --limit 100 --concurrency 10 --aspect 9:16
```

浣跨敤鍓嶅厛 dry-run锛岀‘璁ゅ浘鐗囨暟閲忋€佹ā鏉挎暟閲忓拰鎬讳换鍔℃暟锛?
```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --workflow-batch-edit --fixed-ref "<鍥哄畾鍙傝€冨浘.png>" --item-dir "<鍙橀噺鍥剧墖鐩綍>" --templates "<templates.json>" --limit 10 --concurrency 10 --aspect 9:16 --dry-run
```

## Edit Existing Images

The image-to-image chain uses FHL Images API. If Images fails, retry Images API, lower concurrency, or rerun later. Do not switch to Responses for user tasks:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --edit --image "<IMAGE_PATH>" --prompt "<EDIT_INSTRUCTION>" --aspect 9:16
```

For multiple edit variations of one source, each variation is a separate FHL edit request and may be scheduled to different workers:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --edit --image "<IMAGE_PATH>" --prompt "<EDIT_INSTRUCTION>" --count 3 --concurrency 3
```

For multi-reference image-to-image, pass multiple `--image` flags. The plugin follows the desktop FHL behavior: each source image is sent in the same order as the CLI arguments. The route remains Images API:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --edit --image "<PATH_1>" --image "<PATH_2>" --prompt "<EDIT_INSTRUCTION>" --aspect 9:16
```

Multi-reference edit recommendation: use `1..5` reference images for normal production work. `6..10` references are retained as an experimental/heavy range for diagnostics or manual retries, but do not present them as stable. 10-worker edit concurrency is validated only for single-reference edits. For combined multi-reference edit requests with 2 or more references, avoid high concurrency; run them sequentially, use low concurrency, or split the references into groups.

To force per-source batch behavior instead of one combined multi-reference request, opt in explicitly:

```bash
node "$HOME/plugins/fhl-image-gen/scripts/generate.mjs" --batch-edit --edit --image "<PATH_1>" --image "<PATH_2>" --prompt "<EDIT_INSTRUCTION>" --concurrency 3
```

Do not use `--legacy-edit`, `--edit-api images`, or Responses route flags here. FHL edit already uses Images API.

## Nail Try-On Preset / Legacy Stress Test

The old `--nail-stress-test` command is kept as a compatibility shortcut for the successful nail try-on production test. For new production tasks, prefer `--workflow-batch-edit` with a custom template or `--preset nail-tryon`.

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --nail-stress-test --persona "<人物参考图.png>" --product-dir "<产品图目录>" --limit 100 --concurrency 10
```

Compatibility rules for this command:

- Fixed to `9:16` only
- Uses exactly two reference images per task, in this order:
  - reference 1: persona image
  - reference 2: one nail product image
- Selects the first `N` product images by natural numeric sort
- Generates 4 independent scene prompts per product:
  - hands closeup
  - hand half face
  - half body pose
  - full body scene
- Each scene is one independent FHL edit request and may go to a different healthy worker
- The persona image is loaded once; product images are loaded on demand task by task
- Output root defaults to:
  - `~/Pictures/fhl-image-gen/nail-stress-test_<timestamp>`
- Per-product output files are fixed to:
  - `01_hands_closeup.png`
  - `02_hand_half_face.png`
  - `03_half_body_pose.png`
  - `04_full_body_scene.png`
- The root output folder also includes:
  - `manifest.json`
  - `summary.csv`
  - `failures.json`
  - `sessions.json` in the generic workflow path

Equivalent generic workflow form:

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --workflow-batch-edit --fixed-ref "<人物参考图.png>" --item-dir "<产品图目录>" --preset nail-tryon --limit 100 --concurrency 10 --aspect 9:16
```

Use `--dry-run` first to verify product selection and total task count without calling FHL:

```powershell
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --nail-stress-test --persona "<人物参考图.png>" --product-dir "<产品图目录>" --limit 100 --concurrency 10 --dry-run
```

## API Contract

- FHL upstream base URL: `https://www.007.team`
- Text-to-image default: `POST https://www.007.team/v1/images/generations`
- Image edit default: `POST https://www.007.team/v1/images/edits`
- Model catalog: `GET https://www.007.team/v1/models`
- Image generation model: one globally fixed FHL model selected from `/v1/models`; no per-request model override
- Model-selection gate: first-time API setup must persist a user choice before ordinary generation; existing v0.2.x configurations migrate to `gpt-image-2`
- Transparent generation: verified Flare/Sunburst models use native PNG alpha and validate pixels; `gpt-image-2` uses the green-screen processor
- Request size policy: default to the 2K public preset matrix; use `--quality 4K` only for explicit 4K user requests; do not request arbitrary `--size`
- Internal backup size policy: default `1k` for cost control; treat higher backup resolutions as explicit internal-only behavior
- Saved-file policy: keep the raw upstream PNG as the primary output file; any resize must be a separate derived copy, never an in-place overwrite
- Auth: `Authorization: Bearer <FHL API Key>`
- Responses code is retained only for internal diagnostics and is not a user-facing FHL route
- Worker routing rule: single task = single worker; multiple independent tasks = many workers when available
- Workflow batch edit: generic fixed refs + variable item ref + user templates. Do not assume product type.
- Workflow reliability: resume existing PNG outputs, auto repair missing outputs, and write `manifest.json`, `summary.csv`, `failures.json`, and `sessions.json`.
- Green-screen processor: `scripts/green_screen_processor.py`, using Codex bundled Python with Pillow and NumPy when available.

## Verification

After changing the script or FHL contract, run:

```powershell
node --check "$HOME\plugins\fhl-image-gen\scripts\generate.mjs"
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --help
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --get-config
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --list-workers
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --resolve-size --aspect 9:16
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --resolve-size --quality 4K --aspect 9:16
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --self-test-adaptive
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --self-test-workflow
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --self-test-v030
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --workflow-batch-edit --fixed-ref "<人物参考图.png>" --item-dir "<产品图目录>" --preset nail-tryon --limit 10 --concurrency 10 --aspect 9:16 --dry-run
node "$HOME\plugins\fhl-image-gen\scripts\generate.mjs" --nail-stress-test --persona "<人物参考图.png>" --product-dir "<产品图目录>" --limit 100 --concurrency 10 --dry-run
```

When real generation or edit requests succeed, always show the successful saved images in Codex immediately with absolute-path Markdown image tags.

## Limits

- Quick same-prompt generation: 1 to 9 images
- Continuous generation: `--repeat 1..50`
- Request quality: default 2K; explicit 4K user requests use `--quality 4K`
- Default saved output: raw upstream PNG
- Edit variations: 1 to 4 images
- Batch prompts: up to 20
- Batch edit source images: up to 10
- Edit concurrency: 10-worker concurrency is validated for single-reference edits only
- Combined multi-reference edit: recommended `1..5` references; `6..10` is experimental/heavy; 2+ reference combined edits should use low concurrency or sequential runs
- Workflow batch edit default limit: first 100 item images unless `--limit` is provided
- Workflow repair passes: default 2, configurable with `--repair-passes 0..5` or disabled with `--no-repair`
- Worker count: 1 to 10
- Worker pool concurrency: 1 to 10
- Generation timeout: 180 seconds
- Edit timeout: 180 seconds


