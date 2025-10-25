#!/bin/bash

# Copyright © 2019-2023
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# Synthesis script for Lattice ECP5 FPGAs using Yosys
# Requires: yosys, nextpnr-ecp5, prjtrellis

# exit when any command fails
set -e

source=""
top_level=""
device="85k"
freq="25"
dir_list=()
inc_args=""
macro_args=""
no_warnings=1

declare -a excluded_warnings=("Resizing cell port")

is_excluded_warning() {
    local warning_text="$1"
    for exclusion in "${excluded_warnings[@]}"; do
        if [[ "$warning_text" == *"$exclusion"* ]]; then
            return $no_warnings
        fi
    done
    return 1
}

checkErrors()
{
    log_file="$1"
    if grep -q "ERROR: " "$log_file"; then
        echo "Error: found errors during synthesis!"
        exit 1
    fi

    count=0
    while IFS= read -r line; do
        if [[ "$line" == *"Warning:"* ]]; then
            warning_text="${line#Warning: }"
            if ! is_excluded_warning "$warning_text"; then
                count=$(expr $count + 1)
            fi
        fi
    done < $log_file

    if [ "$count" -ne 0 ]; then
        echo "Warning: found $count unexpected warnings during synthesis!"
        # Don't exit on warnings for ECP5, just report them
    fi
}

usage() { echo "$0 usage:" && grep " .)\ #" $0; exit 0; }
[ $# -eq 0 ] && usage
while getopts "s:t:d:f:I:D:Wh" arg; do
    case $arg in
    s) # source
        source=${OPTARG}
        ;;
    t) # top-level
        top_level=${OPTARG}
        ;;
    d) # ECP5 device (25k, 45k, 85k)
        device=${OPTARG}
        ;;
    f) # target frequency in MHz
        freq=${OPTARG}
        ;;
    I) # include directory
        dir_list+=(${OPTARG})
        inc_args="$inc_args -I${OPTARG}"
        ;;
    D) # macro definition
        macro_args="$macro_args -D${OPTARG}"
        ;;
    W) # allow warnings
        no_warnings=0
        ;;
    h | *)
      usage
      exit 0
      ;;
  esac
done

echo "ECP5 Synthesis Configuration:"
echo "  Top Module: $top_level"
echo "  Device: LFE5UM-$device"
echo "  Target Freq: ${freq}MHz"
echo ""

{
    # read design sources
    for dir in "${dir_list[@]}"
    do
        for file in $(find $dir -maxdepth 1 -name '*.v' -o -name '*.sv' -type f)
        do
            echo "read_verilog -defer -nolatches $macro_args $inc_args -sv $file"
        done
    done
    if [ -n "$source" ]; then
        echo "read_verilog -defer -nolatches $macro_args $inc_args -sv $source"
    fi

    # elaborate design
    echo "hierarchy -top $top_level"
    echo "hierarchy -check"

    # High-level synthesis
    echo "proc"
    echo "flatten"
    echo "tribuf -logic"
    echo "deminout"

    # Technology mapping optimizations
    echo "synth_ecp5 -top $top_level -json synth.json -abc9"

    # Generate statistics
    echo "stat"
    echo "check"
} > synth_ecp5.ys

echo "Running Yosys synthesis..."
yosys -l yosys.log -s synth_ecp5.ys

checkErrors yosys.log

echo ""
echo "Synthesis completed successfully!"
echo "Output: synth.json"
