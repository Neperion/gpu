# Throwaway: what the system says about Safari's GPU process since $1
log show --start "$1" --style compact --info --predicate '(process CONTAINS "WebKit.GPU" OR process CONTAINS "MTLCompiler" OR subsystem CONTAINS "Metal" OR subsystem CONTAINS "com.apple.gpu" OR sender CONTAINS "ParavirtGPU" OR (subsystem == "com.apple.WebKit" AND category == "WebGPU") OR eventMessage CONTAINS "MTLCompilerService")' 2>/dev/null > /tmp/log.txt
wc -l /tmp/log.txt
echo "-- errors and Metal"
grep -i " E \| F \|fail\|error\|crash\|interrupt\|invalid\|compil\|denied\|deny\|timed out\|timeout\|jetsam" /tmp/log.txt | grep -vi "tccd\|powerchange" | cut -c12-420 | sort -k5 -u -s | sort | head -90
echo "-- crash reports"
ls -lt ~/Library/Logs/DiagnosticReports /Library/Logs/DiagnosticReports 2>/dev/null | head -20
for f in $(ls -t ~/Library/Logs/DiagnosticReports/*.ips /Library/Logs/DiagnosticReports/*.ips 2>/dev/null | grep -i "webkit\|MTL\|safari" | head -2); do echo "== $f"; head -c 3500 "$f"; done
