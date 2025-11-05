vlib work
vlog sync_fifo.v tb.v
vsim -novopt work.tb

# Run reset phase
run 100ns

# Run simulation for 1000ns
run 1000ns

# Save waveform
write format wave -window .main_pane.wave -output tb_behav_sorted.wcfg

# Exit simulation
quit -f
