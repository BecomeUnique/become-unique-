"""Comandi: demo, scarica, storico, simula, stato, riprendi."""

import argparse
import json
import sys
from datetime import date

from . import dati, ibkr, valutazione
from .agenti import Squadra
from .config import carica
from .motore import Motore, Stato, riallinea


def file_stato(cfg):
    return cfg.cartella_stato / "portafoglio.json"


def leggi_stato(cfg):
    p = file_stato(cfg)
    return Stato(**json.loads(p.read_text(encoding="utf-8"))) if p.exists() else None


def salva_stato(cfg, st):
    p = file_stato(cfg)
    p.parent.mkdir(parents=True, exist_ok=True)
    temporaneo = p.with_suffix(".tmp")
    temporaneo.write_text(json.dumps(st.in_dizionario(), indent=1), encoding="utf-8")
    temporaneo.replace(p)


def stampa_confronto(serie, cfg):
    for s in serie.values():
        if s.salti():
            print(f"Attenzione: {s.simbolo} ha variazioni oltre il 25% in un giorno, controlla i dati: "
                  + ", ".join(map(str, s.salti()[:5])))
    risultati = valutazione.confronta(serie, cfg)
    print(f"Dal {risultati[0].inizio} al {risultati[0].fine}, partendo da {cfg.capitale:,.0f} € finti\n")
    print(valutazione.tabella(risultati))
    promossi, motivi = valutazione.verdetto(risultati[0], risultati[1])
    print("\nVERDETTO: " + ("promossi. Ma il passato non garantisce il futuro: ora serve la simulazione giorno per giorno."
                            if promossi else "bocciati, meglio comprare l'ETF e non toccarlo."))
    for m in motivi:
        print(f"  - {m}")


def cmd_demo(cfg):
    print("PREZZI INVENTATI: servono solo a vedere come funziona il programma.\n")
    stampa_confronto(dati.inventa(cfg.simboli), cfg)


def cmd_scarica(cfg):
    for s, serie in ibkr.scarica_tutti(cfg).items():
        dati.scrivi_csv(cfg.cartella_dati / f"{s}.csv", serie)
        print(f"{s}: {len(serie.date)} giornate, dal {serie.date[0]} al {serie.date[-1]}")


def cmd_storico(cfg):
    stampa_confronto(dati.carica_tutti(cfg.cartella_dati, cfg.simboli), cfg)


def descrivi(e):
    if e["tipo"] == "eseguito":
        verbo = "Comprate" if e["quote"] > 0 else "Vendute"
        return f"{e['data']}  {verbo} {abs(e['quote']):g} quote di {e['etf']} a {e['prezzo']:.2f} €"
    if e["tipo"] == "blocco":
        return f"{e['data']}  BLOCCO: {e['motivo']}"
    righe = [f"{e['data']}  Decisione del mese"]
    for s, peso in e["pesi"].items():
        righe.append(f"    {s}: obiettivo {peso:.0%}")
        righe += [f"       {nome} {voto:g}: {motivo}" for nome, (voto, motivo) in e["pareri"][s].items()]
    righe += [f"    rischio: {n}" for n in e["rischio"]]
    return "\n".join(righe)


