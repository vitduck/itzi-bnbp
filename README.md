# Itzi container

[Itzi](https://github.com/ItziModel/itzi) is an open-source hydrologic and hydraulic model for flood simulation. It solves 2D surface flow on a raster grid with a damped partial inertia scheme, couples drainage networks through SWMM (pyswmm), and reads its inputs and writes its results through GRASS GIS. The solver is written in Python, with the compute-heavy loops in Cython kernels parallelized with OpenMP.

This repository holds Singularity build recipes for Itzi v26.6 on x86-64: one baseline image and images with CPU-optimized kernels.

## Approach

Itzi has two compiled parts that depend on the CPU.

| Part | PyPI build | CPU requirement | In these images |
|---|---|---|---|
| numpy | OpenBLAS; baseline plus extra SIMD kernels | x86-64-v2; AVX2 / AVX-512 kernels chosen at run time | PyPI wheel |
| Cython kernels (`flow.pyx`, `rastermetrics.pyx`) | gcc, OpenMP, one instruction set | x86-64-v3 (AVX2, FMA); no AVX-512 | recompiled with Intel oneAPI or AMD AOCC |

**numpy.** The PyPI wheel is compiled for a baseline of x86-64-v2 (SSE4.2, POPCNT) and carries additional AVX2 and AVX-512 kernels for its vectorized functions. At import, numpy reads the CPU features and dispatches each function to the best kernel the CPU supports (`numpy.show_runtime()` lists the choice). Its OpenBLAS is a `DYNAMIC_ARCH` build that likewise selects its kernels for the CPU at run time. Rebuilding numpy adds nothing, so every image uses the PyPI wheel.

`numpy.show_config()` on a Xeon Gold 6226R (Cascade Lake), excerpt:

```
"blas": {
  "name": "scipy-openblas",
  "openblas configuration": "OpenBLAS 0.3.34.237.2  USE64BITINT DYNAMIC_ARCH NO_AFFINITY SkylakeX MAX_THREADS=64"
},
"SIMD Extensions": {
  "baseline": ["X86_V2"],
  "found": ["X86_V3", "X86_V4"],
  "not found": ["AVX512_ICL", "AVX512_SPR"]
}
```

The CPU supports x86-64-v3 and v4, so numpy uses its AVX2 and AVX-512 kernels; the Ice Lake and Sapphire Rapids AVX-512 extensions are absent on this CPU.

**Cython kernels.** The kernels hold the surface flow solver. Cython translates the two modules to C, turning their `prange` loops into OpenMP `parallel for` regions, and a C compiler builds them ahead of time into two Python extension modules for one instruction set, without run-time dispatch:

```
Cython source: flow.pyx, rastermetrics.pyx
  prange loops
        │
        ▼
Cython 3: translate to C
  prange -> omp parallel for
        │
        ▼
C source: flow.c, rastermetrics.c
  OpenMP pragmas
        │
        ▼
C compiler
  PyPI:   gcc -march=x86-64-v3
  images: oneAPI / AOCC, preset flags
        │
        ▼
Python modules: itzi.flow, itzi.rastermetrics
  *.cpython-312-x86_64-linux-gnu.so
```

Itzi's PyPI wheel targets x86-64-v3, so AVX-512 units stay unused on CPUs that have them. The optimized images recompile the kernels from source with the target flags of a preset:

- `-march=x86-64-v3` / `-march=x86-64-v4`: vendor-neutral instruction-set levels; v4 adds AVX-512 (F, BW, CD, DQ, VL). The image runs on any CPU of that level.
- `-mprefer-vector-width=512` (v4 presets): compilers use 256-bit vectors by default even when AVX-512 is available; this requests 512-bit vectors.
- CPU-model flags (`-x<CPU>` for oneAPI, `-march=znver4`/`znver5` for AOCC): instruction set and tuning of one microarchitecture; the image may not run on other CPUs.

`itzi_setup.patch` makes itzi's `setup.py` read its compile and link flags from `ITZI_CFLAGS` and `ITZI_LDFLAGS`; the def files fill them from the preset.

## Dependencies

| Component | Version | Source |
|---|---|---|
| Base image | Ubuntu 24.04, GRASS GIS 8.4.2, GDAL 3.11.4, Python 3.12 | `osgeo/grass-gis:8.4.2-ubuntu`, pinned by digest |
| Itzi | 26.6 | PyPI (baseline), GitHub tag `v26.6` (optimized) |
| numpy | 2.5.5 | PyPI |
| pyswmm | 2.2.0 | PyPI |
| Intel compiler | oneAPI 2026.2 | Intel apt repository |
| AMD compiler | AOCC 6.0.0 | AMD website, downloaded by you |

## Presets

| Preset | Compiler | Target flags | Runs on |
|---|---|---|---|
| `intel-v3` | oneAPI | `-march=x86-64-v3` | any x86-64 CPU with AVX2 |
| `intel-v4` | oneAPI | `-march=x86-64-v4 -mprefer-vector-width=512` | any x86-64 CPU with AVX-512 |
| `intel-clx` | oneAPI | `-xCASCADELAKE -qopt-zmm-usage=high` | Intel Cascade Lake and later |
| `intel-spr` | oneAPI | `-xSAPPHIRERAPIDS -qopt-zmm-usage=high` | Intel Sapphire Rapids and later |
| `intel-gnr` | oneAPI | `-xGRANITERAPIDS -qopt-zmm-usage=high` | Intel Granite Rapids |
| `amd-v3` | AOCC | `-march=x86-64-v3` | any x86-64 CPU with AVX2 |
| `amd-v4` | AOCC | `-march=x86-64-v4 -mprefer-vector-width=512` | any x86-64 CPU with AVX-512 |
| `amd-zen4` | AOCC | `-march=znver4` | AMD Zen 4 |
| `amd-zen5` | AOCC | `-march=znver5` | AMD Zen 5 |

Presets are defined in `variant.sh`, one line each; add a line for another target.

## Build stages

```
./build.sh <preset>
  variant.sh: preset -> def file, compiler flags
        │
        ▼
stage 1: base image + compiler
  intel-*: oneAPI from Intel's apt repository
  amd-*:   AOCC from the local .deb
  build the itzi wheel with the preset's flags
        │ itzi wheel + compiler runtime
        ▼
stage 2: base image
  compiler runtime libraries only
  pip install itzi wheel (numpy from PyPI)
        │
        ▼
itzi_v26.6_<preset>.sif
```

The compiler stays in stage 1; the image carries only its runtime libraries.

## Build

List the presets:

```
./build.sh
```

Build an Intel preset:

```
./build.sh intel-v4
```

Build an AMD preset: download the AOCC Ubuntu package from https://www.amd.com/en/developer/aocc.html, accept AMD's licence, and place the file next to `itzi_aocc.def` (for another version, set `AOCC_DEB` in `itzi_aocc.def`):

```
cp /path/to/aocc-compiler-6.0.0_1_amd64.deb .
./build.sh amd-v4
```

Build the baseline image:

```
singularity build --fakeroot itzi_v26.6.sif itzi.def
```

## License

GPL-2.0-or-later, the same as Itzi; see `LICENSE`. `itzi_setup.patch` modifies Itzi's `setup.py`.
