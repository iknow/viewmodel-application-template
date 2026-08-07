{ writeShellScriptBin }:

writeShellScriptBin "waitfor" ''
  set -euo pipefail

  service=$1
  cmd=$2
  retry_times=$3
  retry_wait=$4

  echo "[$service] Waiting for $cmd to succeed"

  count=0
  while [ $count -lt "$retry_times" ]; do
    count=$((count + 1))
    if $cmd; then
      echo "[$service] ready!"
      exit 0
    else
      echo "[$service] not yet ready, will retry in $retry_wait secs"
      sleep "$retry_wait"
    fi
  done

  echo "[$service] Giving up waiting for $cmd"
  exit 1
''
