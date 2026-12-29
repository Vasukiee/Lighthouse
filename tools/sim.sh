#!/usr/bin/env bash
# Gioca migliaia di partite senza schermo e stampa il rapporto sul bilanciamento.
# Uso: tools/sim.sh [--quick|--full|--modes M,M,...] [--seeds N] [--first-seed K] [--set percorso=valore ...]
#   --quick       ragionato, attento, casuale, Occhi conservati e tabella (predefinito, 8 semi per casella)
#   --full        tutti i modi e sconfitte rigiocate (15 semi per casella): dura circa un'ora
#   --modes       solo questi modi, 8 semi per casella: uno o due minuti l'uno. Quasi tutto il rapporto
#                 è un confronto con reasoned. Modi: reasoned attentive random saving cards defeats
#                 first:POTENZIAMENTO random:tower|hero|light|cards never:POTENZIAMENTO hero_first:POTENZIAMENTO
#                 (first per quelli del faro, never e hero_first per quelli dell'eroe; vedi simulate.gd)
#   --seeds       semi per casella: ogni modo di giocare fa 144×N partite, 24 squadre per 6 ordini dei boss
#   --heroes      solo le squadre di questi eroi, separati da virgole: tre fanno 36×N partite
#   --night       una o più notti della campagna, separate da virgole, con le loro squadre: una riga per notte, dentro o
#                 fuori dai traguardi, poi i dettagli. Solo reasoned, attentive e random se manca --modes. Non va con
#                 --heroes, --full o defeats
#   --games       con --night, quante partite per notte e per modo: 480 se mancano sia questo sia --seeds, che lì sono le
#                 partite per squadra. Si arrotonda per eccesso, perché ogni squadra ne giochi tante uguali. Ogni partita
#                 ha un seme suo: due giri sono indipendenti se i --first-seed distano almeno quante sono le partite
#   --nights      un file con altre notti, per quelle non ancora in notti.json: game/tests/dati/notti_intere.json
#   --processes   quante partite insieme, da 1 a 20. Se manca al massimo 12, e due meno dei processori
#   --first-seed  il primo seme, 1 se manca
#   --artifact    none, o un artefatto da avere sempre dalla prima offerta: per confrontarli a parità di semi
#   --set         valori da provare al posto di quelli dei dati, scritti in JSON
set -euo pipefail
cd "$(dirname "$0")/.."
# Le partite di una terna: i suoi 6 ordini per i 6 dei boss. Con quattro eroi le terne sono 4.
TRIO_CELLS=36
TRIOS=4
# I round di un lavoro di --night, pochi secondi: così anche una notte sola occupa tutti i processi.
NIGHT_JOB_ROUNDS=120
NIGHT_GAMES=480
MAX_PROCESSES=20
DEFEATS=200
DEFEATS_PER_JOB=2

usage() {
	sed -n '3,23s/^# //p' "$0" >&2
	exit 2
}

all_modes=(reasoned attentive random saving cards idle)
for id in mura riparazione lente sale riserva; do all_modes+=("first:$id"); done
for part in tower hero light cards; do all_modes+=("random:$part"); done
for id in pala_affilata fossa_profonda anime_inquiete sguardo_ardente pupilla_fissa memoria \
		lampada_rovente raggio_lungo fuoco_vivo bisturi_affilato filo_doppio sangue_freddo; do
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

default_seeds=8
modes=()
seeds=""
first_seed=1
artifact=""
heroes=""
nights=""
nights_file=""
games=""
processes=$(($(nproc) - 2))
processes=$((processes > 12 ? 12 : processes < 1 ? 1 : processes))
overrides=()
while [[ $# -gt 0 ]]; do
	case $1 in
		--quick) default_seeds=8; modes=(reasoned attentive random saving); shift ;;
		--full) default_seeds=15; modes=("${all_modes[@]}"); shift ;;
		--modes) default_seeds=8; choose_modes "${2:-}"; shift 2 ;;
		--seeds) seeds=${2:-}; [[ $seeds =~ ^[1-9][0-9]*$ ]] || usage; shift 2 ;;
		--first-seed) first_seed=${2:-}; [[ $first_seed =~ ^[0-9]+$ ]] || usage; shift 2 ;;
		--artifact) artifact=${2:-}; [[ $artifact =~ ^[a-z_]+$ ]] || usage; shift 2 ;;
		--heroes)
			heroes=${2:-}
			[[ $heroes =~ ^[a-z_]+(,[a-z_]+){2,3}$ ]] || usage
			[[ $heroes == *,*,*,* ]] || TRIOS=1
			shift 2 ;;
		--night) nights=${2:-}; [[ $nights =~ ^[1-9][0-9]*(,[1-9][0-9]*)*$ ]] || usage; shift 2 ;;
		--nights) nights_file=${2:-}; [[ -f $nights_file ]] || usage; nights_file=$(realpath "$nights_file"); shift 2 ;;
		--games) games=${2:-}; [[ $games =~ ^[1-9][0-9]*$ ]] || usage; shift 2 ;;
		--processes)
			processes=${2:-}
			[[ $processes =~ ^[1-9][0-9]?$ && $processes -le $MAX_PROCESSES ]] || usage
			shift 2 ;;
		--set)
			shift
			[[ ${1:-} == *=* ]] || usage
			while [[ ${1:-} == *=* ]]; do overrides+=("$1"); shift; done ;;
		*) usage ;;
	esac
