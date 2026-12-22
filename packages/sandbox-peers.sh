# Prints the pid of peer group NAME's holder, whose namespaces its sandboxes join, starting
# it if needed. Stopping its unit kills every sandbox in the group.
name=${1:?usage: sandbox-peers NAME DIR}
dir=${2:?usage: sandbox-peers NAME DIR}
status="$dir/holder.json"
unit="claude-sandbox-peers-$name"

holder() {
  local pid ns
  pid=$(jq -er '."child-pid"' "$status" 2> /dev/null) || return 1
  ns=$(jq -er '."pid-namespace"' "$status" 2> /dev/null) || return 1
  # a stale file can name a reused pid, its namespace tells them apart
  [ "$(stat -L -c %i "/proc/$pid/ns/pid" 2> /dev/null)" = "$ns" ] || return 1
  echo "$pid"
}

holder && exit 0

# SIGKILL, as the holder ignores SIGTERM. If another sandbox started it first this
# fails, and its status shows up below.
systemd-run --user --quiet --collect --unit "$unit" \
  --description "claude-sandbox peers $name" \
  -p Type=forking -p KillSignal=SIGKILL -- \
  "$(command -v claude-sandbox-proxy)" peers-init "$status" 2> /dev/null || true

for _ in $(seq 100); do
  holder && exit 0
  sleep 0.05
done
echo "claude-sandbox: peer group holder did not start, see systemctl --user status $unit" >&2
exit 1
