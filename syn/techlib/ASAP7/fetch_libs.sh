#!/bin/bash
# Download the ASAP7 7.5-track Liberty views (RVT, TT, 0.7 V, 25 C) of the five libraries the flow uses
# (AO, INVBUF, OA, SEQ, SIMPLE) from github.com/The-OpenROAD-Project/asap7sc7p5t_28 and unpack them into lib/.
#   cd syn/techlib/ASAP7 && ./fetch_libs.sh [ccsa|ccs|ccsn|nldm]          (default ccsa)
#   then: ASAP7_MODEL=ccsa lc_shell -f ../asap7_lib2db.tcl                 (lib/ -> db/)
# Views:  ccs   CCS timing (driver current and receiver capacitances), NLDM power tables
#         ccsn  ccs + CCS noise
#         ccsa  ccs + CCS noise + CCS power (dynamic, leakage and pg currents): the content of the
#               NanGate15 and CNFET CCS files used at the other nodes
#         nldm  NLDM timing and power
# Size of ccsa: about 120 MB to download, about 500 MB unpacked (AO and OA are the large ones).
# Unpacking needs 7z/7za/7zr (p7zip), bsdtar or the Python package py7zr (python3 -m pip install --user py7zr).
set -euo pipefail
MODEL=${1:-${ASAP7_MODEL:-ccsa}}
case $MODEL in
    ccs|ccsa|ccsn) DIR=CCS ;;
    nldm)          DIR=NLDM ;;
    *) echo "usage: $0 [ccsa|ccs|ccsn|nldm]"; exit 1 ;;
esac
URL=https://raw.githubusercontent.com/The-OpenROAD-Project/asap7sc7p5t_28/main/LIB/$DIR
cd "$(dirname "$0")"
mkdir -p lib
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

unpack() {   # archive destination
    if   command -v 7z  >/dev/null; then 7z  x -y -o"$2" "$1" >/dev/null
    elif command -v 7za >/dev/null; then 7za x -y -o"$2" "$1" >/dev/null
    elif command -v 7zr >/dev/null; then 7zr x -y -o"$2" "$1" >/dev/null
    elif command -v bsdtar >/dev/null; then bsdtar -xf "$1" -C "$2"
    elif python3 -c "import py7zr" 2>/dev/null; then
        python3 -c "import py7zr, sys; py7zr.SevenZipFile(sys.argv[1]).extractall(sys.argv[2])" "$1" "$2"
    else
        echo "no 7z unpacker: install p7zip, or python3 -m pip install --user py7zr"; exit 1
    fi
}

# file name dates as in the repository (the same for every view)
for f in AO_RVT_TT_${MODEL}_211120 INVBUF_RVT_TT_${MODEL}_220122 OA_RVT_TT_${MODEL}_211120 \
         SEQ_RVT_TT_${MODEL}_220123 SIMPLE_RVT_TT_${MODEL}_211120; do
    lib=asap7sc7p5t_$f.lib
    if [ -s lib/$lib ]; then echo "have lib/$lib"; continue; fi
    echo "get $lib.7z"
    curl -fsSL --retry 3 -o "$TMP/$lib.7z" "$URL/$lib.7z"
    unpack "$TMP/$lib.7z" "$TMP"
    [ -s "$TMP/$lib" ] || { echo "$lib.7z did not contain $lib"; exit 1; }
    mv "$TMP/$lib" lib/
    rm -f "$TMP/$lib.7z"
    echo "  lib/$lib ($(du -m lib/$lib | cut -f1) MB)"
done
echo "next: ASAP7_MODEL=$MODEL lc_shell -f ../asap7_lib2db.tcl"
