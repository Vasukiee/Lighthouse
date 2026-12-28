#!/usr/bin/env python3
"""Rapporto sulle partite simulate: legge da stdin le righe JSON di game/sim/simulate.gd.

I margini sono al 95%. OK e FUORI guardano il valore stimato: se la soglia sta dentro il margine
servono più semi.
"""
import argparse
import json
import math
import random
import statistics
import sys
from collections import defaultdict

Z = 1.96
CELLS = 36
KILLS_TARGET = 15


def wins(rows):
    return sum(row["won"] for row in rows)


def rate(rows):
    return wins(rows) / len(rows)


def margin(won, total):
    """Metà dell'intervallo di Wilson: ha senso anche con zero vittorie o tutte."""
    p = won / total
    return Z / (1 + Z * Z / total) * math.sqrt(p * (1 - p) / total + Z * Z / (4 * total * total))


def percent(value, error=None, sign=False):
    text = f"{100 * value:{'+' if sign else ''}.1f}%"
    return text if error is None else f"{text} ± {100 * error:.1f}"


def rows_percent(rows):
    return percent(rate(rows), margin(wins(rows), len(rows)))


def short(ids):
    return "-".join(name[:3].capitalize() for name in ids)


def group(rows, key):
    result = defaultdict(list)
    for row in rows:
        result[key(row)].append(row)
    return result


def criterion(name, value, passed, target):
    print(f"  {'OK   ' if passed else 'FUORI'}  {name}: {value}  [{target}]")


def title(text):
    print(f"\n{text}")


def read_rows():
    modes = defaultdict(list)
    for line in sys.stdin:
        if line.startswith("{"):
            row = json.loads(line)
            modes[row["mode"]].append(row)
    for rows in modes.values():
        rows.sort(key=lambda row: row["number"])
    return modes


def pick_defeats(modes, count):
    """Un campione a caso, sempre lo stesso, tra tutte le sconfitte del ragionato."""
    lost = [row["number"] for row in modes["reasoned"] if not row["won"]]
    for number in random.Random(1).sample(lost, min(count, len(lost))):
        print(number)


def best_on_other_half(cells, orders):
    """Vittorie dell'ordine migliore, scelto su metà delle partite e misurato sull'altra metà."""
    results = []
    for chosen, measured in ((0, 1), (1, 0)):
        best = max(orders, key=lambda order: rate(cells[order][chosen::2]))
        results.append(rate(cells[best][measured::2]))
    return statistics.mean(results)


def report_difficulty(reasoned, chance):
    title("Vittorie")
    criterion("ragionato", rows_percent(reasoned), 0.4 <= rate(reasoned) <= 0.6, "tra 40% e 60%")
    criterion("a caso", rows_percent(chance), rate(chance) < 0.15, "meno di 15%")


def report_table(reasoned, seeds):
    table = group(reasoned, lambda row: (short(row["order"]), short(row["bosses"])))
    orders = list(dict.fromkeys(order for order, _ in table))
    bosses = list(dict.fromkeys(boss for _, boss in table))
    title("Tabella: ordine dei personaggi (righe) e dei boss (colonne)")
    print(" " * 13 + "".join(f"{boss:>13}" for boss in bosses) + f"{'media':>9}")
    by_order = group(reasoned, lambda row: short(row["order"]))
    for order in orders:
        cells = "".join(f"{100 * rate(table[order, boss]):>12.0f}%" for boss in bosses)
        print(f"  {order:<11}{cells}{100 * rate(by_order[order]):>8.0f}%")
    print(f"  margine di una casella: fino a ± {100 * margin(seeds / 2, seeds):.0f} punti")

    title("Ordini")
    means = {order: rate(rows) for order, rows in by_order.items()}
    error = max(margin(wins(rows), len(rows)) for rows in by_order.values())
    criterion("ogni ordine in media", f"da {percent(min(means.values()))} a {percent(max(means.values()))} ± {100 * error:.1f}",
              all(0.3 <= mean <= 0.7 for mean in means.values()), "tra 30% e 70%")
    best = {boss: max(orders, key=lambda order: rate(table[order, boss])) for boss in bosses}
    best_rows = [table[order, boss] for boss, order in best.items()]
    mean = statistics.mean(rate(rows) for rows in best_rows)
    error = math.sqrt(sum(margin(wins(rows), len(rows)) ** 2 for rows in best_rows)) / len(best_rows)
    criterion("ordine migliore per ogni ordine dei boss", percent(mean, error), mean >= 0.8, "almeno 80%")
    if seeds > 1:
        honest = statistics.mean(
            best_on_other_half({order: table[order, boss] for order in orders}, orders) for boss in bosses)
        print(f"         scelto su metà dei semi e misurato sull'altra: {percent(honest)}"
              " (il valore sopra è un po' alto: sceglie il massimo tra stime incerte)")
    above = {boss: sum(rate(table[order, boss]) > 0.6 for order in orders) for boss in bosses}
    criterion("ordini oltre il 60% per ogni ordine dei boss", ", ".join(f"{boss} {count}" for boss, count in above.items()),
              min(above.values()) >= 2, "almeno 2")
    worst = min(table.values(), key=rate)
    criterion("casella peggiore", rows_percent(worst), rate(worst) >= 0.25, "almeno 25%")


