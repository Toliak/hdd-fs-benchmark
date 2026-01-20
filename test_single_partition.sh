#!/bin/bash

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Error: This script must be run as root." >&2
    exit 1
fi

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <target_device>"
    exit 1
fi

TARGET_DEVICE="$1"
SAFE_SIZE="${SAFE_SIZE:-20G}"
TIMESTAMP=$(date --iso-8601=seconds)

# -----------------------------------------------------------------------------
# Run FIO benchmark with specified parameters
# 
# Parameters (passed as environment variables):
#   TYPE        - I/O pattern (read, write, randread, etc.)
#   BLOCK_SIZE  - I/O block size
#   QUEUE_DEPTH - I/O queue depth
#                 (the number of pending I/O requests waiting to 
#                  be processed by a storage device)
#   THREADS     - Number of parallel threads
#   TEST_NAME   - Name of the test
# 
# Notes:
#   - ioengine=libaio   : Enables async parallel operations
#   - direct=1          : Bypasses RAM buffering for accurate disk measurement
#   - runtime=1200      : 20 minute test duration
#   - group_reporting   : Provides consolidated statistics for all threads
# -----------------------------------------------------------------------------
function run_fio_benchmark() {
    printf "\n──────────────────────────────────────────\n"
    printf "FIO benchmark \e[36m%s\e[0m for target \e[36m%s\e[0m\n\n" \
        "$TEST_NAME" "$TARGET_DEVICE"

    fio \
        --filename="$TARGET_DEVICE" \
        --rw="$TYPE" \
        --bs="$BLOCK_SIZE" \
        --size="$SAFE_SIZE" \
        --iodepth="$QUEUE_DEPTH" \
        --ioengine=libaio \
        --direct=1 \
        --runtime=1200 \
        --numjobs="$THREADS" \
        --group_reporting \
        --name="$TEST_NAME"
}


# -----------------------------------------------------------------------------
# Sequential read/write tests (1 thread, 1M blocks)
# -----------------------------------------------------------------------------
TYPE="read"       BLOCK_SIZE="1M" QUEUE_DEPTH="64" THREADS="1" \
    TEST_NAME="${TIMESTAMP}-read" \
    run_fio_benchmark

TYPE="write"      BLOCK_SIZE="1M" QUEUE_DEPTH="64" THREADS="1" \
    TEST_NAME="${TIMESTAMP}-write" \
    run_fio_benchmark

# -----------------------------------------------------------------------------
# Random I/O tests (4 threads, 4k blocks)
# -----------------------------------------------------------------------------
TYPE="randread"   BLOCK_SIZE="4k" QUEUE_DEPTH="256" THREADS="4" \
    TEST_NAME="${TIMESTAMP}-randread" \
    run_fio_benchmark

TYPE="randwrite"  BLOCK_SIZE="4k" QUEUE_DEPTH="256" THREADS="4" \
    TEST_NAME="${TIMESTAMP}-randwrite" \
    run_fio_benchmark

TYPE="randrw"     BLOCK_SIZE="4k" QUEUE_DEPTH="256" THREADS="4" \
    TEST_NAME="${TIMESTAMP}-randrw" \
    run_fio_benchmark