def cmd_simula(cfg):
    serie = dati.carica_tutti(cfg.cartella_dati, cfg.simboli)
    eventi = []
    r = cfg.rischio
    motore = Motore(serie, Squadra(r), cfg.costi, r.soglia_ordine, r.perdita_massima, eventi.append)
    # Ci si ferma alla data coperta da tutti, per non saltare prezzi in ritardo.
    fine = min(s.date[-1] for s in serie.values())
    giorni = [g for g in motore.calendario() if g <= fine]
    st = leggi_stato(cfg)
    if st is None:
        corti = [s for s, v in serie.items() if v.quante(fine) < valutazione.STORIA_MINIMA]
        if corti:
            raise ValueError(f"troppo pochi prezzi per iniziare: {', '.join(corti)}")
        print(f"Nuovo portafoglio simulato con {cfg.capitale:,.0f} € finti.")
        st = Stato(cassa=cfg.capitale)
        giorni = giorni[-1:]
    else:
        if set(st.prezzi) - set(serie):
            raise ValueError("hai tolto un ETF dalla configurazione: rimettilo, o sposta la cartella dello stato per ripartire")
        for s in riallinea(st, serie):
            print(f"{s}: prezzi storici corretti dal fornitore (dividendo o frazionamento), quote adeguate.")
        giorni = [g for g in giorni if g.isoformat() > st.ultima_data]
    motore.avanza(st, giorni)
    # Prima il giornale: se si interrompe tra i due, al peggio restano righe doppie, mai buchi.
    cfg.cartella_stato.mkdir(parents=True, exist_ok=True)
    with open(cfg.cartella_stato / "giornale.jsonl", "a", encoding="utf-8") as f:
        f.writelines(json.dumps(e, ensure_ascii=False) + "\n" for e in eventi)
    salva_stato(cfg, st)
    print(f"Giornate elaborate: {len(giorni)}")
    for e in eventi:
        print(descrivi(e))
    ritardo = (date.today() - fine).days
    if ritardo > 5:
        print(f"Attenzione: gli ultimi prezzi sono di {ritardo} giorni fa. Aggiornali con 'scarica'.")
    stampa_stato(st, motore)


def stampa_stato(st, motore):
    valore = motore.valore(st)
    print(f"\nPortafoglio SIMULATO al {st.ultima_data}: {valore:,.2f} € ({motore.valore_netto(st):,.2f} € vendendo tutto)")
    for s, q in st.quote.items():
        print(f"  {s}: {q:g} quote, {q * st.prezzi[s]:,.2f} € ({q * st.prezzi[s] / valore:.0%})")
    print(f"  cassa: {st.cassa:,.2f} €")
    for s, q in st.ordini.items():
        print(f"  in attesa della prossima apertura: {'compra' if q > 0 else 'vendi'} {abs(q):g} {s}")
    if st.fermo:
        print("  AGENTI FERMI per perdita massima. Per ripartire: python -m trading riprendi")


def _stato_obbligatorio(cfg):
    st = leggi_stato(cfg)
    if st is None:
        raise ValueError("nessuna simulazione avviata: esegui prima 'simula'")
    return st, Motore({}, None, cfg.costi)


def cmd_stato(cfg):
    stampa_stato(*_stato_obbligatorio(cfg))


def cmd_riprendi(cfg):
    st, motore = _stato_obbligatorio(cfg)
    if not st.fermo:
        raise ValueError("gli agenti non sono fermi")
    if st.ordini:
        raise ValueError("ci sono ancora vendite in attesa: esegui prima 'simula' con prezzi nuovi")
    st.fermo, st.picco, st.ultima_decisione = False, motore.valore(st), None
    salva_stato(cfg, st)
    print("Agenti ripartiti: decideranno alla prossima giornata.")


COMANDI = {
    "demo": (cmd_demo, "prova con prezzi inventati, senza installare niente"),
    "scarica": (cmd_scarica, "scarica i prezzi da Interactive Brokers"),
    "storico": (cmd_storico, "prova gli agenti sul passato e dà il verdetto"),
    "simula": (cmd_simula, "porta avanti il portafoglio finto fino all'ultimo prezzo"),
    "stato": (cmd_stato, "mostra il portafoglio finto"),
    "riprendi": (cmd_riprendi, "fa ripartire gli agenti dopo il blocco per perdita"),
}


def main(argomenti=None):
    p = argparse.ArgumentParser(prog="trading", description="Agenti di trading su ETF, solo in simulazione.")
    p.add_argument("--config", default="config.toml")
    sub = p.add_subparsers(dest="comando", required=True)
    for nome, (_, aiuto) in COMANDI.items():
        sub.add_parser(nome, help=aiuto)
    a = p.parse_args(argomenti)
    try:
        COMANDI[a.comando][0](carica(a.config))
    except (ValueError, OSError, RuntimeError) as e:
        print(f"Errore: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
