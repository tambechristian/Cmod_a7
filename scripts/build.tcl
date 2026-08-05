set project_dir [file normalize [file join [file dirname [info script]] .. vivado]]
set source_dir [file normalize [file join [file dirname [info script]] .. src]]
set constraint_file [file normalize [file join [file dirname [info script]] .. constraints cmod_a7_35t.xdc]]
create_project cmod_a7_35t $project_dir -part xc7a35tcpg236-1 -force
add_files [glob -nocomplain [file join $source_dir *.v]]
add_files [file normalize [file join [file dirname [info script]] .. firmware firmware.hex]]
add_files -fileset constrs_1 $constraint_file
set_property top cmod_a7_top [current_fileset]
set_property verilog_define {SYNTHESIS} [current_fileset]
update_compile_order -fileset sources_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1