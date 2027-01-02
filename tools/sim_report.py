#!/usr/bin/env python3
"""Rapporto sulle partite simulate: legge da stdin le righe JSON di game/sim/simulate.gd.

Stampa solo le parti di cui ha i modi. I margini sono al 95%. OK e FUORI guardano il valore stimato: se
la soglia sta dentro il margine servono più semi. N.D. vuol dire che nessuna partita permette di misurarlo.
"""
import argparse
import json
import math
import random
import statistics
import sys
from collections import defaultdict

Z = 1.96
KILLS_TARGET = 18  # come "Mietitura", game/data/obiettivi.json
ROUNDS_PER_BLOCK = 5
BLOCKS = 3
# Prima di questo round nessuno deve aver visto tutte le creature comuni.
LAST_NEW_ROUND = 14
# Quanto può costare rinunciare a un potenziamento dell'eroe, o comprarlo sempre per primo.
HERO_LIMIT = 0.15
# Quanto possono distare in media le squadre con un eroe da quelle senza, e tra quali vittorie sta ogni squadra (ragionato).
TEAM_LIMIT = 0.1
TEAM_RANGE = (0.4, 0.9)
# Le notti della campagna: fino a quale notte vale, e tra quanto e quanto deve vincere il ragionato.
NIGHT_TARGETS = ((6, 0.9, 1), (14, 0.8, 0.92), (22, 0.72, 0.85), (27, 0.65, 0.78), (30, 0.55, 0.7))
# Da questo numero in su le notti sono in Esperto: la 201 è la prima.
EXPERT_AFTER = 200
EXPERT_TARGET = (0.30, 0.48)
EXPERT_RANDOM = 0.20
# Quanto almeno ogni squadra, e quanto nelle ultime notti.
NIGHT_TEAM = 0.4
LAST_NIGHTS = 28
LAST_NIGHTS_TEAM = 0.3
# Di una notte con più squadre di così si elencano solo le peggiori.
TEAMS_SHOWN = 6
# Quanto deve guadagnare chi dà ordini e da quale notte; se vince già così tanto non c'è più spazio per farlo.
ORDERS_FROM = 7
ORDERS_GAIN = 0.05
ORDERS_FULL = 0.95
# Quanto al massimo vince chi sceglie a caso: fino a quale notte vale, e quanto. Nelle prime non conta.
RANDOM_FROM = 7
RANDOM_TARGETS = ((14, 0.5), (27, 0.4), (30, 0.3))
# Da quale vittoria in su una notte ha 1, 2, 3 o 4 lune. Sotto ne ha 5.
MOONS = (0.95, 0.85, 0.75, 0.62)
NAMES = {"reasoned": "ragionato", "attentive": "attento", "random": "a caso"}
CHOICES = {"tower": "acquisti del faro", "hero": "acquisti dell'eroe", "light": "luce", "cards": "carte"}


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
    """`passed` è None se non si può misurare."""
    status = "N.D." if passed is None else "OK" if passed else "FUORI"
    print(f"  {status:<5}  {name}: {value}  [{target}]")


def title(text):
    print(f"\n{text}")


def read_rows():
    """Restituisce (modi della partita libera, notte → (modi, squadre, partite per squadra)). Le partite di una notte seguono una riga
    «night NOTTE SQUADRE PARTITE»."""
    free = modes = defaultdict(list)
    nights = {}
    for line in sys.stdin:
        if line.startswith("night "):
            night, cells, seeds = map(int, line.split()[1:])
            modes = defaultdict(list)
            nights[night] = (modes, cells, seeds)
        elif line.startswith("{"):
            row = json.loads(line)
            modes[row["mode"]].append(row)
    for played in [free] + [night[0] for night in nights.values()]:
        for rows in played.values():
            rows.sort(key=lambda row: row["number"])
    return free, nights


