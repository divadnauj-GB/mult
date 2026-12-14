# Convert the ASAP7 Liberty files (one library per file) into .db for Design Compiler and PrimeTime.
#   cd syn/techlib/ASAP7 && lc_shell -f ../asap7_lib2db.tcl
# Reads lib/*.lib and writes db/<same name>.db, taking the library name from each file
# (lib2db.tcl uses one LIBNAME for all files, which does not fit ASAP7's five libraries).
set src [file normalize lib]
set dst [file normalize db]
file mkdir $dst
foreach lib_file [lsort [glob -nocomplain -directory $src *.lib]] {
    set fh [open $lib_file r]
    set head [read $fh 20000]
    close $fh
    if {![regexp {library\s*\(\s*"?([^")\s]+)"?\s*\)} $head -> lib_name]} {
        puts "no library name in $lib_file"
        continue
    }
    set db_file [file join $dst "[file rootname [file tail $lib_file]].db"]
    puts "$lib_file -> $db_file ($lib_name)"
    read_lib $lib_file
    write_lib $lib_name -format db -output $db_file
}
quit
