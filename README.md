# ragf-fpga

Verilog, generator and test code for a streaming Clenshaw graph filter on the AMD Xilinx Zynq-7000 XC7Z020 SoC (PYNQ-Z2 board).

This is a private working copy. **No license is set.** Without a license, nobody else has permission to use, copy or change the code.

## Folders

| Folder | Content |
|---|---|
| `hw/ragfgen/` | Generator: from a filter strength and an allowed error to a filter circuit in Verilog. `ragfgen.py` (search and Verilog writer), `certify.py` (error bounds), `rg_core.v` (the circuit), `verify.py` and `tb.cpp` (tests), Vivado scripts. |
| `hw/ragfgen/circuits/` | Generated 1920x1080 circuits with their reports as JSON. Each folder holds the `rg_core.v` that belongs to it. `luma4`, `colour2`, `mu1_max1`, `mu1_max4` and `mu6_rms1` come from an earlier version of the generator. |
| `hw/rtl_half/` | The hand-written ten-stage denoiser (4 + 4 luminance stages, 2 colour stages). |
| `hw/half/` | Its test bench, test-vector scripts, and Vivado scripts for build, netlist simulation, delay simulation and power. |
| `hw/rtl_gen/`, `hw/half_gen/` | The same denoiser with filters written by the generator, and its scripts. |
| `hw/rtl_v5/`, `hw/v5/` | The earlier 16-stage denoiser and its scripts. |
| `hw/pynq_half/`, `hw/pynq_v5/` | Python drivers and board tests for the two denoisers. |
| `sim/` | Independent Verilator test benches and block-RAM models. `tb10.cpp` is for `rtl_half`, all others are for `rtl_v5`. |
| `asic/` | Yosys scripts for the ASIC area estimate and the memory count. |
| `analysis/` | Numerical check of the rounding error bound. |
| `ragf-model/` | First reference model and one-stage Verilog, with small tests on scikit-image pictures. |

## Requirements

- Python 3 with `numpy`, `scipy`, `pillow`; `scikit-image` for `ragf-model/`; `torch` for the test-vector scripts
- Verilator (tested with 5.020), Icarus Verilog, Yosys for `asic/`
- Vivado 2024.2 for builds: `export XILINX_VIVADO=<folder of Vivado 2024.2>`

The shell scripts find the repository themselves. Results go to `hw/build/`, which Git ignores.

## Quick start

    cd hw/ragfgen
    python3 ragfgen.py --mu 1 --error 1 --width 48 --height 40 --name my_filter --out my_filter
    python3 verify.py my_filter/my_filter.json --rtl     # compares the Verilog with the exact integer model
    python3 check_proof.py                               # certified gains against explicit matrices
    python3 output_word_test.py                          # an input that needs the full output word

`--name` becomes the Verilog module name, so do not use a Verilog keyword such as `small`.

Options of the generator:

| Option | Meaning |
|---|---|
| `--mu` or `--rho` | Filter strength. `--mu` is moved to the nearest strength the circuit can have. |
| `--error`, `--norm` | Allowed error in grey levels: `max` for every pixel, `rms` for each whole image. |
| `--reference` | `ideal`: against the exact least-squares filter. `order --stages K`: against the exact K-stage filter. |
| `--words` | State word: `proven` (default), `interval`, or a number of bits. A number below the proven one has no guarantee. |

Generated against hand-written denoiser, in lockstep:

    cd hw/half_gen && bash lock.sh 160 80 6

Netlist test of a generated circuit: `python3 netlist_vectors.py circuits/<name>/<name>.json` writes the test bench and the vectors, `netlist.tcl` writes the netlists.

Vivado build of one circuit:

    vivado -mode batch -source build2.tcl -tclargs circuits/mu1_max1 mu1_max1 7.0

For `sim/`, copy its files and the Verilog of `hw/rtl_v5/` into one folder. `conv.py` expects the reference images in `golden/`, `one.sh` and `oneb.sh` expect `net5_lolv2.bin` beside them.
For `asic/m.sh` and `s.sh`, call them from `asic/` with width and height. `s.sh` also needs `LIB`, the full path of the Nangate 45 nm library file.

## What was tested in this copy

Run on 29 December 2026 with Verilator 5.020 and Icarus Verilog:

- Quick start: all pass, 0 of 138,240 pixels wrong with and without pauses.
- `lock.sh 160 80 6`: no difference inside images.
- `rtl_v5` at 600x400 with the reference images: 0 wrong pixels, with and without pauses.
- The three denoisers pass the Verilator lint for errors.
- `pe_vectors.py` in `ragf-model/` prints one mismatch. It is the simulator's closing message read as a number, not a circuit error.

The Vivado, Yosys and board scripts were not run after their paths were made general. Only the syntax of the shell and Python files was checked.

## What is missing

These files are on the workstation and are not in this repository:

- Training code of the table networks and the exact PyTorch model (`ragf-model/step4` to `step15`: `int_model.py`, `cpu_model.py`, `tabs.py`, `transport.py`, `onepass.py`, `bank_make.py`). `vec_axis.py`, `vec_auto.py`, `vm.py`, `banklib.py`, `newnet.py`, `gen_rom.py` and the export scripts need them. So `hw/half/sim.sh` and `netsims.sh` cannot make their test vectors yet.
- Scripts that score image quality and run the comparison filters.
- Board test script of the single generated filters.
- `l2.py`, the helper of the certificate for the 8-stage pass. The certificate script is left out with it.

These are left out on purpose: trained numbers (`*.bin`), stored tables, bitstreams, reference images, datasets, tool reports, and code of other authors.
