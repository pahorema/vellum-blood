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

Model cards, component configs, precision variants and shard inventories reviewed. A directory inventory is not an inference test. Keep measured results separate from implementation coverage; use the local release revisions above when comparing numerical behavior.
