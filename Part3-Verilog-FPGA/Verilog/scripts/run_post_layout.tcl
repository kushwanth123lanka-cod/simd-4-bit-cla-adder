# =============================================================================
# run_post_layout.tcl  --  Vivado: synthesis, place-and-route and the three
#                          simulations (RTL, post-synthesis, post-layout timing)
#                          for the two adders on their own (no board logic).
# VLSI Design Course Project, Part III.2 (IIIT Hyderabad, Monsoon 2026)
#
# Run it from the Vivado Tcl Shell (Windows: Start menu > Vivado Tcl Shell),
# from inside this folder:
#     vivado -mode batch -source run_post_layout.tcl               (both adders)
#     vivado -mode batch -source run_post_layout.tcl -tclargs cla4
#     vivado -mode batch -source run_post_layout.tcl -tclargs simd8
# Or in the Vivado window: Tools > Run Tcl Script > pick this file (does both).
#
# For each adder it makes a Vivado project in vivado/<name>/ and saves to
# Vivado_Results/post_layout/<name>/:
#   utilization.txt     how many LUTs and flip-flops the adder uses
#   timing_summary.txt  whether the 40 ns clock is met (WNS must be positive)
#   adder_path.txt      the slowest path through the adder: input FF -> output FF
#   power.txt           Vivado's power estimate
#   sim_1_rtl.log, sim_2_post_synth.log, sim_3_post_layout_timing.log
#                       the testbench output of each simulation; each must end
#                       with "RESULT: ALL TESTS PASSED"
#   schematic.pdf       the synthesised circuit (if this Vivado version allows it)
# =============================================================================
set here [file dirname [file normalize [info script]]]
set part xc7s50csga324-1

proc copy_log {pdir name sub dest} {
    # Vivado writes each simulation's log to <project>.sim/sim_1/<sub>/xsim/simulate.log
    set f [glob -nocomplain $pdir/p3_$name.sim/sim_1/$sub/xsim/simulate.log]
    if {$f ne ""} { file copy -force [lindex $f 0] $dest }
}

proc do_design {name} {
    global here part
    if {$name eq "cla4"} {
        set top  cla4_reg
        set tb   tb_post_cla4
        set srcs [list $here/../rtl/cla4.v $here/../rtl/cla4_reg.v]
    } elseif {$name eq "simd8"} {
        set top  simd_adder8_reg
        set tb   tb_post_simd8
        set srcs [list $here/../rtl/cla4.v $here/../rtl/simd_adder8.v $here/../rtl/simd_adder8_reg.v]
    } else {
        error "Give cla4 or simd8 (or nothing, for both)"
    }
    set pdir $here/vivado/$name
    set out  $here/../../Vivado_Results/post_layout/$name
    file mkdir $out
    puts "======== $name : making the project ========"

    create_project -force p3_$name $pdir -part $part
    add_files -norecurse $srcs
    add_files -fileset constrs_1 -norecurse [list $here/../constraints/adder_clock.xdc]
    set_property top $top [get_filesets sources_1]
    add_files -fileset sim_1 -norecurse [list $here/../tb/$tb.v]
    set_property top $tb [get_filesets sim_1]
    set_property top_lib xil_defaultlib [get_filesets sim_1]
    # long enough for every vector; the testbench stops itself with $finish
    set_property -name xsim.simulate.runtime -value 1ms -objects [get_filesets sim_1]
    update_compile_order -fileset sources_1
    update_compile_order -fileset sim_1

    # ---- 1. RTL (behavioural) simulation ----
    puts "======== $name : 1. RTL simulation ========"
    launch_simulation -mode behavioral
    close_sim
    copy_log $pdir $name behav $out/sim_1_rtl.log

    # ---- synthesis and place-and-route ----
    puts "======== $name : synthesis ========"
    launch_runs synth_1 -jobs 4
    wait_on_run synth_1
    if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} { error "Synthesis failed, see $pdir" }

    puts "======== $name : place and route ========"
    launch_runs impl_1 -jobs 4
    wait_on_run impl_1
    if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "Implementation failed, see $pdir" }

    open_run impl_1
    report_utilization     -file $out/utilization.txt
    report_timing_summary  -file $out/timing_summary.txt
    report_power           -file $out/power.txt
    catch {report_timing -max_paths 5 \
        -from [get_cells -hier -filter {NAME =~ *_q_reg*}] \
        -to   [get_cells -hier -filter {NAME =~ *sum_reg* || NAME =~ *cout*_reg*}] \
        -file $out/adder_path.txt}
    close_design

    open_run synth_1
    catch {write_schematic -force -format pdf -orientation landscape $out/schematic.pdf}
    close_design

    # ---- 2. post-synthesis functional simulation ----
    puts "======== $name : 2. post-synthesis simulation ========"
    launch_simulation -mode post-synthesis -type functional
    close_sim
    copy_log $pdir $name synth/func $out/sim_2_post_synth.log

    # ---- 3. post-layout (post-implementation) timing simulation ----
    puts "======== $name : 3. post-layout timing simulation ========"
    launch_simulation -mode post-implementation -type timing
    close_sim
    copy_log $pdir $name impl/timing $out/sim_3_post_layout_timing.log

    close_project
    puts "======== $name : done, results in $out ========"
}

if {[info exists argv] && [llength $argv] > 0} {
    do_design [lindex $argv 0]
} else {
    do_design cla4
    do_design simd8
}
