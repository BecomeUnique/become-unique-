"""Gli agenti. Ognuno ha un compito solo e spiega sempre il perché.

Tre analisti votano ogni ETF da 0 (stare fuori) a 1 (comprare), il coordinatore
trasforma i voti in pesi, il gestore del rischio può solo ridurli.

Sono regole fisse, non modelli linguistici: così lo storico si può ripetere
identico, e nessuno "ricorda" già come sono andati i mercati.
"""

from dataclasses import dataclass
from statistics import fmean, pstdev

GIORNI_ANNO = 252
STORIA_MINIMA = GIORNI_ANNO + 1


@dataclass(frozen=True)
class Parere:
    voto: float
    motivo: str


def rendimenti(prezzi):
    return [b / a - 1 for a, b in zip(prezzi, prezzi[1:])]


def volatilita(prezzi, giorni):
    """Oscillazione annualizzata degli ultimi `giorni` rendimenti."""
    return pstdev(rendimenti(prezzi[-giorni - 1:])) * GIORNI_ANNO**0.5


class AgenteTendenza:
    nome = "tendenza"

    def valuta(self, prezzi):
        media = fmean(prezzi[-200:])
        sopra = prezzi[-1] > media
        return Parere(float(sopra), f"prezzo {prezzi[-1] / media - 1:+.1%} rispetto alla media a 200 giorni")


class AgenteSlancio:
    """Rendimento a 12 mesi, escluso l'ultimo che tende a invertirsi."""

    nome = "slancio"

    def valuta(self, prezzi):
        r = prezzi[-22] / prezzi[-GIORNI_ANNO - 1] - 1
        return Parere(float(r > 0), f"{r:+.1%} nei 12 mesi, escluso l'ultimo")


class AgenteTurbolenza:
    nome = "turbolenza"

    def valuta(self, prezzi):
        mese, anno = volatilita(prezzi, 21), volatilita(prezzi, GIORNI_ANNO)
        voto = 1.0 if mese <= anno else anno / mese
        return Parere(voto, f"oscillazione {mese:.0%} nell'ultimo mese contro {anno:.0%} nell'anno")


class Coordinatore:
    """Più peso agli ETF tranquilli, ridotto in base ai voti degli analisti."""

    def __init__(self, analisti=None):
        self.analisti = analisti or [AgenteTendenza(), AgenteSlancio(), AgenteTurbolenza()]

    def proponi(self, storia):
        valutabili = {s: p for s, p in storia.items() if len(p) >= STORIA_MINIMA}
        pareri = {s: {a.nome: a.valuta(p) for a in self.analisti} for s, p in valutabili.items()}
        inversi = {s: 1 / max(volatilita(p, 63), 0.01) for s, p in valutabili.items()}
        totale = sum(inversi.values())
        pesi = {}
        for s in valutabili:
            convinzione = fmean(p.voto for p in pareri[s].values())
            pesi[s] = inversi[s] / totale * convinzione if convinzione >= 0.5 else 0.0
        return pesi, pareri


class GestoreRischio:
    """Ha l'ultima parola, e può soltanto ridurre."""

    def __init__(self, limiti):
        self.limiti = limiti

    def limita(self, pesi, storia):
        l, note = self.limiti, []
        nuovi = {s: min(p, l.peso_massimo) for s, p in pesi.items()}
        note += [f"{s}: ridotto al {l.peso_massimo:.0%} massimo" for s in pesi if pesi[s] > l.peso_massimo]
        attivi = {s: p for s, p in nuovi.items() if p > 0}
        if attivi:
            serie = [[p * r for r in rendimenti(storia[s][-64:])] for s, p in attivi.items()]
            vol = pstdev(map(sum, zip(*serie))) * GIORNI_ANNO**0.5
            if vol > l.volatilita_massima:
                nuovi = {s: p * l.volatilita_massima / vol for s, p in nuovi.items()}
                note.append(f"portafoglio troppo mosso ({vol:.0%} annuo): tutto ridotto in proporzione")
        totale = sum(nuovi.values())
        if totale > 1 - l.riserva_cassa:
            nuovi = {s: p * (1 - l.riserva_cassa) / totale for s, p in nuovi.items()}
        return nuovi, note


class Squadra:
    """Analisti, coordinatore e rischio insieme. Decide una volta al mese."""

    def __init__(self, limiti):
        self.coordinatore = Coordinatore()
        self.rischio = GestoreRischio(limiti)

    def decidi(self, storia, prima_volta):
        proposti, pareri = self.coordinatore.proponi(storia)
        pesi, note = self.rischio.limita(proposti, storia)
        spiegazione = {
            "pareri": {s: {n: [round(p.voto, 2), p.motivo] for n, p in v.items()} for s, v in pareri.items()},
            "rischio": note,
        }
        return pesi, spiegazione


class CompraETieni:
    """Termine di paragone: compra una volta e non tocca più niente."""

    def __init__(self, pesi):
        self.pesi = pesi

    def decidi(self, storia, prima_volta):
        return (dict(self.pesi) if prima_volta else None), {}
