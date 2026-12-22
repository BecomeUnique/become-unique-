"""Prezzi giornalieri: lettura, controlli e dati inventati per la demo."""

import csv
import random
from bisect import bisect_right
from datetime import date, timedelta
from pathlib import Path


class Serie:
    """Prezzi di un ETF in ordine di data, corretti per dividendi e frazionamenti."""

    def __init__(self, simbolo, righe):
        if not righe:
            raise ValueError(f"{simbolo}: nessun prezzo")
        self.simbolo = simbolo
        self.date = [r[0] for r in righe]
        self.aperture = [r[1] for r in righe]
        self.chiusure = [r[2] for r in righe]
        for prima, dopo in zip(self.date, self.date[1:]):
            if dopo <= prima:
                raise ValueError(f"{simbolo}: date doppie o fuori ordine ({dopo})")
        for giorno, apertura, chiusura in righe:
            if not (0 < apertura < float("inf") and 0 < chiusura < float("inf")):
                raise ValueError(f"{simbolo}: prezzo non valido il {giorno}")

    def quante(self, giorno):
        """Numero di giornate note alla chiusura di `giorno`."""
        return bisect_right(self.date, giorno)

    def indice(self, giorno):
        """Posizione della giornata, o None se quel giorno non c'è un prezzo."""
        n = self.quante(giorno)
        return n - 1 if n and self.date[n - 1] == giorno else None

    def salti(self, soglia=0.25):
        """Variazioni giornaliere sospette: spesso sono errori nei dati."""
        c = self.chiusure
        return [self.date[i] for i in range(1, len(c)) if abs(c[i] / c[i - 1] - 1) > soglia]


def leggi_csv(percorso, simbolo) -> Serie:
    righe = []
    with open(percorso, newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            chiusura = float(r["close"])
            righe.append((date.fromisoformat(r["date"]), float(r.get("open") or chiusura), chiusura))
    return Serie(simbolo, righe)


def scrivi_csv(percorso, serie):
    percorso = Path(percorso)
    percorso.parent.mkdir(parents=True, exist_ok=True)
    temporaneo = percorso.with_suffix(".tmp")
    with open(temporaneo, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["date", "open", "close"])
        w.writerows(zip(serie.date, serie.aperture, serie.chiusure))
    temporaneo.replace(percorso)


def carica_tutti(cartella, simboli):
    mancanti = [s for s in simboli if not (Path(cartella) / f"{s}.csv").exists()]
    if mancanti:
        raise FileNotFoundError(f"mancano i prezzi di {', '.join(mancanti)} in {cartella}")
    return {s: leggi_csv(Path(cartella) / f"{s}.csv", s) for s in simboli}


def inventa(simboli, anni=12, seme=7):
    """Prezzi CASUALI: servono a provare il programma, non a valutare la strategia."""
    caso = random.Random(seme)
    giorni, g = [], date(2012, 1, 2)
    while len(giorni) < anni * 252:
        if g.weekday() < 5:
            giorni.append(g)
        g += timedelta(days=1)
    serie = {}
    for s in simboli:
        deriva, vol, prezzo, righe = caso.uniform(0, 0.09), caso.uniform(0.05, 0.2), 50.0, []
        for g in giorni:
            apertura = prezzo * (1 + caso.gauss(0, vol / 50))
            prezzo = max(0.01, apertura * (1 + caso.gauss(deriva / 252, vol / 252**0.5)))
            righe.append((g, apertura, prezzo))
        serie[s] = Serie(s, righe)
    return serie
