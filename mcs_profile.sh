#!/bin/bash

# Authenticate sudo first
echo "Please enter your password for powermetrics profiling. We will keep it alive!"
sudo -v

# Keep-alive: update existing sudo time stamp every 60 seconds
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

echo "Compiling full_bench.c to mcs_realistic_worst_bench executable..."
clang -O3 -o mcs_realistic_worst_bench full_bench.c

# Ensure the results directory exists
mkdir -p MCS_RESULTS/MCS_REALISTIC_WORST_CASE

# --- THE OLD WAY: Record Throughput First ---
echo "Running benchmark to record throughput (the old way)..."
./mcs_realistic_worst_bench > MCS_RESULTS/MCS_REALISTIC_WORST_CASE/mcs_realistic_worst.csv
echo "✅ Throughput saved to MCS_RESULTS/MCS_REALISTIC_WORST_CASE/mcs_realistic_worst.csv!"

# --- THE INSTRUMENTS WAY: Monitor for Traces & Powermetrics ---
echo "=========================================================="
echo "🎯 READY! Please open Apple Instruments now."
echo "1. Set target to: ./mcs_realistic_worst_bench"
echo "2. Add both Time Profiler and CPU Counters"
echo "3. Hit Record in Instruments!"
echo "=========================================================="
echo "Waiting for mcs_realistic_worst_bench to launch from Instruments..."

# Wait until mcs_realistic_worst_bench process starts
while ! pgrep -x "mcs_realistic_worst_bench" > /dev/null; do
    sleep 0.5
done

echo "✅ mcs_realistic_worst_bench detected! Recording powermetrics and vm_stat in background..."

# Start memory stats in the background
vm_stat 1 > MCS_RESULTS/MCS_REALISTIC_WORST_CASE/MCS_MEMORY.txt &
VM_PID=$!

# Start powermetrics in the background (using sudo)
sudo powermetrics --samplers tasks -i 1000 > MCS_RESULTS/MCS_REALISTIC_WORST_CASE/MCS_POWERMETRICS.txt &
PM_PID=$!

# Wait until mcs_realistic_worst_bench process stops
while pgrep -x "mcs_realistic_worst_bench" > /dev/null; do
    sleep 0.5
done

echo "🛑 mcs_realistic_worst_bench finished! Stopping profilers..."
kill $VM_PID
sudo kill $PM_PID

echo "Done! Powermetrics and Memory logs are saved in MCS_RESULTS/MCS_REALISTIC_WORST_CASE."
