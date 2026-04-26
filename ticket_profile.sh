#!/bin/bash

# Authenticate sudo first
echo "Please enter your password for powermetrics profiling. We will keep it alive!"
sudo -v

# Keep-alive: update existing sudo time stamp every 60 seconds
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

echo "Compiling full_bench.c to ticket_worst_case_bench executable..."
clang -O3 -o ticket_worst_case_bench full_bench.c

# Ensure the results directory exists
mkdir -p TICKET_RESULTS/TICKET_WORST_CASE

# --- THE OLD WAY: Record Throughput First ---
echo "Running benchmark to record throughput (the old way)..."
./ticket_worst_case_bench > TICKET_RESULTS/TICKET_WORST_CASE/ticket_worst_case.csv
echo "✅ Throughput saved to TICKET_RESULTS/TICKET_WORST_CASE/ticket_worst_case.csv!"

# --- THE INSTRUMENTS WAY: Monitor for Traces & Powermetrics ---
echo "=========================================================="
echo "🎯 READY! Please open Apple Instruments now."
echo "1. Set target to: ./ticket_worst_case_bench"
echo "2. Add both Time Profiler and CPU Counters"
echo "3. Hit Record in Instruments!"
echo "=========================================================="
echo "Waiting for ticket_worst_case_bench to launch from Instruments..."

# Wait until ticket_worst_case_bench process starts
while ! pgrep -x "ticket_worst_case_bench" > /dev/null; do
    sleep 0.5
done

echo "✅ ticket_worst_case_bench detected! Recording powermetrics and vm_stat in background..."

# Start memory stats in the background
vm_stat 1 > TICKET_RESULTS/TICKET_WORST_CASE/TICKET_MEMORY.txt &
VM_PID=$!

# Start powermetrics in the background (using sudo)
sudo powermetrics --samplers tasks -i 1000 > TICKET_RESULTS/TICKET_WORST_CASE/TICKET_POWERMETRICS.txt &
PM_PID=$!

# Wait until ticket_worst_case_bench process stops
while pgrep -x "ticket_worst_case_bench" > /dev/null; do
    sleep 0.5
done

echo "🛑 ticket_worst_case_bench finished! Stopping profilers..."
kill $VM_PID
sudo kill $PM_PID

echo "Done! Powermetrics and Memory logs are saved in TICKET_RESULTS/TICKET_WORST_CASE."