done
cells=$((TRIO_CELLS * TRIOS))
if [[ -n $nights ]]; then
	[[ -z $heroes && (-z $games || -z $seeds) ]] && ! has_mode defeats || usage
	[[ -n $games || -n $seeds ]] || games=$NIGHT_GAMES
	[[ ${#modes[@]} -gt 0 ]] || modes=(reasoned attentive random)
else
	[[ -z $games && -z $nights_file ]] || usage
fi
[[ ${#modes[@]} -gt 0 ]] || modes=(reasoned attentive random saving)
[[ -n $seeds || -n $nights ]] || seeds=$default_seeds

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export out first_seed
printf -- '--set=%s\n' "${overrides[@]}" > "$out/overrides"
[[ ${#overrides[@]} -gt 0 ]] || : > "$out/overrides"
[[ -z $artifact ]] || echo "--artifact=$artifact" >> "$out/overrides"
[[ -z $heroes ]] || echo "--heroes=$heroes" >> "$out/overrides"
[[ -z $nights_file ]] || echo "--nights=$nights_file" >> "$out/overrides"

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
changed="Valori cambiati: ${overrides[*]:-nessuno}"

# I lavori di un modo: NOME, quante partite in tutto, quante per lavoro e le altre opzioni.
mode_jobs() {
	local from to
	for ((from = 0; from < $2; from += $3)); do
		to=$((from + $3))
		echo "$1-$from --from=$from --to=$((to < $2 ? to : $2)) ${*:4}"
	done
}

if [[ -n $nights ]]; then
	# Le squadre le conta il gioco. Senza una di queste notti ci si ferma qui.
	nights=$(tr , '\n' <<< "$nights" | awk '!seen[$0]++' | paste -sd ,)
	(run_job teams "--teams=$nights") || exit 2
	while read -r night teams rounds; do
		night_seeds=${seeds:-$(((games + teams - 1) / teams))}
		echo "night $night $teams $night_seeds" > "$out/night-$night"
		for mode in "${modes[@]}"; do
			mode_jobs "$night-$mode" $((teams * night_seeds)) $((NIGHT_JOB_ROUNDS / rounds)) "--mode=$mode --night=$night"
		done
	done < "$out/teams.rows" | run_jobs
	echo "${games:+Partite per notte: almeno $games}${seeds:+Partite per squadra: $seeds}, dal seme $first_seed. $changed${artifact:+ Artefatto: $artifact} Notte: $nights"
	while read -r night _; do
		cat "$out/night-$night" "$out/$night"-*.rows
	done < "$out/teams.rows" | python3 tools/sim_report.py
	exit
fi

# Un giro senza partite: con un valore sbagliato ci si ferma subito.
(run_job check)

for mode in "${modes[@]}"; do
	[[ $mode == defeats ]] || mode_jobs "$mode" $((cells * seeds)) "$TRIO_CELLS" "--mode=$mode"
done | run_jobs

report_options=(--seeds "$seeds" --cells "$cells")
if has_mode defeats; then
	report_options+=(--defeats)
	cat "$out"/reasoned-*.rows | python3 tools/sim_report.py --pick-defeats "$DEFEATS" \
		| xargs -r -n "$DEFEATS_PER_JOB" | while read -r numbers; do
			echo "defeats-${numbers// /-} --mode=defeats --runs=${numbers// /,}"
		done | run_jobs
fi

echo "Semi per casella: $seeds, dal $first_seed. $changed${artifact:+ Artefatto: $artifact}${heroes:+ Eroi: $heroes}"
cat "$out"/*.rows | python3 tools/sim_report.py "${report_options[@]}"