def check_rows(modes, cells, seeds):
    """Si ferma se manca qualche partita, o se i modi non hanno giocato le stesse."""
    orders = {}
    for mode, rows in modes.items():
        if mode == "defeats":
            continue
        if len(rows) != cells * seeds:
            sys.exit(f"ERRORE: {mode}: {len(rows)} partite, attese {cells * seeds}")
        for row in rows:
            cell = (row["order"], row["bosses"])
            if orders.setdefault(row["number"], cell) != cell:
                sys.exit(f"ERRORE: {mode}: la partita {row['number']} non ha gli stessi ordini degli altri modi")


def pick_defeats(modes, count):
    """Un campione a caso, sempre lo stesso, tra tutte le sconfitte del ragionato."""
    lost = [row["number"] for row in modes["reasoned"] if not row["won"]]
    for number in random.Random(1).sample(lost, min(count, len(lost))):
        print(number)


def paired(rows, base_rows):
    """Differenza di vittorie sugli stessi semi, con il suo margine."""
    changes = [row["won"] - base["won"] for row, base in zip(rows, base_rows)]
    error = Z * statistics.stdev(changes) / math.sqrt(len(changes)) if len(changes) > 1 else 0.0
    return statistics.mean(changes), error


def best_on_other_half(cells, orders):
    """Vittorie dell'ordine migliore, scelto su metà delle partite e misurato sull'altra metà."""
    results = []
    for chosen, measured in ((0, 1), (1, 0)):
        best = max(orders, key=lambda order: rate(cells[order][chosen::2]))
        results.append(rate(cells[best][measured::2]))
    return statistics.mean(results)


def order_weight(table, orders, bosses):
    """Vittorie dell'ordine migliore meno quelle del peggiore, in media sugli ordini dei boss, con il margine.
    I due si scelgono su metà delle partite e si misurano sull'altra metà, e poi al contrario."""
    changes = []
    errors = []
    for boss in bosses:
        for chosen, measured in ((0, 1), (1, 0)):
            def on_chosen(order):
                return rate(table[order, boss][chosen::2])
            best = table[max(orders, key=on_chosen), boss][measured::2]
            worst = table[min(orders, key=on_chosen), boss][measured::2]
            changes.append(rate(best) - rate(worst))
            errors += [margin(wins(best), len(best)), margin(wins(worst), len(worst))]
    return statistics.mean(changes), math.hypot(*errors) / len(changes)


def report_difficulty(reasoned, attentive, chance):
    title("Vittorie")
    if reasoned:
        criterion("ragionato", rows_percent(reasoned), 0.7 <= rate(reasoned) <= 0.78, "tra 70% e 78%")
    if attentive:
        criterion("attento", rows_percent(attentive), 0.8 <= rate(attentive) <= 0.88, "tra 80% e 88%")
    if chance:
        criterion("a caso", rows_percent(chance), rate(chance) < 0.4, "meno di 40%")
    report_lost(reasoned, "ragionato")
    report_lost(attentive, "attento")


def report_lost(rows, name):
    """In quali round si perde."""
    lost = [row["round"] for row in rows if not row["won"]]
    if lost:
        between = sum(number % ROUNDS_PER_BLOCK != 0 for number in lost) / len(lost)
        print(f"         {name}, sconfitte tra un boss e l'altro: {percent(between)}; per round: "
              + ", ".join(f"{number}: {percent(lost.count(number) / len(lost))}" for number in sorted(set(lost))))


def night_target(night):
    """Tra quanto e quanto deve vincere il ragionato."""
    if night > EXPERT_AFTER:
        return EXPERT_TARGET
    return next(limits for last, *limits in NIGHT_TARGETS if night <= last)


