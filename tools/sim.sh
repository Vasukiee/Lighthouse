#!/usr/bin/env bash
# Gioca migliaia di partite senza schermo e stampa il rapporto sul bilanciamento.
# Uso: tools/sim.sh [--quick|--full|--modes M,M,...] [--seeds N] [--first-seed K] [--set percorso=valore ...]
#   --quick       ragionato, attento, casuale, Occhi conservati e tabella 6×6 (predefinito, 30 semi per casella)
#   --full        tutti i modi e sconfitte rigiocate (60 semi per casella): dura circa 40 minuti
#   --modes       solo questi modi, 30 semi per casella: circa mezzo minuto l'uno. Quasi tutto il rapporto
#                 è un confronto con reasoned. Modi: reasoned attentive random saving cards defeats
#                 first:POTENZIAMENTO random:tower|hero|light|cards never:POTENZIAMENTO hero_first:POTENZIAMENTO
#                 (first per quelli del faro, never e hero_first per quelli dell'eroe; vedi simulate.gd)
#   --seeds       semi per casella: ogni modo di giocare fa 36×N partite
#   --first-seed  il primo seme, 1 se manca
#   --artifact    none, o un artefatto da avere sempre dalla prima offerta: per confrontarli a parità di semi
#   --set         valori da provare al posto di quelli dei dati, scritti in JSON
set -euo pipefail
cd "$(dirname "$0")/.."
CELLS=36
DEFEATS=200
DEFEATS_PER_JOB=2

usage() {
	sed -n '3,13s/^# //p' "$0" >&2
	exit 2
}

all_modes=(reasoned attentive random saving cards)
for id in mura riparazione lente sale riserva; do all_modes+=("first:$id"); done
for part in tower hero light cards; do all_modes+=("random:$part"); done
for id in pala_affilata fossa_profonda anime_inquiete sguardo_ardente pupilla_fissa memoria \
		lampada_rovente raggio_lungo fuoco_vivo; do
	all_modes+=("never:$id" "hero_first:$id")
done
# Non è un modo come gli altri: rigioca le sconfitte di reasoned.
all_modes+=(defeats)

# Legge i modi scelti, separati da virgole.
choose_modes() {
	local mode chosen
	[[ $1 =~ ^[a-z_:,]+$ && $1 != *, ]] || usage
	IFS=, read -ra chosen <<< "$1"
	modes=()
	for mode in "${chosen[@]}"; do
		[[ " ${all_modes[*]} " == *" $mode "* ]] || usage
		has_mode "$mode" || modes+=("$mode")
	done
	! has_mode defeats || has_mode reasoned || usage
}

has_mode() {
	[[ " ${modes[*]} " == *" $1 "* ]]
}

default_seeds=30
modes=(reasoned attentive random saving)
seeds=""
first_seed=1
artifact=""
overrides=()
while [[ $# -gt 0 ]]; do
	case $1 in
		--quick) default_seeds=30; modes=(reasoned attentive random saving); shift ;;
		--full) default_seeds=60; modes=("${all_modes[@]}"); shift ;;
		--modes) default_seeds=30; choose_modes "${2:-}"; shift 2 ;;
		--seeds) seeds=${2:-}; [[ $seeds =~ ^[1-9][0-9]*$ ]] || usage; shift 2 ;;
		--first-seed) first_seed=${2:-}; [[ $first_seed =~ ^[0-9]+$ ]] || usage; shift 2 ;;
		--artifact) artifact=${2:-}; [[ $artifact =~ ^[a-z_]+$ ]] || usage; shift 2 ;;
		--set)
			shift
			[[ ${1:-} == *=* ]] || usage
			while [[ ${1:-} == *=* ]]; do overrides+=("$1"); shift; done ;;
		*) usage ;;
	esac
done
[[ -n $seeds ]] || seeds=$default_seeds
processes=$(($(nproc) - 2))
processes=$((processes > 12 ? 12 : processes < 1 ? 1 : processes))

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export out first_seed
printf -- '--set=%s\n' "${overrides[@]}" > "$out/overrides"
[[ ${#overrides[@]} -gt 0 ]] || : > "$out/overrides"
[[ -z $artifact ]] || echo "--artifact=$artifact" >> "$out/overrides"

# Un lavoro: scrive le sue partite in $out/NUMERO.rows. Godot esce con 0 anche dopo un errore
# di script, quindi si guarda ciò che ha scritto. Il codice 255 ferma anche gli altri lavori.
run_job() {
	local rows=$out/$1.rows errors=$out/$1.errors overrides
	mapfile -t overrides < "$out/overrides"
	if ! timeout 900 godot --headless --no-header --path game -s sim/simulate.gd -- \
			"--first-seed=$first_seed" "${@:2}" "${overrides[@]}" > "$rows" 2> "$errors" || grep -q ERROR "$errors"; then
		echo "ERRORE nel lavoro $1" >&2
		cat "$errors" >&2
		exit 255
	fi
}
export -f run_job

# Legge un lavoro per riga: NOME OPZIONI...
run_jobs() {
	xargs -P "$processes" -L 1 bash -c 'run_job "$@"' _
}

if ! timeout 180 godot --headless --path game --import > "$out/import" 2>&1; then
	cat "$out/import" >&2
	exit 1
fi
# Un giro senza partite: con un valore sbagliato ci si ferma subito.
(run_job check)

total=$((CELLS * seeds))
for mode in "${modes[@]}"; do
	[[ $mode != defeats ]] || continue
	for ((from = 0; from < total; from += CELLS)); do
		echo "$mode-$from --mode=$mode --from=$from --to=$((from + CELLS))"
	done
done | run_jobs

report_options=(--seeds "$seeds")
if has_mode defeats; then
	report_options+=(--defeats)
	cat "$out"/reasoned-*.rows | python3 tools/sim_report.py --pick-defeats "$DEFEATS" \
		| xargs -r -n "$DEFEATS_PER_JOB" | while read -r numbers; do
			echo "defeats-${numbers// /-} --mode=defeats --runs=${numbers// /,}"
		done | run_jobs
fi

echo "Semi per casella: $seeds, dal $first_seed. Valori cambiati: ${overrides[*]:-nessuno}${artifact:+ Artefatto: $artifact}"
cat "$out"/*.rows | python3 tools/sim_report.py "${report_options[@]}"
