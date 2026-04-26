#!/bin/bash

# Authenticate sudo first
echo "Please enter your password for powermetrics profiling. We will keep it alive so it doesn't timeout!"
sudo -v

# Keep-alive: update existing sudo time stamp every 60 seconds in the background
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

echo "Running CAS Shared Benchmark with powermetrics and vm_stat..."

# Start memory stats in the background
vm_stat 1 > CAS_SHARED_RESULTS/CAS_SHARED_MEMORY.txt &
VM_PID=$!

# Start powermetrics in the background (using sudo)
sudo powermetrics --samplers tasks -i 1000 > CAS_SHARED_RESULTS/CAS_SHARED_POWERMETRICS.txt &
PM_PID=$!

# Run the benchmark
./cas_shared_bench > CAS_SHARED_RESULTS/cas_shared_run.csv

# Stop the profilers
kill $VM_PID
sudo kill $PM_PID
echo "(1/2) Finished CAS Shared Benchmark"

echo "Running CAS Local Benchmark with powermetrics and vm_stat..."

# Start memory stats in the background
vm_stat 1 > CAS_LOCAL_RESULTS/CAS_LOCAL_MEMORY.txt &
VM_PID=$!

# Start powermetrics in the background (using sudo)
sudo powermetrics --samplers tasks -i 1000 > CAS_LOCAL_RESULTS/CAS_LOCAL_POWERMETRICS.txt &
PM_PID=$!

# Run the benchmark
./cas_local_bench > CAS_LOCAL_RESULTS/cas_local_run.csv

# Stop the profilers
kill $VM_PID
sudo kill $PM_PID
echo "(2/2) Finished CAS Local Benchmark"

echo "Done! Profiling logs are saved in CAS_SHARED_RESULTS and CAS_LOCAL_RESULTS."
