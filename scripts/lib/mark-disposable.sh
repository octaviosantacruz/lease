#!/usr/bin/env bash
# Mark a PostgreSQL cluster that the caller has JUST created with initdb, so that tests run by OWNER_PID or by its
# descendants may modify it (products/testguard). Never run it against a cluster you did not create.
#   mark-disposable.sh OWNER_PID PSQL [connection arguments...]
set -Eeuo pipefail

owner="${1:?owner pid}"
shift

if [[ -r "/proc/$owner/stat" ]]; then
  stat="$(<"/proc/$owner/stat")"
  read -r -a fields <<<"${stat##*)}"
  start="ticks_${fields[19]}"
else
  start="$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$owner" | awk '{$1=$1; gsub(/ /, "_"); print}')"
fi
[[ -n "$start" ]] || { echo "mark-disposable: cannot read the owner process" >&2; exit 1; }

role=productkit_disposable_cluster
"$@" -X -q -v ON_ERROR_STOP=1 \
  -c "CREATE ROLE $role NOLOGIN" \
  -c "COMMENT ON ROLE $role IS 'productkit-disposable/v1 owner=$owner start=$start'"
