Reference model and one-stage RTL for the two-level Clenshaw graph smoother.
- ragf_model.py: graph, exact solver, forward / power-basis / Clenshaw evaluators.
- rtl/: pe_clenshaw.v (multiplier-free stage), pe_conventional.v (baseline stage), tb.v.
- tests/: scripts behind each number in the document (preliminary: five scikit-image pictures, not LOL).
  Run e.g. `python3 tests/clenshaw_wordlength.py 0.75 8`. pe_vectors.py is run from rtl/ and writes to /tmp/w.
Added later: conditioned_weights.py (contribution A), adaptive_order.py (B), quality_constrained_bits.py (C), combined_checks.py.
Added after that: finite_order_bound.py (exact finite-order constant, integer recurrence), still_image.py (estimated gain, processed domain), coarse_choices.py (coarse level options, noise-curve calibration).
Added for the PYNQ-Z2: rtl/pe_stage.v (parametrised stage for rho 1/2 to 15/16, saturation and overflow flag, EXT=1 takes edge exponents from ports), rtl/tb_stage.v, tests/stage_vectors.py (bit-exact check, run from rtl/, writes to /tmp/w), tests/board_fit.py (block RAM, DDR3 traffic and time estimates).
Synthesis used Yosys: synth_xilinx -family xc7 -nodsp. No place-and-route has been run.
