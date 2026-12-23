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

set tech_file      "${sc_dir}/tech/techfile/milkyway/FreePDK45_10m.tf"
set icc2_tech_file "${proj_dir}/pnr/ndm/FreePDK45_10m_icc2.tf"
set db_dir         "${sc_dir}/lib/Front_End/Liberty/NLDM"
set lef_file       "${sc_dir}/lib/Back_End/lef/NangateOpenCellLibrary.macro.lef"
set out_ndm        "${proj_dir}/pnr/ndm/nangate45.ndm"

proc prepare_icc2_techfile {src_tf dst_tf} {
    set lbrace [format %c 123]
    set rbrace [format %c 125]

    set fp [open $src_tf r]
    set raw [read $fp]
    close $fp

    set has_color_60 [regexp -line {^\s*Color\s+60([^0-9]|$)} $raw]
    set lines [split [string map {"\r\n" "\n" "\r" "\n"} $raw] "\n"]
    set out_lines [list]
    set depth 0
    set in_color_59 0
    set inserted_color_60 0

    foreach line $lines {
        set stripped [regsub {#.*$} $line ""]
        if {$depth > 0 && [regexp {^\s*(Technology|Color|Stipple|Tile|Layer|ContactCode|DesignRule|DensityRule|PRRule)([^A-Za-z0-9_]|$)} $stripped]} {
            while {$depth > 0} {
                lappend out_lines $rbrace
                incr depth -1
            }
        }

        if {!$has_color_60 && [regexp {^\s*Color\s+59([^0-9]|$)} $stripped]} {
            set in_color_59 1
        }

        lappend out_lines $line

        set opens  [expr {[llength [split $stripped $lbrace]] - 1}]
        set closes [expr {[llength [split $stripped $rbrace]] - 1}]
        set depth  [expr {$depth + $opens - $closes}]
        if {$depth < 0} {
            set depth 0
        }

        if {$in_color_59 && !$inserted_color_60 && $depth == 0} {
            lappend out_lines ""
            lappend out_lines "Color\t\t60 $lbrace"
            lappend out_lines "\t\tname\t\t\t\t= \"60\""
            lappend out_lines "\t\trgbDefined\t\t\t= 1"
            lappend out_lines "\t\tredIntensity\t\t\t= 255"
            lappend out_lines "\t\tgreenIntensity\t\t\t= 200"
            lappend out_lines "\t\tblueIntensity\t\t\t= 150"
            lappend out_lines $rbrace
            set in_color_59 0
            set inserted_color_60 1
        }
    }

    while {$depth > 0} {
        lappend out_lines $rbrace
        incr depth -1
    }

    file mkdir [file dirname $dst_tf]
    set out_fp [open $dst_tf w]
    fconfigure $out_fp -translation lf
    puts -nonewline $out_fp [join $out_lines "\n"]
    close $out_fp
    return $dst_tf
}

prepare_icc2_techfile $tech_file $icc2_tech_file

if {![file exists $lef_file]} {
    set fallback_lef "${sc_dir}/lib/Back_End/lef/NangateOpenCellLibrary.lef"
    if {[file exists $fallback_lef]} {
        set lef_file $fallback_lef
    } else {
        set lef_candidates [lsort [glob -nocomplain "${sc_dir}/lib/Back_End/lef/*.lef"]]
        if {[llength $lef_candidates] > 0} {
            set lef_file [lindex $lef_candidates 0]
        }
    }
}

set db_files [lsort [glob -nocomplain "${db_dir}/NangateOpenCellLibrary_*.db"]]
if {[llength $db_files] == 0} {
    set db_files [list \
        "${db_dir}/NangateOpenCellLibrary_ff1p25v0c.db" \
        "${db_dir}/NangateOpenCellLibrary_ff1p25vn40c.db" \
        "${db_dir}/NangateOpenCellLibrary_ss0p95v125c.db" \
        "${db_dir}/NangateOpenCellLibrary_ss0p95vn40c.db" \
        "${db_dir}/NangateOpenCellLibrary_tt1p1v25c.db" \
    ]
}

puts "\[NDM\] Source techfile : ${tech_file}"
puts "\[NDM\] ICC2 techfile   : ${icc2_tech_file}"
puts "\[NDM\] LEF file        : ${lef_file}"
puts "\[NDM\] DB files        : ${db_files}"

# Create library workspace and load timing + physical views
create_workspace nangate45 -flow normal -technology $icc2_tech_file

set_attribute [get_site_defs unit] is_default true
set_attribute [get_site_defs unit] symmetry Y
set_attribute [get_layers {metal1 metal3 metal5 metal7 metal9}] routing_direction horizontal
set_attribute [get_layers {metal2 metal4 metal6 metal8 metal10}] routing_direction vertical

foreach db $db_files {
    read_db $db
}

read_lef -convert_sites {{FreePDK45_38x28_10R_NP_162NW_34O unit}} $lef_file

check_workspace

# Commit unified NDM reference library for icc2_shell
commit_workspace -force -output $out_ndm

puts "=== ICC2 NDM reference library generated: ${out_ndm} ==="
exit
