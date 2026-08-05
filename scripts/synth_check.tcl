set script_dir [file dirname [file normalize [info script]]]
set project_file [file normalize [file join $script_dir .. project_processor_design project_processor_design.xpr]]
set report_file [file normalize [file join $script_dir .. project_processor_design synth_bram_check.rpt]]

open_project $project_file
reset_run synth_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1
open_run synth_1
report_utilization -hierarchical -file $report_file
close_project