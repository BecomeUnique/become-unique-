# Agenti di trading su ETF (solo simulazione)

Una piccola squadra di agenti che ogni mese decide come dividere un capitale **finto** tra alcuni ETF,
e che viene giudicata contro l'alternativa più semplice: comprare un ETF mondiale e non toccarlo.

**Il programma non contiene codice per inviare ordini reali.** Non è consulenza finanziaria.

## La squadra

| Agente | Cosa fa |
|---|---|
| Tendenza | Il prezzo è sopra la sua media a 200 giorni? |
| Slancio | Negli ultimi 12 mesi, escluso l'ultimo, è salito? |
| Turbolenza | Si muove più del suo solito? |
| Coordinatore | Unisce i tre voti e decide quanto dare a ogni ETF |
| Gestore del rischio | Può solo ridurre: massimo per ETF, oscillazione massima, cassa minima |
| Motore | Esegue gli ordini finti e vende tutto dopo una perdita del 20% dal massimo |

Sono regole fisse, non modelli linguistici: lo storico è ripetibile e ogni scelta è spiegata nel giornale.

## Uso

Serve Python 3.11 o successivo. La demo non richiede altro:

```bash
python -m trading demo        # prezzi inventati, solo per vedere come funziona
```

Con i prezzi veri di Interactive Brokers:

1. Apri TWS con il **conto demo** e attiva l'API (Configurazione globale > API > Impostazioni),
   lasciando attiva la modalità "Read-Only API".
2. `pip install ib_async`
3. Poi:

```bash
python -m trading scarica     # scarica i prezzi
python -m trading storico     # prova sul passato e verdetto
python -m trading simula      # porta avanti il portafoglio finto fino all'ultimo prezzo
python -m trading stato       # mostra il portafoglio
python -m trading riprendi    # fa ripartire gli agenti dopo il blocco per perdita
```

Per la simulazione continua basta lanciare `scarica` e poi `simula`, anche solo una volta a settimana:
le giornate mancanti vengono recuperate in ordine. ETF, limiti e costi si cambiano in `config.toml`.

IBKR può richiedere un abbonamento ai dati della borsa scelta. In alternativa, metti in `dati/` un file
per ETF (per esempio `EUNL.csv`) con colonne `date,open,close` e prezzi corretti per i dividendi.

## Come leggere il verdetto

Gli agenti sono promossi solo se battono l'ETF di confronto al netto di costi e tasse, in entrambe le metà
di un periodo di almeno 5 anni e senza far scattare il blocco. Cambiare i parametri finché il passato
viene bello è il modo classico per illudersi: ogni tentativo rende il verdetto meno credibile.

## Limiti noti

- Tasse semplificate: 26% su ogni vendita in guadagno, perdite mai compensate, 0,2% annuo sull'investito.
- La cassa non rende interessi e l'eseguito è sempre completo.
- Lo scaricamento da IBKR è provato con un finto collegamento, non ancora con un conto vero.

## Test

```bash
python -m unittest
```