def report_cards(rows):
    title("Carte: vittorie quando è scelta, meno vittorie quando è proposta e non scelta (scelta a caso)")
    taken = defaultdict(list)
    refused = defaultdict(list)
    for row in rows:
        for offered, chosen in zip(row["offers"], row["taken"]):
            for card in offered:
                (taken if card == chosen else refused)[card].append(row)
    effects = {}
    for card in taken:
        if refused[card]:
            error = math.hypot(margin(wins(taken[card]), len(taken[card])), margin(wins(refused[card]), len(refused[card])))
            effects[card] = (rate(taken[card]) - rate(refused[card]), error)
    for card, (effect, error) in sorted(effects.items(), key=lambda item: -item[1][0]):
        criterion(card, percent(effect, error, sign=True), abs(effect) <= 0.15, "entro ±15 punti")


def paired(rows, base_rows):
    """Differenza di vittorie sugli stessi semi, con il suo margine."""
    changes = [row["won"] - base["won"] for row, base in zip(rows, base_rows)]
    return statistics.mean(changes), Z * statistics.stdev(changes) / math.sqrt(len(changes))


def report_purchases(modes):
    title("Acquisti: sempre lo stesso per primo, e differenza dal ragionato sugli stessi semi")
    for mode, rows in modes.items():
        if not mode.startswith("first:"):
            continue
        change, error = paired(rows, modes["reasoned"])
        criterion(mode.removeprefix("first:"), f"{rows_percent(rows)}, differenza {percent(change, error, sign=True)}",
                  change <= 0, "non più del ragionato")


def report_orders(reasoned, attentive):
    title("Ordini all'eroe: nessuno (ragionato) o dati con criterio (attento), stessi semi")
    print(f"  ragionato {rows_percent(reasoned)}, attento {rows_percent(attentive)}")
    change, error = paired(attentive, reasoned)
    criterion("attento meno ragionato", percent(change, error, sign=True), 0.05 <= change <= 0.2, "da +5 a +20 punti")


def report_eyes(reasoned, saving):
    title("Occhi: spesi subito (ragionato) o conservati per l'ultimo eroe, stessi semi")
    print(f"  spesi subito {rows_percent(reasoned)}, conservati {rows_percent(saving)}")
    change, error = paired(saving, reasoned)
    criterion("conservare meno spendere subito", percent(change, error, sign=True), abs(change) <= 0.1, "entro ±10 punti")
    print("  guadagnati per blocco (blocchi superati, ragionato)")
    for block in range(3):
        earned = [row["eyes"][block] for row in reasoned if len(row["eyes"]) > block]
        if earned:
            print(f"    blocco {block + 1}: media {statistics.mean(earned):.0f}, da {min(earned)} a {max(earned)}")


def report_defeats(rows):
    title("Partite perse vincibili con altre scelte, stesso seme e stessi boss")
    if not rows:
        print("  nessuna sconfitta da rigiocare")
        return
    won = sum(row["winner"] >= 0 for row in rows)
    criterion(f"su {len(rows)} sconfitte, entro 60 varianti", percent(won / len(rows), margin(won, len(rows))),
              won / len(rows) >= 0.9, "almeno 90%")
    by_order = sum(0 <= row["winner"] < 5 for row in rows)
    print(f"         bastava cambiare l'ordine: {percent(by_order / len(rows))}")


def report_rounds(reasoned):
    title("Uccisioni in 10 secondi")
    finished = [row for row in reasoned if row["won"]]
    if finished:
        reached = sum(row["most_kills"] >= KILLS_TARGET for row in finished)
        criterion(f"partite vinte con almeno {KILLS_TARGET}", percent(reached / len(finished), margin(reached, len(finished))),
                  0 < reached < len(finished), "possibile ma non sempre")
    kills = [row["most_kills"] for row in reasoned]
    print(f"         massimo {max(kills)}, mediana dei massimi di ogni partita {statistics.median(kills):.0f}")

    title("Danno al faro per nemico")
    damage = defaultdict(float)
    for row in reasoned:
        for enemy, amount in row["damage"].items():
            damage[enemy] += amount
    total = sum(damage.values())
    for enemy, amount in sorted(damage.items(), key=lambda item: -item[1]):
        print(f"  {enemy:<12}{100 * amount / total:>5.1f}%")

    title("Crescita media a fine blocco (blocchi superati)")
    growth = defaultdict(list)
    for row in reasoned:
        for block, (character, value) in enumerate(row["growth"], 1):
            growth[character, block].append(value)
    for character in sorted({key[0] for key in growth}):
        blocks = ", ".join(f"blocco {block} {100 * statistics.mean(growth[character, block]):.0f}%"
                           for block in (1, 2, 3) if growth[character, block])
        print(f"  {character:<12}{blocks}")

    title("Durata dei round superati")
    durations = [duration for row in reasoned for duration in row["durations"]]
    if durations:
        print(f"  mediana {statistics.median(durations):.1f} s")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seeds", type=int, help="semi per casella della tabella")
    parser.add_argument("--pick-defeats", type=int, metavar="N", help="stampa solo i numeri di N partite perse")
    args = parser.parse_args()
    modes = read_rows()
    if args.pick_defeats:
        pick_defeats(modes, args.pick_defeats)
        return
    for mode, rows in modes.items():
        if mode != "defeats" and len(rows) != CELLS * args.seeds:
            sys.exit(f"ERRORE: {mode}: {len(rows)} partite, attese {CELLS * args.seeds}")
    report_difficulty(modes["reasoned"], modes["random"])
    report_table(modes["reasoned"], args.seeds)
    report_orders(modes["reasoned"], modes["attentive"])
    report_eyes(modes["reasoned"], modes["saving"])
    if "cards" in modes:
        report_cards(modes["cards"])
        report_purchases(modes)
        report_defeats(modes["defeats"])
    report_rounds(modes["reasoned"])


main()
