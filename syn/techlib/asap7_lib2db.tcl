# Convert the ASAP7 Liberty files (one library per file) into .db for Design Compiler and PrimeTime.
#   cd syn/techlib/ASAP7 && ASAP7_MODEL=ccsa lc_shell -f ../asap7_lib2db.tcl
# Reads lib/*_<ASAP7_MODEL>_*.lib (all of lib/*.lib when ASAP7_MODEL is unset) and writes db/<same name>.db,
# taking the library name from each file (lib2db.tcl uses one LIBNAME for all files, which does not fit
# ASAP7's five libraries). A .db newer than its .lib is kept.
set src [file normalize lib]
set dst [file normalize db]
file mkdir $dst
set pattern *.lib
if { [info exists env(ASAP7_MODEL)] && $env(ASAP7_MODEL) != "" } { set pattern "*_$env(ASAP7_MODEL)_*.lib" }
set files [lsort [glob -nocomplain -directory $src $pattern]]
if { [llength $files] == 0 } { puts "no $pattern in $src" }
foreach lib_file $files {
    set db_file [file join $dst "[file rootname [file tail $lib_file]].db"]
    if { [file exists $db_file] && [file mtime $db_file] >= [file mtime $lib_file] } {
        puts "keep $db_file"
        continue
    }
    set fh [open $lib_file r]
    set head [read $fh 20000]
    close $fh
    if {![regexp {library\s*\(\s*"?([^")\s]+)"?\s*\)} $head -> lib_name]} {
        puts "no library name in $lib_file"
        continue
    }
    puts "$lib_file -> $db_file ($lib_name)"
    read_lib $lib_file
    write_lib $lib_name -format db -output $db_file
    catch { remove_lib $lib_name }
}
quit
