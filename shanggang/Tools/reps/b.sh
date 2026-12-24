cd /home/claude/sg/rep; rm -f rep.new; /opt/swift/usr/bin/swiftc -O -swift-version 5 -target-cpu haswell Reps.swift main.swift -o rep.new 2>&1 | grep -E "error" -A3 ; [ -f rep.new ] && mv rep.new rep
