# Vellum

A local image studio for **Qwen-Image-2.1** and **Qwen-Image-2.1-Turbo**, targeting an Apple M5 Pro on Aurora Silicon Linux. The window, tokenizer, checkpoint readers, model graph, scheduler, sampler and Vulkan host are written in [Blood](https://blood-lang.org/). Blood generates specialized GLSL compute kernels at runtime; shaderc compiles them to SPIR-V for Mesa Borealis. No model server, Python runtime, CUDA, Torch, Diffusers, GGML runtime, or other inference engine is used by the app.

![Vellum editing a reference image, with the prompt dock below the picture and past renders on the left](assets/studio.png)

**Research and evaluation only for the published Qwen weights.** Read [QWEN-LICENSE](QWEN-LICENSE) and [Notice](Notice) before downloading. Commercial use of the models requires a separate license. This is an independent implementation, not a Qwen product. Weights, prompts, local gallery records and private inputs are not part of this checkout.

## Build and launch

Requirements: ARM64 Linux, Blood **0.0.26**, Clang 19 or newer, Make, Git, curl, unzip, sha256sum, Bubblewrap, the Vulkan loader, `libshaderc_shared`, and the usual [Blood UI Linux](https://github.com/anomalyco/blood/tree/v0.0.26/pkg/ui) development libraries (Wayland, XCB, xkbcommon, HarfBuzz, FreeType, Fontconfig). Install `desktop-file-utils` for launcher integration. The inference device must expose Apple 32-lane subgroups, BF16 and FP16 16×16×16 cooperative matrix multiplication with FP32 accumulation. This is **not** a generic Vulkan or macOS build.

```sh
make
make run
# Optional: add Vellum to your desktop's application launcher
make install
```

Use `make`, not an unconfigured `blood build`: Blood UI can otherwise compile without a working Linux renderer. The Makefile verifies the upstream ARM64 wgpu-native 29.0.1.1 SDK, sets the SDK instance flag for Borealis's zero Vulkan conformance version, and exposes the headers and library under `/usr/local` **only in the build namespace**. No root install. The launcher and SDK search path point into this checkout; rebuild and reinstall if you move it. The renderer is for the window only; inference uses Vulkan directly.

## Install local models

The **Model** panel accepts arbitrary local paths. Standard and Turbo share `weights/shared/processor/`, `weights/shared/text_encoder/` and `weights/shared/vae/`. Only the diffusion transformer and sampling schedule change when you switch variants. The default combination (Q4_K_M transformer and original Safetensors encoder) is about **22.4 GB** on disk.

For example, with the [Hugging Face CLI](https://huggingface.co/docs/huggingface_hub/guides/cli) outside the application:

```sh
hf download Qwen/Qwen-Image-2.1-Turbo \
  --revision fc13ba1986fcb905854dc8de2f52eee395f49b5b \
  --include 'processor/*' 'text_encoder/*' 'vae/*' 'LICENSE' \
  --local-dir weights/shared
hf download unsloth/Qwen-Image-2.1-Turbo-GGUF qwen-image-2.1-turbo-Q4_K_M.gguf \
  --revision bd53e520a64472adaff780da0b2f2d7eb1605e30 \
  --local-dir weights/Qwen-Image-2.1-Turbo-GGUF
hf download unsloth/Qwen-Image-2.1-GGUF qwen-image-2.1-Q4_K_M.gguf \
  --revision 2c31ccd392b367a6637841a143813320a02dff55 \
  --local-dir weights/Qwen-Image-2.1-GGUF
```

For an existing Turbo installation, move `processor/`, `text_encoder/` and `vae/` into `weights/shared/` with the app idle. Set **Shared folder** (`model` in saved requests) to that root. For original Safetensors transformers, download `transformer/*` into the matching **variant** directory below. An empty `transformer` selects that variant's folder. Keep each shard index and **all** its shards together. Do not edit or replace mapped files while a render is running.

| Publisher | Transformer location |
| --- | --- |
| [Standard](https://huggingface.co/Qwen/Qwen-Image-2.1) | `weights/Qwen-Image-2.1/transformer/` |
| [Turbo](https://huggingface.co/Qwen/Qwen-Image-2.1-Turbo) | `weights/Qwen-Image-2.1-Turbo/transformer/` |
| [Standard GGUF](https://huggingface.co/unsloth/Qwen-Image-2.1-GGUF) | `weights/Qwen-Image-2.1-GGUF/qwen-image-2.1-<type>.gguf` |
| [Turbo GGUF](https://huggingface.co/unsloth/Qwen-Image-2.1-Turbo-GGUF) | `weights/Qwen-Image-2.1-Turbo-GGUF/qwen-image-2.1-turbo-<type>.gguf` |

Both Unsloth releases: `F16`, `Q2_K`, `Q3_K_S`, `Q3_K_M`, `Q3_K_XL`, `Q4_K_S`, `Q4_K_M`, `Q5_K_S`, `Q5_K_M`, `Q6_K`, `Q6_K_XL`, `Q8_0`. A **green dot** in the Model panel means the file is present, not that it has been verified. Standard and Turbo have different weights and sampling schedules; select the correct variant when using custom paths.

### GGUF text encoder

Select a **Qwen3-VL 8B text encoder** independently of the transformer. For example, from [mradermacher/Qwen-3-VL-8B-Instruct-heretic-GGUF](https://huggingface.co/mradermacher/Qwen-3-VL-8B-Instruct-heretic-GGUF/tree/main):

```sh
hf download mradermacher/Qwen-3-VL-8B-Instruct-heretic-GGUF \
  Qwen-3-VL-8B-Instruct-heretic.Q4_K_M.gguf Qwen-3-VL-8B-Instruct-heretic.mmproj-Q8_0.gguf \
  --revision 478a127558c1a1f332dbd69cf583e9c74ce8f5ef \
  --local-dir weights/shared/text_encoder
```

In **Model**, choose the main GGUF for **Text encoder** and the `mmproj` file for **Vision encoder**. Equivalently, set these fields in a render request:

```json
{
  "model": "weights/shared",
  "text_encoder": "weights/shared/text_encoder/Qwen-3-VL-8B-Instruct-heretic.Q4_K_M.gguf",
  "mmproj": "weights/shared/text_encoder/Qwen-3-VL-8B-Instruct-heretic.mmproj-Q8_0.gguf"
}
```

- An empty `text_encoder` uses the shared `text_encoder/` Safetensors directory. A GGUF replaces the language tower, not the tokenizer or VAE. Keep the image model's `processor/tokenizer.json` and `vae/` even for a GGUF-only encoder installation.
- Text-only prompts do not load vision weights. For reference images, use the matching Q8_0 or F16 `mmproj`, or leave `mmproj` empty to use the selected encoder's built-in vision tower or the shared Safetensors tower. With both GGUF files you can omit the original encoder download.
- Supported Qwen3-VL 8B GGUF tensor types: F32, F16, BF16, Q8_0, Q2_K through Q6_K and IQ4_XS. The example is a fine-tune, not a numerically identical conversion of the image model's encoder. Other VL sizes and architectures are not interchangeable.

## Work in the studio

Everything starts from the dock under the picture: write the prompt, set the run with the controls below it, press **Generate**. Each control shows its current value and opens its settings right above it. The prompt and the other controls keep working while a panel is open. Past renders stay in the strip on the left; the grid icon above it opens all of them, with search. The room takes its light from whatever picture is open.

- **Prompt** accepts multiline Unicode text and grows as you type. Click one of the four prints on the start page to borrow its prompt: these are sample illustrations, not renders from your checkpoint. The wand adds editable instructions for lettering, style, identity, product preservation, composition, extraction or layer editing. Use quotation marks for exact lettering. These are instructions to the model, not deterministic face locks, vector typography, or a separate segmentation engine.
- **Reference images** are numbered in order above the prompt. Add one to edit it, or combine up to ten; click a thumbnail to view it, hover it to remove it. **Mark up** draws circles and brush marks on a copy. A mask is a separate image, white for edit and black for preserve. Paint it or import a file; non-opaque masks use alpha, opaque masks use luminance. Mask slots count toward ten. Instructions are appended automatically. A mask guides the model; it does not force pixel equality outside the selection.
- **Canvas** provides 512, 1024, 1536 and 2K size levels. Native 2K presets are 2048×2048, 2400×1792, 1792×2400, 2528×1696, 1696×2528, 2752×1536 and 1536×2752. Type other sides in multiples of 32, or swap them. Auto follows the last reference's aspect ratio or makes a square. With references present, **Reference detail** sets their resolution independently. **Transparent background** adds the recommended wording for RGBA output. The VAE reads and writes four channels; only the vision encoder sees references composited over white. Inspect alpha on the checkerboard. PNG retains model-predicted values, including near-zero alpha, without chroma-keying.
- **Model** switches between Turbo and Standard, picks the transformer precision, and holds the transformer, shared folder, text encoder and vision encoder paths. **LoRA** accepts local transformer adapters in Safetensors with A/B, PEFT default or down/up pairs. Add multiple adapters and adjust strengths. Updates are applied at inference without rewriting the base model. The two standalone Qwen prompt-rewriter models are separate releases, not part of these image checkpoints.
- **Model preferences** are saved automatically in `.studio/models.json` for this workspace, including LoRA files and strengths. No render is required. If the file is absent, Vellum starts with the models from the most recent successful render, without restoring its prompt, seed or output path.
- **Tuning** sets the seed, number of images, steps and guidance. **New seed for every run** is on by default; typing a seed, drawing another one or reusing the settings of a past render keeps that seed. Defaults are CFG 1, cached prefix, 40 dynamic-shift steps on Standard, or the checkpoint's fixed eight sigmas on Turbo. Under **Advanced**, explicit decreasing sigmas override either schedule; omit terminal zero. True guidance needs CFG above 1 **and** something in **Keep out of the picture** or negative embeddings. Each CFG branch has a separate prefix. With **Several prompts at once**, separate prompts with `---` on a line by itself. The image count applies per prompt.
- **While rendering**, the folding sheet gives way to a preview after the first step. It updates after every step of each image, alongside the time left. The preview estimates shapes, colors and transparency at low resolution; the final decode replaces it with the full image. You can look at other pictures meanwhile; the finished one opens by itself only if you are still watching it.
- **Past renders** reopen with one click. **Reuse settings** restores the prompt, settings, references and strokes; **Edit this image** makes it a new reference. Keep original input files and output paths available.

| Shortcut | Does |
| --- | --- |
| **Ctrl+Enter** | Generate |
| **Ctrl+O** | Add a reference image |
| **Ctrl+1** to **Ctrl+4** | Canvas, Model, Tuning, Saving |
| **Ctrl+L** | All renders |
| **Ctrl+Plus**, **Ctrl+Minus**, **Ctrl+0** | Zoom in, out, fit |
| **Left**, **Right** | Other images of the same run |
| **Ctrl+Z**, **Ctrl+Shift+Z** | Undo and redo, in the prompt or in markup |
| **F11**, **Esc** | Full screen; leave a panel, markup or picture-only view |

The worker runs in a separate process of the same executable. One render holds the workspace lock; a second render is refused rather than risking memory exhaustion. Cancellation is cooperative between GPU operations. Requests, progress, timings in nanoseconds, logs and gallery records are local to `.studio/`; output defaults to `outputs/`. These may contain sensitive text or images. Vellum does not contact a network service during inference.

## Reproduce a run

```sh
build/vellum --template > request.json
# Edit prompt, model paths, size, seed and output in request.json
build/vellum --render request.json
build/vellum --inspect weights/Qwen-Image-2.1-Turbo/transformer
build/vellum --inspect weights/shared/text_encoder/Qwen-3-VL-8B-Instruct-heretic.Q4_K_M.gguf
build/vellum --bench
build/vellum --bench-dit weights/Qwen-Image-2.1-Turbo-GGUF/qwen-image-2.1-turbo-Q4_K_M.gguf
make check
make test
# With the Standard and shared processor/tokenizer.json files and Turbo Q4_K_M installed:
blood test --engine native src/tokenizer/tokenizer_tests.blood src/gpu/resident_tests.blood --tag models
```

`--bench-dit` measures one full-width 2K denoiser block with local weights, a synthetic 58-token prefix and 16,384 image tokens. It reports the median of three warm runs, including weight transfers, kernel execution and queue waits. Use it to compare hardware or kernel changes without waiting for all 256 blocks. It does not time the text encoder, VAE or a complete image.

Optional Safetensors inputs/exports: `latents` is packed `[1, height/16 * width/16, 64]`, `prompt_embeds` is `[1, tokens, 4096]` **before** the language model's final RMSNorm, and `image_pad_mask` marks reference slots before expansion. Optional `prompt_embeds_mask` removes padding. Exports use FP32 and separate positive and negative files. Initial latents replace the seeded noise; exported latents are **denoised**. The first image uses the chosen output path; subsequent files append `-2`, `-3`, etc. Keep the same checkpoint, precision, dimensions, references, cache policy and schedule when comparing seeds.

See [the validation record](PROGRESS.md) for hardware constraints, measured accuracy, timings and coverage limits. This is targeted research software; numerical equivalence to every reference backend and image quality on every quantization have not been established.
