#!/usr/bin/env python3
import re
import sys
import os
import csv

def parse_area_report(file_path):
    """
    Parses Synopsys Design Compiler area.rpt (hierarchical, -nosplit).
    """
    data = {}
    if not os.path.exists(file_path):
        print(f"Warning: {file_path} not found.")
        return data

    with open(file_path, 'r') as f:
        lines = f.readlines()

    start_parsing = False
    header_seen = False
    
    # Separator for area report data table (multi-column dashes)
    # --------------------------------  ------------  ------- ...
    data_separator = re.compile(r'^-+\s+-+\s+-+') 

    debug_count = 0

    for line in lines:
        line = line.strip('\n') 
        
        if not start_parsing:
            # Detect we are in the header block
            if "Hierarchical cell" in line and "Absolute" in line:
                header_seen = True
            
            # If we saw the header text, the next multi-column separator is the start of data
            if header_seen and data_separator.match(line.strip()):
                start_parsing = True
                print("DEBUG: AREA: Found data start separator.")
            continue
        
        if not line.strip():
            continue

        # End of table (usually nothing or new section)
        # But wait, area report usually ends with a summary or just ends.
        # If we hit another separator or "Total", maybe stop?
        # But the hierarchy table is usually the last thing.
        # Let's just check for valid data lines.

        # Line format with -nosplit:
        # InstancePath  TotalArea  Percent  Combo  NonCombo  BlackBox  Module
        parts = line.split()
        
        # Valid data line should have >= 7 parts
        if len(parts) >= 7:
            try:
                # Basic validation: parts[1] (Total Area) should be a float
                float(parts[1])
                
                path = parts[0]
                area_total = float(parts[1])
                # percent = float(parts[2])
                area_combi = float(parts[3])
                area_noncombi = float(parts[4])
                area_bb = float(parts[5])
                module = parts[6]
                
                data[path] = {
                    "module": module,
                    "area_total": area_total,
                    "area_combi": area_combi,
                    "area_noncombi": area_noncombi,
                    "area_bb": area_bb
                }
                if debug_count < 5:
                    print(f"DEBUG: AREA: Parsed: {path} -> Total: {area_total}")
                    debug_count += 1
            except ValueError:
                pass
        else:
             # It might be a page break or end of table
             pass

    print(f"DEBUG: AREA: Total entries parsed: {len(data)}")
    return data

def parse_power_report(file_path):
    """
    Parses Synopsys Design Compiler power.rpt (hierarchical, -nosplit).
    Reconstructs full hierarchical path from indentation.
    """
    data = {}
    if not os.path.exists(file_path):
        print(f"Warning: {file_path} not found.")
        return data

    with open(file_path, 'r') as f:
        lines = f.readlines()

    start_parsing = False
    header_seen = False
    
    # Power report separator is a solid line
    separator = re.compile(r'^-{10,}$')
    
    # Stack stores (indent_level, full_path_of_this_node)
    path_stack = []
    
    debug_count = 0

    for line in lines:
        stripped = line.strip()
        
        if not start_parsing:
            if "Hierarchy" in line and "Power" in line:
                header_seen = True
            
            if header_seen and separator.match(stripped):
                start_parsing = True
                print("DEBUG: POWER: Found data start separator.")
            continue
        
        if not stripped:
            continue
            
        if separator.match(stripped):
            # End of table
            break

        # Calculate indentation (spaces)
        indent = len(line) - len(line.lstrip())
        content = line.strip()
        parts = content.split()

        # Format: Hierarchy  Switch  Int  Leak  Total  %
        if len(parts) >= 6:
            try:
                # Check if last 5 are numbers
                total_p = float(parts[-2])
                leak_p = float(parts[-3])
                int_p = float(parts[-4])
                switch_p = float(parts[-5])
                dyn_p = switch_p + int_p
                
                raw_name_parts = parts[:-5]
                raw_name = " ".join(raw_name_parts)
                
                if '(' in raw_name and raw_name.endswith(')'):
                    inst_name = raw_name.rsplit('(', 1)[0].strip()
                else:
                    inst_name = raw_name
                
                # Stack Maintenance
                while path_stack and path_stack[-1][0] >= indent:
                    path_stack.pop()
                
                if not path_stack:
                    full_path = inst_name
                else:
                    parent_path = path_stack[-1][1]
                    # Logic adjustment:
                    # If stack has only root (len 1), and area report format excludes root name in path?
                    # The area report paths are like "gen_cluster/u_core".
                    # Root is "mpaccel_top".
                    # So if parent is "mpaccel_top", we do NOT append it?
                    
                    if len(path_stack) == 1:
                        # Parent is root.
                        # Area report path for direct child is just "child_inst".
                        full_path = inst_name
                    else:
                        full_path = f"{parent_path}/{inst_name}"
                
                path_stack.append((indent, full_path))
                
                data[full_path] = {
                    "power_total": total_p,
                    "power_leak": leak_p,
                    "power_dyn": dyn_p
                }
                
                if debug_count < 5:
                    print(f"DEBUG: POWER: Parsed: {full_path} -> Total: {total_p}")
                    debug_count += 1
                
            except ValueError:
                pass

    print(f"DEBUG: POWER: Total entries parsed: {len(data)}")
    return data