def night_checks(modes, night):
    """I traguardi di una notte che si possono misurare: chiave → (valore, passato, soglia da mostrare, in dubbio). In
    dubbio vuol dire fuori, ma con la soglia dentro il margine. L'attento e il caso contano dal secondo capitolo."""
    checks = {}
    low, high = night_target(night)
    reasoned = modes.get("reasoned")
    if reasoned:
        value, error = rate(reasoned), margin(wins(reasoned), len(reasoned))
        checks["ragionato"] = (rows_percent(reasoned), low <= value <= high,
                               f"almeno {low:.0%}" if high == 1 else f"tra {low:.0%} e {high:.0%}",
                               value + error >= low and value - error <= high)
        teams = group(reasoned, lambda row: short(row["order"]))
        worst = min(teams, key=lambda team: rate(teams[team]))
        value, error = rate(teams[worst]), margin(wins(teams[worst]), len(teams[worst]))
        least = NIGHT_TEAM if night < LAST_NIGHTS else LAST_NIGHTS_TEAM
        checks["squadra peggiore"] = (f"{worst} {rows_percent(teams[worst])}", value >= least, f"almeno {least:.0%}",
                                      value + error >= least)
    if night >= ORDERS_FROM and reasoned and "attentive" in modes:
        attentive = rate(modes["attentive"])
        change, error = paired(modes["attentive"], reasoned)
        # Se nessuna partita è diversa il margine sarebbe zero anche con una sola: vale quello di Wilson per zero su N.
        error = max(error, Z * Z / (len(reasoned) + Z * Z))
        checks["attento"] = (percent(change, error, sign=True), change >= ORDERS_GAIN or attentive >= ORDERS_FULL,
                             f"almeno +5 punti sul ragionato, o {ORDERS_FULL:.0%}", change + error >= ORDERS_GAIN)
    if night >= RANDOM_FROM and "random" in modes:
        rows = modes["random"]
        most = EXPERT_RANDOM if night > EXPERT_AFTER else next(limit for last, limit in RANDOM_TARGETS if night <= last)
        checks["a caso"] = (rows_percent(rows), rate(rows) <= most, f"al massimo {most:.0%}",
                            rate(rows) - margin(wins(rows), len(rows)) <= most)
    return checks


def moons(reasoned):
    return 1 + sum(rate(reasoned) < step for step in MOONS)


def report_nights(nights):
    """Una riga per notte: vittorie, squadra peggiore, traguardo del ragionato ed esito."""
    title("Notti")
    row = "{:>5} {:>7} {:>7}  {:<13} {:<10} {:<13} {:<13} {:<28} {:>4}  {}".format
    print(row("notte", "squadre", "partite", "ragionato", "traguardo", "attento", "a caso", "squadra peggiore", "lune", "esito"))
    for night, (modes, cells, seeds) in nights.items():
        checks = night_checks(modes, night)
        outside = [name + "?" * doubtful for name, (_, passed, _, doubtful) in checks.items() if not passed]
        won = {mode: rows_percent(modes[mode]) if mode in modes else "-" for mode in NAMES}
        low, high = night_target(night)
        print(row(night, cells, cells * seeds, won["reasoned"], f"{100 * low:.0f}-{100 * high:.0f}%", won["attentive"], won["random"],
                  checks["squadra peggiore"][0] if "reasoned" in modes else "-",
                  moons(modes["reasoned"]) if "reasoned" in modes else "-",
                  "FUORI: " + ", ".join(outside) if outside else "dentro" if checks else "-"))
    print("  ? = fuori, ma la soglia sta dentro il margine: servono più partite")


def report_night(modes, night):
    """Una notte della campagna in dettaglio: vittorie per modo e per squadra, e in che round si perde."""
    ordered = [mode for mode in NAMES if mode in modes] + [mode for mode in modes if mode not in NAMES]
    title(f"Notte {night}, vittorie")
    for name, (value, passed, target, _) in night_checks(modes, night).items():
        criterion("attento meno ragionato" if name == "attento" else name, value, passed, target)
    for mode in ordered:
        teams = group(modes[mode], lambda row: short(row["order"]))
        shown = "ogni squadra"
        if len(teams) > TEAMS_SHOWN:
            shown = f"le {TEAMS_SHOWN} squadre peggiori"
            teams = dict(sorted(teams.items(), key=lambda item: rate(item[1]))[:TEAMS_SHOWN])
        print(f"         {NAMES.get(mode, mode)}: {rows_percent(modes[mode])}; {shown}: "
              + ", ".join(f"{team} {rows_percent(rows)}" for team, rows in teams.items()))
    if "reasoned" in modes:
        print(f"         lune: {moons(modes['reasoned'])}")
    for mode in ordered:
        report_lost(modes[mode], NAMES.get(mode, mode))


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
              all(TEAM_RANGE[0] <= mean <= TEAM_RANGE[1] for mean in means.values()), "tra 40% e 90%")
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


