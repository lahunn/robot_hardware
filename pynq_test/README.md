# MPACCEL PYNQ Quick Test

This folder contains a simple board-side script to verify MPACCEL IP availability.

## File

- `test_mpaccel_ip.py`

## What It Checks

1. Load overlay bitstream
2. Locate MPACCEL IP in `overlay.ip_dict`
3. Read core registers (`STATUS`, `COLLISION_MAP`, `MOTION_STATUS`)
4. Do a safe CSR write/read sanity check (`CTRL=0x6`)
5. Pulse soft reset and re-read status registers

Optional:
- Run a tiny `MPAccelDriver` smoke flow (`--driver-smoke`)

## Usage on PYNQ

```bash
cd /home/xilinx/jupyter_notebooks/s_copu_project/pynq_test
python3 test_mpaccel_ip.py --ip-name mpaccel_top_0
```

By default, the script uses:

```bash
/home/xilinx/jupyter_notebooks/s_copu_project/ready_to_test/ps_mpa.bit
```

and programs PL during overlay load.

If you are not sure about IP name, omit `--ip-name` and the script will auto-detect by substring `mpaccel`.

If you want to skip PL programming and only load metadata:

```bash
python3 test_mpaccel_ip.py --ip-name mpaccel_top_0 --no-download
```

Driver smoke (optional):

```bash
python3 test_mpaccel_ip.py --ip-name mpaccel_top_0 --driver-smoke
```

## Pass Criteria

- Script exits with `[PASS] MPACCEL IP is reachable and CSR/MMIO sanity checks passed.`
- No exception during CSR access and soft reset pulse.