def main():
    area_file = "../reports/area.rpt"
    power_file = "../reports/power.rpt"
    output_file = "../reports/mpaccel_summary.csv"

    # Adjust paths if running from scripts dir
    if os.path.basename(os.getcwd()) == "scripts":
        pass
    elif os.path.exists("impl/synopsys/reports"):
        area_file = "impl/synopsys/reports/area.rpt"
        power_file = "impl/synopsys/reports/power.rpt"
        output_file = "impl/synopsys/reports/mpaccel_summary.csv"
    
    print(f"Reading {area_file} and {power_file}...")
    
    area_data = parse_area_report(area_file)
    power_data = parse_power_report(power_file)
    
    # Merge keys
    all_modules = set(area_data.keys()) | set(power_data.keys())
    
    sorted_modules = sorted(list(all_modules))
    
    print(f"Generating {output_file}...")
    
    with open(output_file, 'w', newline='') as csvfile:
        fieldnames = [
            'Hierarchical Path', 'Module', 
            'Total Area', 'Combo Area', 'Non-Combo Area', 'BlackBox Area',
            'Total Power', 'Dynamic Power', 'Leakage Power'
        ]
        writer = csv.DictWriter(csvfile, fieldnames=fieldnames)
        
        writer.writeheader()
        
        count = 0
        for path in sorted_modules:
            a = area_data.get(path, {})
            p = power_data.get(path, {})
            
            # Filter out entries with no data (optional)
            if not a and not p:
                continue
                
            row = {
                'Hierarchical Path': path,
                'Module': a.get('module', ''),
                'Total Area': a.get('area_total', ''),
                'Combo Area': a.get('area_combi', ''),
                'Non-Combo Area': a.get('area_noncombi', ''),
                'BlackBox Area': a.get('area_bb', ''),
                'Total Power': p.get('power_total', ''),
                'Dynamic Power': p.get('power_dyn', ''),
                'Leakage Power': p.get('power_leak', '')
            }
            writer.writerow(row)
            count += 1
            
    print(f"Done. Wrote {count} rows.")

    # ---------------------------------------------------------
    # Generate Module Aggregation Report
    # ---------------------------------------------------------
    agg_file = "../reports/mpaccel_module_aggregation.csv"
    if os.path.basename(os.getcwd()) != "scripts" and os.path.exists("impl/synopsys/reports"):
        agg_file = "impl/synopsys/reports/mpaccel_module_aggregation.csv"

    print(f"Generating {agg_file}...")

    # Dictionary to store aggregated data
    # Key: Module Name
    # Value: { count, area_sum, power_sum, dyn_sum, leak_sum }
    module_stats = {}

    for path in all_modules:
        a = area_data.get(path, {})
        p = power_data.get(path, {})
        
        module_name = a.get('module')
        if not module_name:
            continue
        
        # Clean module name: remove uniquification suffix (e.g., _0, _123)
        # Only remove if it looks like an index (underscore + digits at end)
        clean_name = re.sub(r'_\d+$', '', module_name)
        
        # Filter out unwanted low-level modules
        if clean_name.startswith('SNPS_CLOCK_GATE') or clean_name.startswith('*'):
            continue
            
        if clean_name not in module_stats:
            module_stats[clean_name] = {
                'count': 0,
                'area_sum': 0.0,
                'power_sum': 0.0,
                'dyn_sum': 0.0,
                'leak_sum': 0.0
            }
        
        stats = module_stats[clean_name]
        stats['count'] += 1
        
        if a.get('area_total'):
            stats['area_sum'] += float(a['area_total'])
            
        if p.get('power_total'):
            stats['power_sum'] += float(p['power_total'])
        if p.get('power_dyn'):
            stats['dyn_sum'] += float(p['power_dyn'])
        if p.get('power_leak'):
            stats['leak_sum'] += float(p['power_leak'])

    # Sort by Total Area (Descending)
    sorted_modules_by_area = sorted(module_stats.items(), key=lambda item: item[1]['area_sum'], reverse=True)

    with open(agg_file, 'w', newline='') as csvfile:
        fieldnames = [
            'Module', 'Instance Count', 
            'Total Area (Sum)', 'Avg Area', 
            'Total Power (Sum)', 'Avg Power',
            'Dynamic Power (Sum)', 'Leakage Power (Sum)'
        ]
        writer = csv.DictWriter(csvfile, fieldnames=fieldnames)
        writer.writeheader()
        
        agg_count = 0
        for mod, stats in sorted_modules_by_area:
            cnt = stats['count']
            avg_area = stats['area_sum'] / cnt if cnt > 0 else 0
            avg_power = stats['power_sum'] / cnt if cnt > 0 else 0
            
            row = {
                'Module': mod,
                'Instance Count': cnt,
                'Total Area (Sum)': f"{stats['area_sum']:.4f}",
                'Avg Area': f"{avg_area:.4f}",
                'Total Power (Sum)': f"{stats['power_sum']:.4e}",
                'Avg Power': f"{avg_power:.4e}",
                'Dynamic Power (Sum)': f"{stats['dyn_sum']:.4e}",
                'Leakage Power (Sum)': f"{stats['leak_sum']:.4e}"
            }
            writer.writerow(row)
            agg_count += 1
            
    print(f"Done. Wrote {agg_count} aggregated module rows.")

if __name__ == "__main__":
    main()