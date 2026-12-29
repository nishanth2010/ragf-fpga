#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw
R=$HW/ragfgen; $R/route.sh mu1_rms1_explore "--mu 1 --error 1 --norm rms" $R/build_explore.tcl
