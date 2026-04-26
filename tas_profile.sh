#!/bin/bash

# Authenticate sudo first
echo "Please enter your password for powermetrics profiling. We will keep it alive!"
sudo -v

# Keep-alive: update existing sudo time stamp every 60 seconds
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

echo "Compiling full_bench.c to tas_moderate_bench executable..."
clang -O3 -o tas_moderate_bench full_bench.c

# Ensure the results directory exists
mkdir -p TAS_RESULTS/TAS_MODERATE_CASE

# --- THE OLD WAY: Record Throughput First ---
echo "Running benchmark to record throughput (the old way)..."
./tas_moderate_bench > TAS_RESULTS/TAS_MODERATE_CASE/tas_moderate_case.csv
echo "✅ Throughput saved to TAS_RESULTS/TAS_MODERATE_CASE/tas_moderate_case.csv!"

# --- THE INSTRUMENTS WAY: Monitor for Traces & Powermetrics ---
echo "=========================================================="
echo "🎯 READY! Please open Apple Instruments now."
echo "1. Set target to: ./tas_moderate_bench"
echo "2. Add both Time Profiler and CPU Counters"
echo "3. Hit Record in Instruments!"
echo "=========================================================="
echo "Waiting for tas_moderate_bench to launch from Instruments..."

# Wait until tas_moderate_bench process starts
while ! pgrep -x "tas_moderate_bench" > /dev/null; do
    sleep 0.5
done

echo "✅ tas_moderate_bench detected! Recording powermetrics and vm_stat in background..."

# Start memory stats in the background
vm_stat 1 > TAS_RESULTS/TAS_MODERATE_CASE/TAS_MEMORY.txt &
VM_PID=$!

# Start powermetrics in the background (using sudo)
sudo powermetrics --samplers tasks -i 1000 > TAS_RESULTS/TAS_MODERATE_CASE/TAS_POWERMETRICS.txt &
PM_PID=$!

# Wait until tas_moderate_bench process stops
while pgrep -x "tas_moderate_bench" > /dev/null; do
    sleep 0.5
done

echo "🛑 tas_moderate_bench finished! Stopping profilers..."
kill $VM_PID
sudo kill $PM_PID

echo "Done! Powermetrics and Memory logs are saved in TAS_RESULTS/TAS_MODERATE_CASE."
