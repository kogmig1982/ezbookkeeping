#!/bin/sh
for attempt in 1 2 3; do
  if timeout 4 wget -qO /dev/null http://127.0.0.1:8080/; then exit 0; fi
  sleep 3
done
# Signal only this container's application, after allowing for startup.
if [ -s /tmp/ebk.pid ] && [ $(( $(date +%s) - $(stat -c %Y /tmp/ebk.pid) )) -gt 60 ]; then
  read -r pid < /tmp/ebk.pid
  if [ "$pid" -gt 1 ] && [ "$(readlink /proc/$pid/exe)" = /ezbookkeeping/ezbookkeeping ]; then
    echo "HTTP check failed three times, restarting ezBookkeeping" >&2
    kill -TERM "$pid"
    sleep 6
    kill -KILL "$pid" 2>/dev/null || true
  fi
fi
exit 1
