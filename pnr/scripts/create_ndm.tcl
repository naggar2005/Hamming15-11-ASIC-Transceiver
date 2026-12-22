#-----------------------------------------------------------------------------
# File        : pnr/scripts/create_ndm.tcl
# Description : Synopsys IC Compiler II Library Manager (icc2_lm_shell) script
#               to build the NanGate45 NDM reference library when a pre-built
#               .ndm library is not already present on the course VM.
# Run from pnr/ directory: icc2_lm_shell -f scripts/create_ndm.tcl | tee report/create_ndm.log
#-----------------------------------------------------------------------------

if {[info exists ::env(PROJECT_DIR)]} {
    set proj_dir $::env(PROJECT_DIR)
} else {
    set proj_dir "/home/ICer/Hamming15-11-ASIC-Transceiver"
}

if {[info exists ::env(NANGATE45_DIR)]} {
    set sc_dir $::env(NANGATE45_DIR)
} else {
    set sc_dir "/home/ICer/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12"
}

file mkdir ${proj_dir}/pnr/ndm ${proj_dir}/pnr/report

set tech_file "${sc_dir}/tech/techfile/milkyway/FreePDK45_10m.tf"
set db_dir    "${sc_dir}/lib/Front_End/Liberty/NLDM"
set lef_file  "${sc_dir}/lib/Back_End/lef/NangateOpenCellLibrary.lef"
set out_ndm   "${proj_dir}/pnr/ndm/nangate45.ndm"

if {![file exists $lef_file]} {
    set lef_candidates [lsort [glob -nocomplain "${sc_dir}/lib/Back_End/lef/*.lef"]]
    if {[llength $lef_candidates] > 0} {
        set lef_file [lindex $lef_candidates 0]
    }
}

set db_files [lsort [glob -nocomplain "${db_dir}/*.db"]]
if {[llength $db_files] == 0} {
    set db_files [list "${db_dir}/NangateOpenCellLibrary_ss0p95vn40c.db"]
}

puts "\[NDM\] Technology file : ${tech_file}"
puts "\[NDM\] LEF file        : ${lef_file}"
puts "\[NDM\] DB files        : ${db_files}"

# Create library workspace and load timing + physical views
create_workspace nangate45 -flow normal -technology $tech_file

foreach db $db_files {
    read_db $db
}

read_lef $lef_file

check_workspace

# Commit unified NDM reference library for icc2_shell
commit_workspace -force -output $out_ndm

puts "=== ICC2 NDM reference library generated: ${out_ndm} ==="
exit
