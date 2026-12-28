#!/usr/bin/env bash
# Importa il progetto ed esegue i test. Uso: ./check.sh [filtro]
# Ogni file di test gira in un processo suo. Dei file falliti si vede tutto ciò che hanno scritto,
# degli altri solo le righe ERROR e WARNING: alcune le provocano apposta i test (test_db, test_save).
set -euo pipefail
cd "$(dirname "$0")"
MAX_PROCESSES=8

mkdir -p build
logs=$(mktemp -d build/check.XXXXXX)
trap 'rm -rf "$logs"' EXIT
export logs

if ! timeout 180 godot --headless --path game --import > "$logs/import" 2>&1; then
	cat "$logs/import"
	echo "ERRORE: import fallito"
	exit 1
fi
# Senza telefono collegato Godot si lamenta di adb: non è un errore del progetto.
if grep ERROR "$logs/import" | grep -v "cannot connect to daemon" > /dev/null; then
	cat "$logs/import"
fi

run_file() {
	local code=0
	timeout 600 godot --headless --path game -s tests/run.gd -- "--file=$1" "${@:2}" > "$logs/$1.log" 2>&1 || code=$?
	echo "$code" > "$logs/$1.code"
}
export -f run_file
find game/tests -maxdepth 1 -name 'test_*.gd' ! -name test_case.gd -printf '%f\n' | sort \
	| xargs -P "$MAX_PROCESSES" -I{} bash -c 'run_file "$@"' _ {} "$@"

executed=0
failed=0
failed_files=()
for log in "$logs"/*.log; do
	file=$(basename "$log" .log)
	code=$(< "$logs/$file.code")
	grep '^ok ' "$log" || true
	summary=$(grep -E '^[0-9]+ test eseguiti, [0-9]+ falliti$' "$log" | tail -n 1 || true)
	file_failed=0
	if [[ $summary =~ ^([0-9]+)\ test\ eseguiti,\ ([0-9]+) ]]; then
		executed=$((executed + BASH_REMATCH[1]))
		file_failed=${BASH_REMATCH[2]}
	fi
	# Un processo caduto conta come un test fallito.
	if [[ -z $summary || ($code -ne 0 && $file_failed -eq 0) ]]; then
		echo "FALLITO  $file: processo terminato con codice $code" >> "$log"
		executed=$((executed + 1))
		file_failed=1
	fi
	if [[ $file_failed -gt 0 ]]; then
		failed=$((failed + file_failed))
		failed_files+=("$log")
	else
		grep -E '^[A-Z ]*(ERROR|WARNING):' "$log" | sed "s/^/$file: /" || true
	fi
done
for log in "${failed_files[@]}"; do
	echo
	grep -vE '^(ok |Godot Engine v|[0-9]+ test eseguiti)' "$log" || true
done
echo "$executed test eseguiti, $failed falliti"
if [[ $executed -eq 0 ]]; then
	echo "ERRORE: nessun test eseguito"
fi
[[ $failed -eq 0 && $executed -gt 0 ]]
