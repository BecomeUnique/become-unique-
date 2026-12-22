"""Prova sullo storico e verdetto rispetto al non fare niente."""

from dataclasses import dataclass
from datetime import date
from statistics import pstdev

from .agenti import GIORNI_ANNO, STORIA_MINIMA, CompraETieni, Squadra, rendimenti
from .motore import Motore, Stato

ANNI_MINIMI = 5


@dataclass(frozen=True)
class Risultato:
    nome: str
    inizio: str
    fine: str
    finale_netto: float
    rendimento_annuo: float
    volatilita: float
    perdita_peggiore: float
    operazioni: int
    costi: float
    tasse: float
    fermato: str | None
    curva: tuple


def _anni(inizio, fine):
    return (date.fromisoformat(fine) - date.fromisoformat(inizio)).days / 365.25


def perdita_peggiore(valori):
    picco, peggiore = valori[0], 0.0
    for v in valori:
        picco = max(picco, v)
        peggiore = max(peggiore, 1 - v / picco)
    return peggiore


def _prova(nome, motore, capitale, giorni):
    blocchi = []
    motore.giornale = lambda e: blocchi.append(e["data"]) if e["tipo"] == "blocco" else None
    st = motore.avanza(Stato(cassa=capitale), giorni)
    costi_uscita, tasse_uscita = motore.spese_di_uscita(st)
    curva = [v for _, v in st.storia]
    netto = motore.valore_netto(st)
    inizio, fine = st.storia[0][0], st.storia[-1][0]
    return Risultato(
        nome, inizio, fine, netto,
        (netto / capitale) ** (1 / _anni(inizio, fine)) - 1,
        pstdev(rendimenti(curva)) * GIORNI_ANNO**0.5,
        perdita_peggiore(curva), st.operazioni, st.costi_pagati + costi_uscita,
        st.tasse_pagate + tasse_uscita, blocchi[0] if blocchi else None, tuple(curva),
    )


def confronta(serie, cfg):
    """Agenti, ETF di confronto e tutti gli ETF in parti uguali: stessi giorni, stessi costi."""
    inizio = max(s.date[min(STORIA_MINIMA, len(s.date)) - 1] for s in serie.values())
    fine = min(s.date[-1] for s in serie.values())
    corte = [s.simbolo for s in serie.values() if len(s.date) < STORIA_MINIMA]
    if corte:
        raise ValueError(f"servono almeno {STORIA_MINIMA} giornate; troppo pochi dati per {', '.join(corte)}")

    r = cfg.rischio
    agenti = Motore(serie, Squadra(r), cfg.costi, r.soglia_ordine, r.perdita_massima)
    giorni = [g for g in agenti.calendario() if inizio <= g <= fine]
    if len(giorni) < GIORNI_ANNO:
        raise ValueError("dopo l'anno di preparazione resta meno di un anno su cui fare la prova")
    uguali = {s: 1 / len(serie) for s in serie}
    return [
        _prova("Agenti", agenti, cfg.capitale, giorni),
        _prova(f"Tieni {cfg.confronto}", Motore(serie, CompraETieni({cfg.confronto: 1.0}), cfg.costi), cfg.capitale, giorni),
        _prova("Tieni tutti", Motore(serie, CompraETieni(uguali), cfg.costi), cfg.capitale, giorni),
    ]


def verdetto(agenti, confronto):
    """Promossi solo se battono il confronto al netto di tutto e in entrambe le metà."""
    motivi = []
    if _anni(agenti.inizio, agenti.fine) < ANNI_MINIMI:
        motivi.append(f"meno di {ANNI_MINIMI} anni di prova: troppo poco per fidarsi")
    if agenti.fermato:
        motivi.append(f"il {agenti.fermato} è scattato il blocco per perdita massima: da lì in poi solo cassa")
    if agenti.finale_netto <= confronto.finale_netto:
        motivi.append(f"al netto di costi e tasse finiscono {confronto.finale_netto - agenti.finale_netto:,.0f} € sotto il confronto")
    meta = len(agenti.curva) // 2
    for nome, a, b in (("prima", 0, meta), ("seconda", meta, -1)):
        if agenti.curva[b] / agenti.curva[a] <= confronto.curva[b] / confronto.curva[a]:
            motivi.append(f"non battono il confronto nella {nome} metà del periodo")
    return not motivi, motivi


def tabella(risultati):
    righe = [f"{'':<14}{'Netto finale':>14}{'Annuo netto':>13}{'Oscillaz.':>11}{'Calo max':>10}{'Ordini':>8}{'Costi':>9}{'Tasse':>9}"]
    for r in risultati:
        righe.append(f"{r.nome:<14}{r.finale_netto:>12,.0f} €{r.rendimento_annuo:>13.1%}{r.volatilita:>11.1%}"
                     f"{r.perdita_peggiore:>10.1%}{r.operazioni:>8}{r.costi:>7,.0f} €{r.tasse:>7,.0f} €")
    return "\n".join(righe)
