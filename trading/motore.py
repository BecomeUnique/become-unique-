"""Il simulatore: lo stesso codice serve per lo storico e per il giorno per giorno.

Regola fondamentale: si decide con i prezzi di chiusura di oggi e si esegue
all'apertura della giornata successiva. Mai usare un prezzo prima di conoscerlo.
"""

from dataclasses import asdict, dataclass, field
from datetime import date


@dataclass
class Stato:
    cassa: float
    quote: dict = field(default_factory=dict)
    costo: dict = field(default_factory=dict)      # costo medio per quota, commissioni incluse
    ordini: dict = field(default_factory=dict)     # quote da comprare (+) o vendere (-)
    prezzi: dict = field(default_factory=dict)     # ultima chiusura vista
    storia: list = field(default_factory=list)     # [data, valore del portafoglio]
    ultima_data: str | None = None
    ultima_decisione: str | None = None
    picco: float = 0.0
    fermo: bool = False
    operazioni: int = 0
    costi_pagati: float = 0.0
    tasse_pagate: float = 0.0

    def in_dizionario(self):
        return asdict(self)


class Motore:
    def __init__(self, serie, decisore, costi, soglia_ordine=0.0, perdita_massima=None, giornale=None):
        self.serie = serie
        self.decisore = decisore
        self.costi = costi
        self.soglia = soglia_ordine
        self.perdita_massima = perdita_massima
        self.giornale = giornale or (lambda evento: None)

    def calendario(self):
        return sorted(set().union(*(s.date for s in self.serie.values())))

    def avanza(self, st, giorni):
        for g in giorni:
            if st.ultima_data and g.isoformat() <= st.ultima_data:
                raise ValueError(f"giornata {g} già elaborata")
            self._giornata(st, g)
        return st

    def valore(self, st):
        return st.cassa + sum(q * st.prezzi[s] for s, q in st.quote.items())

    def valore_netto(self, st):
        """Quanto resterebbe vendendo tutto adesso, pagati costi e tasse."""
        costi, tasse = self.spese_di_uscita(st)
        return self.valore(st) - costi - tasse

    def spese_di_uscita(self, st):
        """Costi e tasse che si pagherebbero vendendo tutto adesso."""
        costi = tasse = 0.0
        for s, q in st.quote.items():
            incasso, _, tassa = self._vendita(st, s, q, st.prezzi[s])
            costi += q * st.prezzi[s] - incasso
            tasse += tassa
        return costi, tasse

    def _commissione(self, importo):
        return max(self.costi.commissione_minima, importo * self.costi.commissione_percentuale)

    def _vendita(self, st, s, q, prezzo):
        lordo = q * prezzo * (1 - self.costi.slippage)
        commissione = self._commissione(lordo)
        incasso = lordo - commissione
        guadagno = incasso - q * st.costo[s]
        return incasso, commissione, max(0.0, guadagno) * self.costi.tassa_guadagni

    def _giornata(self, st, g):
        self._esegui(st, g)
        for s, serie in self.serie.items():
            i = serie.indice(g)
            if i is not None:
                st.prezzi[s] = serie.chiusure[i]
        self._imposta_annua(st, g)
        valore = self.valore(st)
        st.picco = max(st.picco, valore)
        st.storia.append([g.isoformat(), round(valore, 2)])
        st.ultima_data = g.isoformat()

        if st.fermo:
            return
        if self.perdita_massima and valore < st.picco * (1 - self.perdita_massima):
            st.fermo = True
            st.ordini = {s: -q for s, q in st.quote.items()}
            self.giornale({"data": g.isoformat(), "tipo": "blocco",
                           "motivo": f"perdita del {1 - valore / st.picco:.1%} dal massimo: vendo tutto e mi fermo"})
            return
        if st.ultima_decisione and st.ultima_decisione[:7] == st.ultima_data[:7]:
            return
        self._decidi(st, g, valore)

    def _decidi(self, st, g, valore):
        storia = {}
        for s, serie in self.serie.items():
            n = serie.quante(g)
            if n:
                storia[s] = serie.chiusure[:n]
        pesi, spiegazione = self.decisore.decidi(storia, st.ultima_decisione is None)
        st.ultima_decisione = g.isoformat()
        if pesi is None:
            return
        st.ordini = {}
        for s in sorted(set(pesi) | set(st.quote)):
            attuali = st.quote.get(s, 0)
            peso = pesi.get(s, 0.0)
            if peso <= 0:
                delta = -attuali
            else:
                delta = int(valore * peso / st.prezzi[s]) - attuali
                if abs(delta) * st.prezzi[s] < self.soglia * valore:
                    delta = 0
                delta = max(delta, -attuali)
            if delta:
                st.ordini[s] = delta
        self.giornale({"data": g.isoformat(), "tipo": "decisione", "valore": round(valore, 2),
                       "pesi": {s: round(p, 3) for s, p in pesi.items()},
                       "ordini": dict(st.ordini), **spiegazione})

    def _esegui(self, st, g):
        # Prima le vendite: liberano la cassa per gli acquisti.
        for s, delta in sorted(st.ordini.items(), key=lambda o: o[1]):
            i = self.serie[s].indice(g)
            if i is None:
                continue  # borsa chiusa per questo ETF: l'ordine resta in attesa
            prezzo = self.serie[s].aperture[i]
            del st.ordini[s]
            if delta < 0:
                self._vendi(st, g, s, -delta, prezzo)
            else:
                self._compra(st, g, s, delta, prezzo)

    def _vendi(self, st, g, s, q, prezzo):
        q = min(q, st.quote[s])
        incasso, commissione, tassa = self._vendita(st, s, q, prezzo)
        st.cassa += incasso - tassa
        st.quote[s] -= q
        if st.quote[s] <= 1e-9:
            del st.quote[s], st.costo[s]
        self._registra(st, g, s, -q, prezzo, commissione, tassa)

    def _compra(self, st, g, s, q, prezzo):
        unitario = prezzo * (1 + self.costi.slippage)
        # Se il prezzo è salito nella notte, compra meno: la cassa non va mai sotto zero.
        q = min(q, int((st.cassa - self.costi.commissione_minima) / unitario),
                int(st.cassa / (unitario * (1 + self.costi.commissione_percentuale))))
        if q <= 0:
            return
        commissione = self._commissione(q * unitario)
        spesa = q * unitario + commissione
        gia = st.quote.get(s, 0)
        st.costo[s] = (gia * st.costo.get(s, 0.0) + spesa) / (gia + q)
        st.quote[s] = gia + q
        st.cassa -= spesa
        self._registra(st, g, s, q, prezzo, commissione, 0.0)

    def _registra(self, st, g, s, q, prezzo, commissione, tassa):
        st.operazioni += 1
        st.costi_pagati += commissione + abs(q) * prezzo * self.costi.slippage
        st.tasse_pagate += tassa
        self.giornale({"data": g.isoformat(), "tipo": "eseguito", "etf": s, "quote": q,
                       "prezzo": round(prezzo, 4), "commissione": round(commissione, 2), "tassa": round(tassa, 2)})

    def _imposta_annua(self, st, g):
        if st.ultima_data and date.fromisoformat(st.ultima_data).year != g.year:
            investito = sum(q * st.prezzi[s] for s, q in st.quote.items())
            # Può mancare qualche euro in cassa: in quel caso si paga quel che c'è.
            imposta = min(st.cassa, investito * self.costi.imposta_annua)
            st.cassa -= imposta
            st.tasse_pagate += imposta


def riallinea(st, serie):
    """I prezzi corretti cambiano a posteriori dopo un dividendo o un frazionamento.

    Si adeguano quote e costo in modo che il valore del portafoglio resti identico.
    Restituisce gli ETF modificati.
    """
    cambiati = []
    ultima = date.fromisoformat(st.ultima_data)
    for s in list(st.prezzi):
        n = serie[s].quante(ultima)
        if not n:
            raise ValueError(f"{s}: i nuovi dati non coprono il {ultima}")
        rapporto = st.prezzi[s] / serie[s].chiusure[n - 1]
        if abs(rapporto - 1) < 1e-6:
            continue
        if s in st.quote:
            st.quote[s] *= rapporto
            st.costo[s] /= rapporto
        if s in st.ordini:
            q = st.ordini[s] * rapporto
            st.ordini[s] = int(q) if q > 0 else q
        st.prezzi[s] = serie[s].chiusure[n - 1]
        cambiati.append(s)
    return cambiati