def report_teams(rows, name):
    """Solo se le squadre non hanno tutte gli stessi eroi: quanto cambia avere un eroe, e in che posto."""
    heroes = list(dict.fromkeys(hero for row in rows for hero in row["order"]))
    if all(len(row["order"]) == len(heroes) for row in rows):
        return
    title(f"Squadre ({name})")
    for hero in heroes:
        with_it = [row for row in rows if hero in row["order"]]
        without = [row for row in rows if hero not in row["order"]]
        change = rate(with_it) - rate(without)
        error = math.hypot(margin(wins(with_it), len(with_it)), margin(wins(without), len(without)))
        places = group(with_it, lambda row: row["order"].index(hero))
        where = ", ".join(f"{place + 1}° {percent(rate(places[place]))}" for place in sorted(places))
        criterion(f"{hero}: con {percent(rate(with_it))} ({where}), senza {percent(rate(without))}",
                  percent(change, error, sign=True), abs(change) <= TEAM_LIMIT, "entro 10 punti")
    teams = {team: rate(played) for team, played in group(rows, lambda row: short(row["order"])).items()}
    worst, best = min(teams, key=teams.get), max(teams, key=teams.get)
    value = f"da {percent(teams[worst])} ({worst}) a {percent(teams[best])} ({best})"
    # Il traguardo di ogni squadra vale per il ragionato: per gli altri è solo un'informazione.
    if name == "ragionato":
        criterion("ogni squadra", value, teams[worst] >= TEAM_RANGE[0] and teams[best] <= TEAM_RANGE[1], "tra 40% e 90%")
    else:
        print(f"         ogni squadra: {value}")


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


def report_weights(modes, seeds):
    title("Quanto pesano le scelte: vittorie del ragionato meno quelle di chi ne sbaglia una, stessi semi")
    reasoned = modes["reasoned"]
    if seeds > 1:
        table = group(reasoned, lambda row: (short(row["order"]), short(row["bosses"])))
        order, order_error = order_weight(table, *(list(dict.fromkeys(names)) for names in zip(*table)))
        print(f"         ordine: {percent(order, order_error, sign=True)}"
              " (il migliore meno il peggiore per ogni ordine dei boss, scelti su metà dei semi e misurati sull'altra)")
        if "random" in modes:
            loss, error = paired(modes["random"], reasoned)
            ratio = f"{100 * -loss / order:.0f}%" if order > 0 else "l'ordine non pesa"
            criterion("scelte in partita rispetto all'ordine",
                      f"{ratio} (scelte {percent(0 - loss, error, sign=True)}, ordine {percent(order, order_error, sign=True)})",
                      -loss >= 0.75 * order, "almeno 75%")
    for part, name in CHOICES.items():
        if f"random:{part}" in modes:
            loss, error = paired(modes[f"random:{part}"], reasoned)
            criterion(f"{name} a caso", percent(0 - loss, error, sign=True), -loss >= 0.05, "almeno 5 punti")


