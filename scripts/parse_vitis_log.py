import re
import csv
import sys
from pathlib import Path

def parse_log_and_export(log_path, output_csv_path):
    print(f"Parsing log file: {log_path}")
    
    if not os.path.exists(log_path):
        print(f"Error: Log file not found at {log_path}")
        return

    # Regular expressions for matching lines
    # Match difficulty header: "=== Starting Difficulty Set: G1 (43 problems) ==="
    diff_pattern = re.compile(r"===\s+Starting Difficulty Set:\s+(G\d+)")
    
    # Match problem index: "[G1-0] GenOctree..."
    prob_pattern = re.compile(r"\[(G\d+)-(\d+)\]")
    
    # Match success data: "SUCCESS | Cost: 8.3662 | Checks: 27 | Time: 1.82 ms"
    success_pattern = re.compile(r"SUCCESS\s+\|\s+Cost:\s+([\d.]+)\s+\|\s+Checks:\s+(\d+)\s+\|\s+Time:\s+([\d.]+)\s+ms")

    extracted_data = []
    
    current_difficulty = None
    current_problem_idx = None

    with open(log_path, 'r') as f:
        for line in f:
            line = line.strip()
            
            # 1. Update Difficulty
            diff_match = diff_pattern.search(line)
            if diff_match:
                current_difficulty = diff_match.group(1)
                continue
                
            # 2. Update Problem Index (usually at the start of a new problem line)
            prob_match = prob_pattern.search(line)
            if prob_match:
                current_problem_idx = prob_match.group(2)
                # Sometimes the success message is on the same line, sometimes on the next
            
            # 3. Extract Success Data
            success_match = success_pattern.search(line)
            if success_match and current_difficulty is not None and current_problem_idx is not None:
                cost = float(success_match.group(1))
                checks = int(success_match.group(2))
                time_ms = float(success_match.group(3))
                
                extracted_data.append({
                    'Difficulty': current_difficulty,
                    'Original_Idx': int(current_problem_idx),
                    'Time_ms': time_ms,
                    'Cost': cost,
                    'Checks': checks
                })

    if not extracted_data:
        print("No SUCCESS records found in the log.")
        return

    # Group by difficulty
    difficulties = ["G1", "G2", "G3", "G4", "G5"]
    grouped_data = {d: [] for d in difficulties}
    for item in extracted_data:
        if item['Difficulty'] in grouped_data:
            grouped_data[item['Difficulty']].append(item)

    final_sorted_data = []
    print("\n--- Average Planning Time Summary ---")
    for diff in difficulties:
        group = grouped_data[diff]
        if not group:
            continue
            
        # Sort by Time_ms (ascending) within the specific difficulty group
        group.sort(key=lambda x: x['Time_ms'])
        
        # Calculate Average Time
        total_time = sum(item['Time_ms'] for item in group)
        avg_time = total_time / len(group)
        print(f"Difficulty {diff}: {avg_time:>8.2f} ms (across {len(group):>2} successful problems)")
        
        # Re-number the items based on their sorted time
        for new_idx, item in enumerate(group):
            item['New_Idx'] = new_idx
            # Reorder dict slightly for nicer CSV output
            final_sorted_data.append({
                'Difficulty': item['Difficulty'],
                'New_Idx': item['New_Idx'],
                'Original_Idx': item['Original_Idx'],
                'Time_ms': item['Time_ms'],
                'Cost': item['Cost'],
                'Checks': item['Checks']
            })

    # Write to CSV
    print(f"\nExporting {len(final_sorted_data)} grouped and sorted records to: {output_csv_path}")
    with open(output_csv_path, 'w', newline='') as csvfile:
        fieldnames = ['Difficulty', 'New_Idx', 'Original_Idx', 'Time_ms', 'Cost', 'Checks']
        writer = csv.DictWriter(csvfile, fieldnames=fieldnames)
        
        writer.writeheader()
        writer.writerows(final_sorted_data)
        
    print("Done!")

if __name__ == "__main__":
    import os
    repo_root = Path(__file__).resolve().parents[1]
    log_file = repo_root / "vitis" / "log" / "fpga_run.log"
    out_csv = repo_root / "vitis" / "log" / "parsed_success_results.csv"
    
    parse_log_and_export(log_file, out_csv)
