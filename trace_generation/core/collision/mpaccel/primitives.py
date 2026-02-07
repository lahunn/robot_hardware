import numpy as np

class MPAccelMath:
    """
    Optimized fixed-point conversion utilities with numpy vectorization support.
    """
    
    @staticmethod
    def float_to_q313(val) -> np.ndarray:
        """Convert float(s) to signed 16-bit Q3.13 (Angles). Supports arrays."""
        val_np = np.array(val)
        scaled = np.round(val_np * 8192).astype(np.int32)
        clipped = np.clip(scaled, -32768, 32767)
        # Return as uint16 bit-pattern for struct packing
        return clipped.astype(np.int16).view(np.uint16)

    @staticmethod
    def q313_to_float(val) -> np.ndarray:
        """Convert signed 16-bit Q3.13 pattern back to float(s). Supports arrays."""
        val_np = np.array(val).astype(np.int16)
        return val_np / 8192.0

    @staticmethod
    def float_to_q214(val) -> np.ndarray:
        """Convert float(s) to signed 16-bit Q2.14 (Coordinates). Supports arrays."""
        val_np = np.array(val)
        scaled = np.round(val_np * 16384).astype(np.int32)
        clipped = np.clip(scaled, -32768, 32767)
        return clipped.astype(np.int16).view(np.uint16)

    @staticmethod
    def q214_to_float(val) -> np.ndarray:
        """Convert signed 16-bit Q2.14 pattern back to float(s). Supports arrays."""
        val_np = np.array(val).astype(np.int16)
        return val_np / 16384.0

    @staticmethod
    def float_to_q1616(val) -> np.ndarray:
        """Convert float(s) to signed 32-bit Q16.16. Supports arrays."""
        val_np = np.array(val)
        scaled = np.round(val_np * 65536).astype(np.int64)
        clipped = np.clip(scaled, -2147483648, 2147483647)
        return clipped.astype(np.int32).view(np.uint32)