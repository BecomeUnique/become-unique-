import contextlib
import io
import json
import tempfile
import unittest
from datetime import date, timedelta
from pathlib import Path
from types import SimpleNamespace as NS

from trading import dati, ibkr
from trading.__main__ import main
from trading.agenti import CompraETieni, GestoreRischio, Squadra
from trading.config import Costi, Rischio
from trading.dati import Serie
from trading.motore import Motore, Stato, riallinea

GRATIS = Costi(0, 0, 0, 0, 0)


def serie(simbolo, prezzi, inizio=date(2020, 1, 1)):
    """prezzi: lista di (apertura, chiusura) in giorni consecutivi."""
    return Serie(simbolo, [(inizio + timedelta(days=i), a, c) for i, (a, c) in enumerate(prezzi)])


def motore_squadra(s, giornale=None):
    r = Rischio()
    return Motore(s, Squadra(r), Costi(), r.soglia_ordine, r.perdita_massima, giornale)


class TestMotore(unittest.TestCase):
    def test_esegue_all_apertura_del_giorno_dopo(self):
        s = {"A": serie("A", [(10, 10), (20, 25), (25, 25)])}
        m = Motore(s, CompraETieni({"A": 1.0}), GRATIS)
        st = m.avanza(Stato(1000), s["A"].date)
        self.assertEqual(st.quote["A"], 50)  # comprate a 20, non a 10
        self.assertEqual(m.valore(st), 1250)

    def test_il_futuro_non_cambia_le_decisioni_passate(self):
        s = dati.inventa(["A", "B"], anni=4)
        taglio = 700
        falso = {k: Serie(k, [(d, a, c) if i < taglio else (d, a * 3, c * 3)
                              for i, (d, a, c) in enumerate(zip(v.date, v.aperture, v.chiusure))])
                 for k, v in s.items()}
        vero_g, falso_g = [], []
        giorni = s["A"].date[252:taglio]
        motore_squadra(s, vero_g.append).avanza(Stato(5000), giorni)
        motore_squadra(falso, falso_g.append).avanza(Stato(5000), giorni)
        self.assertTrue(any(e["tipo"] == "eseguito" for e in vero_g))
        self.assertEqual(vero_g, falso_g)

    def test_giorno_per_giorno_uguale_a_tutto_insieme(self):
        s = dati.inventa(["A", "B", "C"], anni=4)
        giorni = s["A"].date[252:]
        insieme = motore_squadra(s).avanza(Stato(5000), giorni)
        st = Stato(5000)
        for g in giorni:
            fino = {k: Serie(k, list(zip(v.date, v.aperture, v.chiusure))[:v.quante(g)]) for k, v in s.items()}
            motore_squadra(fino).avanza(st, [g])
            st = Stato(**json.loads(json.dumps(st.in_dizionario())))
        self.assertEqual(st, insieme)

    def test_costi_e_tasse_a_mano(self):
        costi = Costi(0, 3, 0, 0.26, 0)
        s = {"A": serie("A", [(10, 10), (10, 20)])}
        m = Motore(s, CompraETieni({"A": 1.0}), costi)
        st = m.avanza(Stato(1003), s["A"].date)
        self.assertEqual(st.quote["A"], 100)
        self.assertAlmostEqual(st.cassa, 0)
        # incasso 2000-3, costo 1000+3, guadagno 994
        self.assertAlmostEqual(m.valore_netto(st), 1997 - 994 * 0.26)

    def test_perdita_non_genera_rimborso(self):
        s = {"A": serie("A", [(10, 10), (10, 5)])}
        m = Motore(s, CompraETieni({"A": 1.0}), Costi(0, 0, 0, 0.26, 0))
        self.assertAlmostEqual(m.valore_netto(m.avanza(Stato(1000), s["A"].date)), 500)

    def test_imposta_annua(self):
        s = {"A": serie("A", [(10, 10), (10, 10), (10, 10)], date(2020, 12, 30))}
        m = Motore(s, CompraETieni({"A": 0.5}), Costi(0, 0, 0, 0, 0.002))
        st = m.avanza(Stato(1000), s["A"].date)
        self.assertAlmostEqual(st.cassa, 499)

    def test_cassa_mai_negativa(self):
        for seme in range(5):
            s = dati.inventa(["A", "B", "C"], anni=3, seme=seme)
            m, st = motore_squadra(s), Stato(300)
            for g in s["A"].date[252:]:
                m.avanza(st, [g])
                self.assertGreaterEqual(st.cassa, -1e-9)

    def test_blocco_vende_tutto_e_resta_fermo(self):
        s = {"A": serie("A", [(100, 100), (100, 100), (70, 70), (60, 60)] + [(60, 200)] * 60)}
        m = Motore(s, CompraETieni({"A": 1.0}), GRATIS, perdita_massima=0.2)
        st = m.avanza(Stato(1000), s["A"].date)
        self.assertTrue(st.fermo)
        self.assertEqual(st.quote, {})
        self.assertEqual(st.cassa, 600)  # il blocco esegue il giorno dopo, a 60

    def test_ordine_aspetta_se_la_borsa_e_chiusa(self):
        a = serie("A", [(10, 10)] * 4)
        g = a.date
        b = Serie("B", [(g[0], 10, 10), (g[3], 12, 12)])
        m = Motore({"A": a, "B": b}, CompraETieni({"B": 1.0}), GRATIS)
        st = m.avanza(Stato(1200), g[:3])
        self.assertEqual((st.quote, st.ordini), ({}, {"B": 120}))
        m.avanza(st, g[3:])
        self.assertEqual(st.quote, {"B": 100})

    def test_frazionamento_non_cambia_il_valore(self):
        s = {"A": serie("A", [(100, 100), (100, 100)])}
        m = Motore(s, CompraETieni({"A": 1.0}), GRATIS)
        st = m.avanza(Stato(1000), s["A"].date)
        diviso = {"A": serie("A", [(25, 25), (25, 25)])}
        self.assertEqual(riallinea(st, diviso), ["A"])
        self.assertEqual((st.quote["A"], st.costo["A"], m.valore(st)), (40, 25, 1000))


