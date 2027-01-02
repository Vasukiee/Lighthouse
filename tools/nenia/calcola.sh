#!/usr/bin/env bash
# Lancia una resa e la sorveglia: se per 90 secondi non scrive niente, la ferma e riparte da dove era arrivata. Uso: calcola.sh SCRIPT CARTELLA ARGOMENTI...
# La scheda grafica ogni tanto si blocca: senza guardia si aspetta per niente.
s=$1; o=$2; shift 2; mkdir -p "$o"; export BLENDER_USER_RESOURCES=$o/cfg; cd "$(dirname "$0")"; log=$o/$(echo "$s $*" | tr ' /' '__').log
for turno in 1 2 3 4 5 6; do
  blender -b --factory-startup -P "$s" -- "$@" > "$log" 2>&1 & p=$!; visto=$(date +%s); prima=""
  while kill -0 $p 2>/dev/null; do sleep 3; ora=$(stat -c %s "$log"); [ "$ora" != "$prima" ] && { prima=$ora; visto=$(date +%s); }; limite=90; grep -q "## .* velo\|vestito" "$log" || limite=400; [ $(( $(date +%s) - visto )) -gt $limite ] && { echo "bloccata, riparte ($turno)"; kill -9 $p; break; }; done
  wait $p; [ $? -eq 0 ] && { echo "finita"; exit 0; }
done; echo "non finita"; exit 1
