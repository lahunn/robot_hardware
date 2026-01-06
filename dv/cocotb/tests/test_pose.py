import sys
import os
import torch
import numpy as np

# Add project root to path
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../")))
from trace_generation.core.robot.sphere_analyzer import RobotSphereAnalyzer

def debug_poses():
    print("Initializing Analyzer...")
    analyzer = RobotSphereAnalyzer("iiwa", device="cuda:0")
    
    q_zero = torch.zeros(1, 7, device="cuda:0")
    
    print("\n--- Testing get_all_link_transforms ---")
    try:
        # Try passing q to get_all_link_transforms
        # It seems get_all_link_transforms() takes no arguments (uses internal state?)
        # But we need to set state first?
        
        # First call get_state to update internal state?
        state = analyzer.cuda_model.get_state(q_zero)
        
        # Then call get_all_link_transforms()
        transforms = analyzer.cuda_model.get_all_link_transforms()
        print(f"Result type: {type(transforms)}")
        
        # It returns a Pose object, let's inspect it
        if hasattr(transforms, 'position') and hasattr(transforms, 'quaternion'):
             pos = transforms.position
             quat = transforms.quaternion
             print(f"Position shape: {pos.shape}")
             print(f"Quaternion shape: {quat.shape}")
             
             # Get link mapping
             link_map = analyzer.cuda_model.kinematics_config.link_name_to_idx_map
             sorted_links = sorted(link_map.items(), key=lambda x: x[1])
             
             # pos is [num_links, 3], quat is [num_links, 4]
             pos_np = pos.detach().cpu().numpy()
             quat_np = quat.detach().cpu().numpy()
             
             for name, idx in sorted_links:
                 if idx < pos_np.shape[0]:
                     p = pos_np[idx]
                     q = quat_np[idx] # w, x, y, z
                     print(f"Link {idx} ({name}):")
                     print(f"  Pos: {p}")
                     print(f"  Quat: {q}")
        
        elif isinstance(transforms, torch.Tensor):
             print(f"Result shape: {transforms.shape}")
             # ... (rest of tensor handling)
                     
    except Exception as e:
        print(f"Error calling get_all_link_transforms(): {e}")

if __name__ == "__main__":
    debug_poses()