def report_hero_upgrades(modes):
    title("Potenziamenti dell'eroe: differenza dal ragionato sugli stessi semi")
    for upgrade in dict.fromkeys(mode.split(":")[1] for mode in modes if mode.startswith(("never:", "hero_first:"))):
        never = never_error = None
        if f"never:{upgrade}" in modes:
            never, never_error = paired(modes[f"never:{upgrade}"], modes["reasoned"])
            criterion(f"{upgrade}, rinunciandoci", percent(never, never_error, sign=True), never > -HERO_LIMIT,
                      "non obbligatorio: costa meno di 15 punti")
        if f"hero_first:{upgrade}" in modes:
            first, error = paired(modes[f"hero_first:{upgrade}"], modes["reasoned"])
            passed = first >= -HERO_LIMIT
            if passed:
                passed = None if never is None else never <= never_error
            criterion(f"{upgrade}, sempre come primo acquisto", percent(first, error, sign=True), passed,
                      "non ignorabile: non perde più di 15 punti, e rinunciarci non guadagna oltre il margine")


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
    criterion("attento meno ragionato", percent(change, error, sign=True), change >= 0.05, "almeno +5 punti")


def report_eyes(reasoned, saving):
    if saving:
        title("Occhi: spesi subito (ragionato) o conservati per l'ultimo eroe, stessi semi")
        print(f"  spesi subito {rows_percent(reasoned)}, conservati {rows_percent(saving)}")
        change, error = paired(saving, reasoned)
        # Solo un'informazione: gli Occhi spesi tornano, quindi spendere subito è sempre giusto.
        print(f"  conservare meno spendere subito: {percent(change, error, sign=True)}")
    else:
        title("Occhi")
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


def completed_rounds(row):
    return row["round"] if row["won"] else row["round"] - 1


def first_rounds(row, common):
    """Creatura comune → round della prima comparsa in questa partita."""
    return {name: min(row["appeared"][name]) for name in common if row["appeared"][name]}


def longest_wait(row, common):
    """La serie più lunga di round superati senza una comune nuova né un boss, come elenco di round."""
    news = set(first_rounds(row, common).values())
    news.update(number for boss in row["bosses"] for number in row["appeared"][boss])
    longest = current = []
    for number in range(1, completed_rounds(row) + 1):
        current = [] if number in news else current + [number]
        longest = max(longest, current, key=len)
    return longest


