#!/usr/bin/env bash
# Gioca una prova e la aggiunge a un registro: nome, semi, valori cambiati e tutti i criteri misurati.
# Uso: tools/sim_try.sh FILE NOME [opzioni di tools/sim.sh]
#   FILE   il registro, una riga per prova. Il rapporto intero finisce accanto: per prove.txt è prove-NOME.txt
#   NOME   mai usato prima in FILE: lettere, cifre, punti, trattini
# La riga si scrive per ultima e tutta insieme: una prova interrotta o fallita non tocca il registro.
set -euo pipefail

if [[ $# -lt 2 || ! $2 =~ ^[A-Za-z0-9._-]+$ ]]; then
	sed -n '3,6s/^# //p' "$0" >&2
	exit 2
fi
log=$1
name=$2
shift 2
if [[ -f $log ]] && cut -d ' ' -f 1 "$log" | grep -Fxq -- "$name"; then
	echo "ERRORE: in $log c'è già una prova $name" >&2
	exit 2
fi
report=${log%.txt}-$name.txt
partial=$report.parziale
# timeout manda il segnale due volte, al processo e al suo gruppo. Catturandolo la pulizia parte solo dopo che
# sim.sh è finito, e il secondo non uccide l'rm.
trap 'trap "" TERM INT; rm -f "$partial"' EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

"$(dirname "$0")/sim.sh" "$@" > "$partial"
# I criteri del rapporto, ognuno con il titolo della sua parte davanti e senza la soglia.
criteria=$(awk '
	/^[^ ]/ { part = $0; sub(/ *[:(].*/, "", part) }
	/^  (OK|FUORI|N\.D\.) / {
		status = $1
		sub(/^  [^ ]+ +/, "")
		sub(/  \[[^]]*\]$/, "")
		printf "%s%s, %s %s", (count++ ? "; " : ""), part, $0, status
	}' "$partial")
line="$name | $(head -n 1 "$partial") | $criteria"
mv "$partial" "$report"
printf '%s\n' "$line" >> "$log"
