# Prints a fresh per-session dir under ${TMPDIR:-/tmp}/NAME-UID, on disk so it doesn't
# fill $XDG_RUNTIME_DIR. The launcher deletes it on exit, this removes the ones left by
# sessions killed before their cleanup ran.
name=${1:?usage: sandbox-run-dir NAME PID}
owner=${2:?usage: sandbox-run-dir NAME PID}
root="${TMPDIR:-/tmp}/$name-$(id -u)"

[ -d "$root" ] || mkdir -m 700 "$root"
# /tmp is shared, refuse a dir someone else created first
if [ ! -O "$root" ] || [ -L "$root" ]; then
  echo "$name: $root is not owned by $(id -un)" >&2
  exit 1
fi

for dir in "$root"/*/; do
  pid=$(cat "$dir/owner" 2> /dev/null) || continue
  kill -0 "$pid" 2> /dev/null && continue
  # some tools leave read-only dirs behind, like Go's module cache
  chmod -R u+w "$dir" 2> /dev/null || true
  rm -rf "$dir"
done

dir=$(mktemp -d -p "$root")
echo "$owner" > "$dir/owner"
echo "$dir"
