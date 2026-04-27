#!/bin/bash

# Authenticate sudo first for perf profiling
echo "Please enter your password to allow perf to capture hardware stats."
sudo -v

# Keep-alive: update existing sudo time stamp every 60 seconds
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

echo "Compiling full_bench.c..."
gcc -O3 -o full_bench full_bench.c -pthread

# Create a dedicated folder for this specific run
DIR="MCS_HIGH_WORKLOAD_RESULT"
mkdir -p "$DIR"

echo "=========================================================="
echo "🎯 Running MCS Lock (16 Threads, High Workload)..."
echo "=========================================================="

# Parameters being passed:
# test_type=1 (Lock)
# mode=0      (Shared)
# op_type=3   (MCS)
# workload=2  (High Workload)
# padding=0   (Packed)
# threads=16

# 1. Capture Throughput (Saves raw CSV output)
./full_bench 1 0 3 2 0 16 > "$DIR/throughput.csv"
echo "✅ Throughput saved to $DIR/throughput.csv"

# 2. Capture Hardware Efficiency (perf stat)
# We capture cycles, instructions, cache-misses, and context-switches
sudo perf stat -e cycles,instructions,cache-misses,context-switches \
    -o "$DIR/perf_stats.txt" \
    ./full_bench 1 0 3 2 0 16 > /dev/null 2>&1
echo "✅ Hardware metrics saved to $DIR/perf_stats.txt"

echo "=========================================================="
echo "Done! Check the '$DIR' folder for your results."
