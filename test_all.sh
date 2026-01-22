#!/bin/bash

set -euo pipefail

export SAFE_SIZE=16G

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

# -----------------------------------------------------------------------------
# Print formatted section header
# Arguments:
#   $1 - Section name/title
# -----------------------------------------------------------------------------
function print_section_header() {
    local section_name="$1"
    printf ">> START \e[1;36m%s\e[0m\n\n" "$section_name"
}

# -----------------------------------------------------------------------------
# Run benchmark for a specific filesystem configuration
# Arguments:
#   $1 - Filesystem description
#   $2 - Path to test file
# -----------------------------------------------------------------------------
function run_benchmark() {
    local fs_description="$1"
    local test_file="$2"
    
    print_section_header "$fs_description"
    bash "$SCRIPT_DIR"/test_single_partition.sh "$test_file"
}

# -----------------------------------------------------------------------------
# Main benchmark sequence
# -----------------------------------------------------------------------------

# exFAT serves as a performance baseline
run_benchmark "exfat" "/mnt/p1/test.bin"

# ext4
run_benchmark "ext4" "/mnt/p2/test.bin"

# ext4 with data journaling to prevent data inconsistency during power loss
run_benchmark "ext4 data=journal" "/mnt/p3/test.bin"

# ext4 with dm-integrity to prevent both power-loss and silent bitrot data corruption
run_benchmark "ext4 + dm-integrity" "/mnt/p4/test.bin"

# XFS with dm-integrity for data integrity protection
run_benchmark "xfs + dm-integrity" "/mnt/p5/test.bin"

# BTRFS with built-in integrity features (power-loss protection and bitrot detection)
run_benchmark "btrfs" "/mnt/p6/test.bin"
