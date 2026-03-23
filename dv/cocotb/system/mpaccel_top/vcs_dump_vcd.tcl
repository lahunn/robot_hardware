# VCS UCLI supports VPD/EVCD (not VCD) as dump format.
dump -file sim_build/power_activity.vpd -type VPD
# Dump from top-level DUT; adjust depth if file is too large.
dump -add /mpaccel_top -depth 99
run
quit
