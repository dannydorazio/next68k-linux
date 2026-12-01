#!/bin/sh
# Print the PID of the Previous that run-previous.sh started (RUN= as for
# it), or fail if that Previous no longer runs.  previous.pid outlives its
# Previous, and the system may since have given its PID to another process,
# even another Previous, so the process must also have this run's serial
# log open, as Previous does from just after it starts until it exits.
#
# usage: previous-pid.sh
top=$(cd "$(dirname "$0")/.." && pwd)
run=$top/${RUN:-out}
pid=$(cat "$run/previous.pid" 2>/dev/null) &&
	lsof -a -p "$pid" -Fn 2>/dev/null | grep -qxF "n$run/serial-a.log" &&
	echo "$pid"
