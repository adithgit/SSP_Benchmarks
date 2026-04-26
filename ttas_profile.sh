#!/bin/bash

# Authenticate sudo first
echo "Please enter your password for powermetrics profiling. We will keep it alive!"
sudo -v

# Keep-alive: update existing sudo time stamp every 60 seconds
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

echo "Compiling full_bench.c to ttas_worst_case_bench executable..."
clang -O3 -o ttas_worst_case_bench full_bench.c

# Ensure the results directory exists
mkdir -p TTAS_RESULTS/TTAS_WORST_CASE

# --- THE OLD WAY: Record Throughput First ---
echo "Running benchmark to record throughput (the old way)..."
./ttas_worst_case_bench > TTAS_RESULTS/TTAS_WORST_CASE/ttas_worst_case.csv
echo "✅ Throughput saved to TTAS_RESULTS/TTAS_WORST_CASE/ttas_worst_case.csv!"

# --- THE INSTRUMENTS WAY: Monitor for Traces & Powermetrics ---
echo "=========================================================="
echo "🎯 READY! Please open Apple Instruments now."
echo "1. Set target to: ./ttas_worst_case_bench"
echo "2. Add both Time Profiler and CPU Counters"
echo "3. Hit Record in Instruments!"
echo "=========================================================="
echo "Waiting for ttas_worst_case_bench to launch from Instruments..."

# Wait until ttas_worst_case_bench process starts
while ! pgrep -x "ttas_worst_case_bench" > /dev/null; do
    sleep 0.5
done

echo "✅ ttas_worst_case_bench detected! Recording powermetrics and vm_stat in background..."

# Start memory stats in the background
vm_stat 1 > TTAS_RESULTS/TTAS_WORST_CASE/TTAS_MEMORY.txt &
VM_PID=$!

# Start powermetrics in the background (using sudo)
sudo powermetrics --samplers tasks -i 1000 > TTAS_RESULTS/TTAS_WORST_CASE/TTAS_POWERMETRICS.txt &
PM_PID=$!

# Wait until ttas_worst_case_bench process stops
while pgrep -x "ttas_worst_case_bench" > /dev/null; do
    sleep 0.5
done

echo "🛑 ttas_worst_case_bench finished! Stopping profilers..."
kill $VM_PID
sudo kill $PM_PID

echo "Done! Powermetrics and Memory logs are saved in TTAS_RESULTS/TTAS_WORST_CASE."
