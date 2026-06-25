#!/usr/bin/env python3
import csv
from collections import defaultdict
import numpy as np
import os

def analyze_csv(file_path):
    # Data structure: {difficulty: [records]}
    results = defaultdict(list)
    
    if not os.path.exists(file_path):
        print(f"Error: {file_path} not found.")
        return

    with open(file_path, 'r') as f:
        reader = csv.DictReader(f)
        for row in reader:
            results[row['difficulty']].append(row)

    print(f"{'Diff':<5} | {'Tested':<6} | {'Succ%':<6} | {'Avg Cycles (Succ)':<15} | {'Avg Checks':<10} | {'Avg Cost':<8}")
    print("-" * 85)

    all_diffs = sorted(results.keys())
    
    for diff in all_diffs:
        data = results[diff]
        
        # Exclude SKIPPED for performance metrics
        valid_attempts = [row for row in data if row['status'] != 'SKIPPED']
        successes = [row for row in valid_attempts if row['status'] == 'SUCCESS']
        
        num_tested = len(valid_attempts)
        num_succ = len(successes)
        succ_rate = (num_succ / num_tested * 100) if num_tested > 0 else 0
        
        if num_succ > 0:
            # Metrics for SUCCESS cases
            avg_cycles = np.mean([int(row['cycles']) for row in successes])
            avg_checks = np.mean([int(row['total_checks']) for row in successes])
            avg_cost = np.mean([float(row['cost']) for row in successes if row['cost']])
            
            print(f"{diff:<5} | {num_tested:<6} | {succ_rate:>5.1f}% | {avg_cycles:>15.0f} | {avg_checks:>10.1f} | {avg_cost:>8.3f}")
        else:
            print(f"{diff:<5} | {num_tested:<6} | {succ_rate:>5.1f}% | {'N/A':>15} | {'N/A':>10} | {'N/A':>8}")

if __name__ == "__main__":
    # Get the directory of the current script
    script_dir = os.path.dirname(os.path.abspath(__file__))
    csv_path = os.path.join(script_dir, "hardware_record.csv")
    analyze_csv(csv_path)
