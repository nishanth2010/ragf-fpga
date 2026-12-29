#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw
# make.sh W H : write the two filters of the ten-stage denoiser with ragfgen, with the free choices fixed to those of the circuit tested on the board
H=$HW; O=$H/rtl_gen/$1x$2; P=python3; mkdir -p $O; cd $H/ragfgen
$P ragfgen.py --rho 3/4 --stages 4 --reference order --norm rms --error 0.86 --fraction-bits 0 --guard-bits 3 --scale-bits 12 --cut 3 --out-bits 0 0 --width $1 --height $2 --name gen_luma --out $O > /dev/null
$P ragfgen.py --rho 1/2 --stages 2 --reference order --norm rms --error 0.38 --range -255 255 --fraction-bits 0 --guard-bits 3 --scale-bits 16 --cut 2 --out-bits 2 2 --no-clip --channels 2 --gap 30 --width $(($1/4)) --height $(($2/4)) --name gen_colour --out $O > /dev/null
rm -f $O/rg_core.v; ls $O
