# Vellum — implementation & validation record

## Baselines

- Blood 0.0.26, ARM64 Linux. `package.lock` pins the library graph. Native UI is `ui.app`, not a web view.
- Apple M5 Pro, 15 CPUs, Vulkan 1.4, Mesa Borealis 27.0.0-devel `2529224ca8`, subgroup 32, cooperative matrices and BF16. The GPU and CPU share physical memory. The maximum storage buffer range reported here is 2,147,483,632 bytes.
- [Lily](https://github.com/aurora-silicon/aurora-lily/tree/c5ab7a9abb571550fd8fcc6080c10a7b2b42dc5c): `docs/mistral-embed.md`, `src/kernels/vulkan/{matmul.glsl,mistral_embed_attn_mu.comp,qwen_gguf_cmat_bf16.comp}`. Relevant constraints: 16×16 matrix fragments, 32-lane register layout, 32-bit offsets, vector loads, FP32 reductions and online softmax, not the language-model decode benchmarks. No Lily library or server at runtime.
- [Diffusers](https://github.com/huggingface/diffusers/tree/360dfa0a2bbb7407fe7aaa6a7c4d9df50d8e7a1a/src/diffusers): `pipeline_qwenimage21`, `transformer_qwenimage21`, `autoencoder_kl_qwenimage21`, FlowMatchEulerDiscreteScheduler. [Transformers](https://github.com/huggingface/transformers/tree/bca8e2bce57fcb10b418a54c37b8585d35449c16/src/transformers/models/qwen3_vl) for Qwen3-VL. [GGML](https://github.com/ggml-org/llama.cpp/tree/2836c22f36f803f83b7bf6804f52f3d8ace96562/ggml/src) for block layouts. These are comparison sources, not linked dependencies.

## Checkpoints

| Publisher | Revision | Role |
| --- | --- | --- |
| Qwen/Qwen-Image-2.1 | `d26bb61231c349cf6b7896fa83353113880e1ba3` | 40 steps, dynamic shift, terminal stretch |
| Qwen/Qwen-Image-2.1-Turbo | `fc13ba1986fcb905854dc8de2f52eee395f49b5b` | 8 saved sigmas, static shift |
| unsloth/Qwen-Image-2.1-GGUF | `2c31ccd392b367a6637841a143813320a02dff55` | transformer only |
| unsloth/Qwen-Image-2.1-Turbo-GGUF | `bd53e520a64472adaff780da0b2f2d7eb1605e30` | transformer only |

## Validation ledger

### Accuracy and coverage

Release gates on this machine: `make check` passed with zero lint findings; `make install` built the native executable and validated the desktop entry. `make test` passed 73 tests and `blood test --engine native src/tokenizer/tokenizer_tests.blood --tag models` passed two additional checkpoint-based tests. The installed launcher was opened through GIO and the live Cancel control stopped a reference encode, returning to the editor.

| Check | Result |
| --- | --- |
| Release directory audit | Each of the 24 published GGUF headers produced the same 297 logical parameter names as the official transformer index. The fused `gate_up` splits into gate then projection. Both 4096-element example rows in Turbo F16 matched the original BF16 data. |
| Quantization | The union of disk types is F32, F16, BF16, Q8_0 and Q2_K through Q6_K. Compared 20,992 host-decoded values with GGML; compared GPU expansions against the host across all nine types. |
| Text processor | Matched 82,348 token IDs in 382 differential cases with Hugging Face tokenizers. Cases included Unicode, whitespace, special tokens, reference order and typography. |
| Qwen3-VL | Small real-weight attention probe versus Torch: relative error below 0.5%. System prefix length 14; the hidden state is taken before the final RMS normalization. |
| DiT attention | Small block-causal GPU case versus FP64: relative L2 0.000574. A 32-layer, two-reference Turbo Q4_K_M probe matched with and without prefix reuse. A separate two-step case had byte-identical exported latents and PNGs. |
| Original Turbo BF16 | All 32 layers on a 4×4 latent, 12 precomputed context tokens, CPU seed 42 and t=1. Velocity cosine 0.997949, relative L2 0.064042, next-latent cosine 0.992092 versus Diffusers 0.44.0, Torch 2.16.0. This is a one-step numerical test, not a perceptual metric. |
| VAE | 64×96 vs Diffusers FP32: encoder cosine 0.999999, decoded RGBA mean absolute error 0.182 on a 0–255 scale. Forced overlapping strips matched the unsplit output. |
| Schedules | Seeded Torch CPU BF16 noise samples, Standard 1K and 2K dynamic shift/terminal stretch, saved Turbo sigmas, override precedence and CFG Euler updates exercised. |
| Native UI | GPU-backed Wayland at 540×715, 1280×910 and 1450×960. Verified the launcher, editing canvas, brush/circle/mask tools, history restore, model selection, checkerboard preview and an actual desktop generation. A second worker was refused while the workspace was busy. |

Visual runs used Q4_K_M for both variants with shared official Turbo encoder and VAE weights. Standard generated a transparent folded-paper fox in 40 steps. Turbo created the landscape in the README, turned the official yacht sketch into a red vessel, extracted the yacht over transparency, recolored the fox, and combined both objects in a single scene. The 640×640 typography sample rendered both requested words, **BLOOD** and **NATIVE**. A separate two-step, ten-input run exercised the full reference count at a reduced reference area; its output is not a quality sample.

### Performance and memory

#### M5 Pro optimization pass

**Same 2048×2048 Turbo render: 386.56 → 148.69 s (2.60×, 61.5% less time).** Seed 42, Q4_K_M, eight checkpoint sigmas, prefix cache enabled, same 58-token prompt embedding file. Only the output path was changed. One full run per build, timed from request processing through PNG save; not a cold text-to-image or thermal endurance benchmark.

| Stage | Original | Optimized |
| --- | ---: | ---: |
| Conditioning (read saved embeddings; no TE pass) | 2.95 ms | 0.45 ms |
| DiT, eight steps | 375.30 s | 141.58 s |
| Mean DiT step | 46.91 s | 17.70 s |
| VAE decode and PNG export | 11.25 s | 7.11 s |

The original run that **created** those embeddings took 7.38 s for prompt conditioning, not included in either 2K timing. No reference images were encoded. The optimized worker took 148.75 s wall time including startup and peaked at 10.96 GiB process RSS. All 1,048,576 latent values and every output channel matched. Both files were byte-identical to their respective baselines:

- PNG SHA-256: `2cc4ede5e7629dcc3cf95cc2d801bcb108e48c236c4ea7ca4aaf4d51fcd37532`
- Packed latent Safetensors SHA-256: `fcff79f584b1aaab5eaecb1430446d79ec7363a50ceb7122b42b104e36ed4768`

`build/vellum --bench-dit weights/Qwen-Image-2.1-Turbo-GGUF/qwen-image-2.1-turbo-Q4_K_M.gguf` measured 534.89 ms per full 16,442-token block (534.22–536.74 ms), or 21.66 effective TFLOP/s counting the dense products and the two attention products. This includes weight uploads and fences on a warm device. It is not a whole-image estimate.

| Isolated operation | Before | After |
| --- | ---: | ---: |
| 1,024 queries × 16,442 keys, 32 heads of 128, GPU kernel | 28.40 ms | 13.41 ms |
| Prepacked GEMM M=N=K=4,096 | 7.82 ms | 5.50 ms |
| Prepacked gated branch M=4,096, N=12,288, K=4,096 | 22.72 ms | 16.21 ms |
| Prepacked contraction M=N=4,096, K=12,288 | 29.89 ms | 17.21 ms |
| Three decoder residual blocks, 512×160, 288→144 channels | 38.64 ms | 19.91 ms |

- Keep the FP32 residual and intermediate projections in Vulkan buffers across all 32 blocks. Reuse BF16 fragments between projections and transfer only the prefix when necessary. Sequences above 24,576 joint tokens and runs with LoRA use the strip-based implementation for memory bounds and access to unmodified activations.
- The dense kernel computes 32×64 panels per subgroup. The long attention kernel shares K/V tiles across four subgroups and exchanges the probability fragments through registers without changing the order of the online softmax.
- Preserve ARM's rounding order through GPU normalization, rotation and the BF16 conversion. Native regression tests cover reciprocal rounding boundaries, ragged prefix tiles, real mixed-quant prefill and cache replay. In two-step 128², 320² and 224×128 reference-edit comparisons against the previous release, both PNG and latent files were byte-identical.
- Vulkan validation was enabled for 51 affected release tests. The optimized desktop executable passed Blood check, lint, build and desktop entry validation.

#### Earlier measurements

- On the M5 Pro, a 576×576 real VAE case went from 338 to 306 ms for encoding and 945 to 719 ms for decoding after packing norm and SiLU into the convolution inputs. The measured high-water process RSS fell from 2294 to 2180 MiB. The fused and unfused outputs matched.
- `build/vellum --bench` measures upload, preprocessing, compute, fences and readback after one warm-up, then reports the median of five iterations. One release run measured 1227 µs for 512×2048×2048 GEMM, 1346 µs for 1024×8×128 attention and 1171 µs for 128²×144 3×3 convolution. Clocks, other GPU workloads and memory pressure materially affect these numbers.
- The 704×448 eight-step two-reference run (384 reference level) took 29.47 s: 6.33 s prompt/vision conditioning, 0.48 s reference encoding, 4.68 s first step, about 2.47 s per later step, 0.65 s decoding and PNG. Cold-cache or memory-constrained runs can take substantially longer.
- **2048×2048 Turbo Q4_K_M**, seed 42, saved eight sigmas and precomputed text embeddings: 386.56 s, including 11.25 s for decoding and writing the PNG. Denoising steps ranged from 45.05 to 50.80 s. Sampled during denoising: high-water RSS 7,144,160 KiB, process swap 0 KiB. This is not a measurement of cold text encoding or whole-run peak memory. The output was verified as a 2048×2048 RGBA PNG with a `[1, 16384, 64]` latent; the two requested words were legible.
- Native BF16 matrix fragments are packed once per projection and accumulated in FP32. Attention keeps only small probability tiles; packed keys/values survive query strips. Long sequences group whole heads rather than splitting the softmax. CPU tasks prefetch one layer, and after conditioning the worker asks Linux to retire the encoder's file pages instead of swapping hot activations. It does not change global VM settings.
- Each guidance branch has up to 2.5 GiB for BF16 prefix KV. Larger prefixes use unlinked temporary storage if at least 8 GiB would remain free; otherwise they are recomputed. File mappings and GPU allocations share memory with the desktop. Peak RSS is not total device usage.

### Scope and limits

The code targets the published 2.1/2.1-Turbo architecture, not arbitrary future checkpoints. It accepts all seven recommended native aspect presets and custom 32-pixel grids, with local safeguards of 32 Mi pixels, 65,536 per side, 200,000 joint tokens, ten references including masks, and a 4096 maximum reference level. Each resized reference must have 65,536–16,777,216 pixels and aspect ≤200:1. Large combinations can still exceed available resources. Avoid mutating mapped inputs.

All 24 GGUF directories were inspected, **not** 24 independent full image runs. The original Standard sharded text encoder and all quantization/resolution/adapter combinations have not been compared end-to-end. FP32 residuals, BF16 operand rounding, quantization and device-specific reductions can give different samples from Python even with identical starting noise. No claim of bitwise parity, guaranteed identity or an exhaustive performance optimum.
