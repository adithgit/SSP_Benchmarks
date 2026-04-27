#!/bin/bash

# Authenticate sudo first for perf profiling
echo "Please enter your password for Linux perf profiling."
sudo -v

# Keep-alive: update existing sudo time stamp every 60 seconds
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

echo "Compiling full_bench.c..."
gcc -O3 -o full_bench full_bench.c -pthread

# Create main results directory and a subfolder for perf logs
mkdir -p LINUX_RESULTS/PERF_STATS

# Initialize the CSV files with the header row
CATEGORIES=("FAA" "CAS" "TAS" "TTAS" "Ticket" "MCS")
for cat in "${CATEGORIES[@]}"; do
    echo "test,mode,op,workload,padding,threads,time,throughput" > "LINUX_RESULTS/${cat}_results.csv"
done

# Helper function to run an experiment, append CSV, and log perf stats
# Usage: run_exp CATEGORY RUN_NAME test_type mode op_type workload padding threads
run_exp() {
    CATEGORY=$1; RUN_NAME=$2; TEST=$3; MODE=$4; OP=$5; WORK=$6; PAD=$7; THREADS=$8

    echo "  -> Running $CATEGORY: $RUN_NAME (Threads: $THREADS)..."

    # 1. Capture Throughput and append to the specific lock's CSV
    # We use 'grep -v' to remove the redundant header printed by the C code
    ./full_bench $TEST $MODE $OP $WORK $PAD $THREADS | grep -v "test,mode" >> "LINUX_RESULTS/${CATEGORY}_results.csv"

    # 2. Capture Hardware Efficiency (perf stat)
    sudo perf stat -e cycles,instructions,cache-misses,context-switches \
        -o "LINUX_RESULTS/PERF_STATS/${CATEGORY}_${RUN_NAME}_perf.txt" \
        ./full_bench $TEST $MODE $OP $WORK $PAD $THREADS > /dev/null 2>&1
}

echo "=========================================================="
echo "🚀 Starting Linux Benchmarking Suite (Aggregated Output)"
echo "=========================================================="

# --- SECTION X: FAA (Shared vs Local) ---
echo "[1/4] Running FAA Experiments (Shared vs Local)..."
for t in 1 2 4 8 16; do
    run_exp "FAA" "SHARED_$t" 0 0 0 1 0 $t
    run_exp "FAA" "LOCAL_$t"  0 1 0 1 0 $t
done

# --- SECTION X+1: CAS (Shared vs Local) ---
echo "[2/4] Running CAS Experiments (Shared vs Local)..."
for t in 1 2 4 8 16; do
    run_exp "CAS" "SHARED_$t" 0 0 1 1 0 $t
    run_exp "CAS" "LOCAL_$t"  0 1 1 1 0 $t
done

# --- SECTION Y & X: LOCKS (TAS, TTAS, Ticket) ---
echo "[3/4] Running Lock Contention (TAS, TTAS, Ticket)..."
LOCKS=("TAS" "TTAS" "Ticket")
for op in 0 1 2; do
    NAME=${LOCKS[$op]}
    
    # Sweep for Line Graphs (Threads: 1, 8, 16 with Large Workload)
    for t in 1 8 16; do
        run_exp "$NAME" "THREADS_$t" 1 0 $op 2 0 $t
    done

    # Worst Case for Efficiency Collapse (16 Threads, Empty Workload)
    run_exp "$NAME" "WORST_16" 1 0 $op 0 0 16
done

# --- MCS LOCK REPORT SECTION ---
echo "[4/4] Running MCS Lock Scenarios..."
run_exp "MCS" "WORST_CASE"       1 0 3 0 0 16
run_exp "MCS" "MODERATE"         1 0 3 1 0 16
run_exp "MCS" "REALISTIC_WORST"  1 0 3 2 0 16

echo "=========================================================="
echo "✅ All experiments complete!"
echo "📊 Your aggregated CSV files are waiting in the LINUX_RESULTS/ folder."
