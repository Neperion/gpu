# Throwaway: what the system says about Safari's GPU process since $1
log show --start "$1" --style compact --info --predicate '(process CONTAINS "WebKit.GPU" OR (process == "kernel" AND (sender CONTAINS "Paravirt" OR sender CONTAINS "IOGPU" OR eventMessage CONTAINS[c] "gpu")))' 2>/dev/null > /tmp/log.txt
wc -l /tmp/log.txt
echo "-- WebGPU, command buffers, the kernel's GPU driver"
grep "kernel\|WebGPU\|MSL\|ommand buffer\|Execution\|IOGPU\|kIOGPU\|Metal" /tmp/log.txt | grep -v "Compiling Shader\|bootstrap look\|PMRD" | cut -c12-600 | head -70
echo "-- GPU restarts"
sudo sh -c 'ls -tr /Library/Logs/DiagnosticReports/*.gpuRestart 2>/dev/null' > /tmp/restarts.txt; wc -l /tmp/restarts.txt
for f in $(head -3 /tmp/restarts.txt); do echo "== $f"; sudo cat "$f"; echo; done
sudo sh -c 'cat /Library/Logs/DiagnosticReports/*.gpuRestart 2>/dev/null' | grep -o '"signature" *: *[^,]*\|"restart_reason[a-z_]*" *: *[^,]*\|"process_name" *: *[^,]*' | sort | uniq -c | sort -rn | head -20
