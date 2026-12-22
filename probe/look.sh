# Throwaway: what the system says about the GPU since $1
log show --start "$1" --style compact --info --predicate '(process CONTAINS "WebKit.GPU" OR process == "swift-frontend" OR process == "bundle" OR process == "kernel") AND (sender CONTAINS "ParavirtGPU" OR eventMessage CONTAINS "Execution of the command buffer" OR eventMessage CONTAINS "Info Command Buffer")' 2>/dev/null | cut -c12-260 > /tmp/log.txt
wc -l < /tmp/log.txt; head -12 /tmp/log.txt