class TestRischio(unittest.TestCase):
    def test_puo_solo_ridurre_e_rispetta_i_limiti(self):
        s = {k: v.chiusure for k, v in dati.inventa(["A", "B", "C"], anni=2).items()}
        for proposti in ({"A": 1.0, "B": 0.0, "C": 0.0}, {"A": 0.4, "B": 0.3, "C": 0.3}):
            pesi, _ = GestoreRischio(Rischio()).limita(proposti, s)
            self.assertTrue(all(pesi[k] <= proposti[k] for k in pesi))
            self.assertLessEqual(max(pesi.values()), 0.40)
            self.assertLessEqual(sum(pesi.values()), 0.98 + 1e-9)


class TestDati(unittest.TestCase):
    def test_rifiuta_dati_rotti(self):
        g = date(2020, 1, 1)
        for righe in ([], [(g, 1, 1), (g, 1, 1)], [(g, 1, 0)], [(g, 1, float("nan"))]):
            with self.assertRaises(ValueError):
                Serie("A", righe)


class FintoIB:
    def __init__(self, isin):
        self.isin = isin

    def reqContractDetails(self, c):
        return [NS(contract=c, secIdList=[NS(tag="ISIN", value=self.isin)])]

    def reqHistoricalData(self, *_, **__):
        return [NS(date=date(2024, 1, d), open=10, close=11) for d in (2, 3, 4)]


class TestIbkr(unittest.TestCase):
    def test_scarta_la_giornata_in_corso(self):
        s = ibkr.scarica(FintoIB("X1"), NS(symbol="A"), "X1", 1, oggi=date(2024, 1, 4))
        self.assertEqual(s.date[-1], date(2024, 1, 3))

    def test_isin_diverso_viene_rifiutato(self):
        with self.assertRaises(ValueError):
            ibkr.scarica(FintoIB("ALTRO"), NS(symbol="A"), "X1", 1)


class TestComandi(unittest.TestCase):
    def esegui(self, comando):
        fuori = io.StringIO()
        with contextlib.redirect_stdout(fuori), contextlib.redirect_stderr(fuori):
            codice = main(["--config", str(self.cfg), comando])
        return codice, fuori.getvalue()

    def test_giro_completo(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            self.cfg = d / "config.toml"
            self.cfg.write_text((Path(__file__).parent.parent / "config.toml").read_text(encoding="utf-8"), encoding="utf-8")
            self.assertEqual(self.esegui("simula")[0], 1)  # mancano i prezzi
            s = dati.inventa(["EUNL", "IS3N", "EUNA", "PPFB"], anni=7)

            def scrivi(n):
                for k, v in s.items():
                    dati.scrivi_csv(d / "dati" / f"{k}.csv", Serie(k, list(zip(v.date, v.aperture, v.chiusure))[:n]))

            scrivi(1000)
            self.assertIn("Nuovo portafoglio", self.esegui("simula")[1])
            self.assertIn("Giornate elaborate: 0", self.esegui("simula")[1])
            scrivi(None)
            codice, testo = self.esegui("simula")
            self.assertEqual(codice, 0)
            self.assertIn("quote di", testo)
            self.assertEqual(self.esegui("stato")[0], 0)
            self.assertIn("VERDETTO", self.esegui("storico")[1])


if __name__ == "__main__":
    unittest.main()