def report_creatures(reasoned, chance):
    title("Creature: prima comparsa, partite che le scoprono, round diversi in una partita completa")
    rows = reasoned + chance
    full = [row for row in rows if row["won"]]
    creatures = list(rows[0]["appeared"])
    # La Nenia e il Relitto possono mancare da tutte, e i suoi arrivano solo con lui: nessuno di loro è una creatura comune.
    special = {boss for row in rows for boss in row["bosses"]} | {"nenia", "relitto", "rematore", "calafato"}
    common = [name for name in creatures if name not in special]
    often = {}
    appearances = {name: sorted(min(row["appeared"][name]) for row in rows if row["appeared"][name]) for name in creatures}
    for name, firsts in sorted(appearances.items(), key=lambda item: (item[1] or [math.inf], item[0])):
        if not firsts:
            print(f"  {name:<12} mai comparsa")
            continue
        spread = ", ".join(f"{number}: {100 * firsts.count(number) / len(firsts):.0f}%" for number in dict.fromkeys(firsts))
        found = ", ".join(f"{label} {percent(sum(bool(row['seen'][name]) for row in group_rows) / len(group_rows))}"
                          for label, group_rows in (("ragionato", reasoned), ("a caso", chance)) if group_rows)
        line = f"  {name:<12} dal round {firsts[0]} ({spread}); la scopre: {found}"
        if full:
            often[name] = statistics.mean(len(row["appeared"][name]) for row in full)
            line += f"; in {often[name]:.1f} round"
        print(line)

    # I boss qui non contano: il terzo arriva solo all'ultimo round, e ognuno compare una volta sola.
    early = [row for row in rows if not row["won"] and row["round"] < LAST_NEW_ROUND]
    complete = sum(all(row["seen"][name] for name in common) for row in early)
    criterion(f"comuni viste tutte prima del round {LAST_NEW_ROUND}",
              f"{complete} partite su {len(early)}" if early else "nessuna partita finita prima",
              complete == 0 if early else None, "nessuna")

    wait = max((longest_wait(row, common) for row in rows), key=len)
    passed = False if len(wait) > 3 else True if full else None
    where = f", dal {wait[0]} al {wait[-1]}" if wait else ""
    criterion("attesa più lunga senza novità", "nessuna partita completa" if passed is None else f"{len(wait)} round{where}",
              passed, "al massimo 3 round")

    fewest = {}
    for row in rows:
        firsts = first_rounds(row, common).values()
        for block in range(completed_rounds(row) // ROUNDS_PER_BLOCK):
            new = sum((number - 1) // ROUNDS_PER_BLOCK == block for number in firsts)
            fewest[block] = min(new, fewest.get(block, new))
    passed = False if 0 in fewest.values() else True if len(fewest) == BLOCKS else None
    criterion("comuni nuove in ogni blocco",
              ", ".join(f"blocco {block + 1} {fewest[block]}" for block in sorted(fewest)) or "nessun blocco completo",
              passed, "almeno 1, in ogni partita")

    rarest = min(common, key=lambda name: often.get(name, 0))
    criterion("round diversi della comune più rara",
              f"{rarest} {often.get(rarest, 0):.1f}" if full else "nessuna partita completa",
              often.get(rarest, 0) >= 2 if full else None, "almeno 2 in media")


def report_cap(reasoned):
    blocks = [[sum(row["hits"][block][i] for row in reasoned if len(row["hits"]) > block) for i in (0, 1)]
              for block in range(BLOCKS)]
    if not any(count for count, _ in blocks):
        return
    title("Tetto del danno (ragionato)")
    print("  colpi al tetto: " + ", ".join(f"blocco {block} {percent(capped / count)}"
                                          for block, (count, capped) in enumerate(blocks, 1) if count))
    print("  danno in più dato dall'ultimo livello del danno, nell'ultimo blocco, a chi lo ha comprato:")
    reached = [row for row in reasoned if len(row["hits"]) == BLOCKS]
    for hero, rows in sorted(group(reached, lambda row: row["order"][-1]).items()):
        bought = [row["last_level"] for row in rows if row["last_level"][1] > 0]
        gain = percent(sum(with_it for with_it, _ in bought) / sum(without for _, without in bought) - 1, sign=True) \
            if bought else "mai comprato"
        print(f"    {hero} {gain} ({len(bought)} partite su {len(rows)})")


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
    parser.add_argument("--cells", type=int, default=36, help="caselle della tabella: squadre per ordini dei boss")
    parser.add_argument("--defeats", action="store_true", help="le sconfitte sono state rigiocate")
    parser.add_argument("--pick-defeats", type=int, metavar="N", help="stampa solo i numeri di N partite perse")
    args = parser.parse_args()
    modes, nights = read_rows()
    if args.pick_defeats:
        pick_defeats(modes, args.pick_defeats)
        return
    if nights:
        for played in nights.values():
            check_rows(*played)
        report_nights(nights)
        for night, played in nights.items():
            report_night(played[0], night)
        return
    check_rows(modes, args.cells, args.seeds)
    reasoned = modes.get("reasoned", [])
    chance = modes.get("random", [])
    if reasoned or chance:
        report_difficulty(reasoned, modes.get("attentive", []), chance)
    if reasoned:
        report_table(reasoned, args.seeds)
        report_teams(reasoned, "ragionato")
        if "attentive" in modes:
            report_teams(modes["attentive"], "attento")
        report_weights(modes, args.seeds)
        if "attentive" in modes:
            report_orders(reasoned, modes["attentive"])
        report_eyes(reasoned, modes.get("saving"))
        if any(mode.startswith(("never:", "hero_first:")) for mode in modes):
            report_hero_upgrades(modes)
    if "cards" in modes:
        report_cards(modes["cards"])
    if reasoned and any(mode.startswith("first:") for mode in modes):
        report_purchases(modes)
    if args.defeats:
        report_defeats(modes.get("defeats", []))
    if reasoned or chance:
        report_creatures(reasoned, chance)
    if reasoned:
        report_cap(reasoned)
        report_rounds(reasoned)


main()
