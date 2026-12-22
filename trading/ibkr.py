"""Scarica lo storico da Interactive Brokers. Sola lettura: qui non si inviano ordini."""

from datetime import date

from .dati import Serie


def contratto_verificato(ib, contratto, isin):
    """Controlla che il simbolo sia proprio l'ETF voluto, confrontando l'ISIN."""
    for d in ib.reqContractDetails(contratto):
        if any(t.tag == "ISIN" and t.value == isin for t in d.secIdList or []):
            return d.contract
    raise ValueError(f"{contratto.symbol}: IBKR non trova un ETF con ISIN {isin}")


def scarica(ib, contratto, isin, anni, oggi=None) -> Serie:
    oggi = oggi or date.today()
    barre = ib.reqHistoricalData(
        contratto_verificato(ib, contratto, isin), endDateTime="", durationStr=f"{anni} Y",
        barSizeSetting="1 day", whatToShow="ADJUSTED_LAST", useRTH=True, formatDate=1,
    )
    # La giornata di oggi può essere ancora in corso: si usa da domani.
    righe = [(b.date, b.open, b.close) for b in barre if b.date < oggi]
    if not righe:
        raise ValueError(f"{contratto.symbol}: IBKR non ha restituito prezzi (manca l'abbonamento ai dati?)")
    return Serie(contratto.symbol, righe)


def scarica_tutti(cfg):
    try:
        from ib_async import IB, Stock
    except ImportError:
        raise RuntimeError("manca la libreria di IBKR: esegui  pip install ib_async") from None
    p = cfg.ibkr
    ib = IB()
    try:
        ib.connect(p["host"], p["porta"], clientId=p["client_id"], readonly=True, timeout=10)
    except (OSError, TimeoutError) as e:
        raise RuntimeError(f"non riesco a collegarmi a TWS su {p['host']}:{p['porta']}. "
                           "È aperto, e con l'API attiva?") from e
    try:
        return {e["simbolo"]: scarica(ib, Stock(e["simbolo"], "SMART", p["valuta"], primaryExchange=p["borsa"]),
                                      e["isin"], p["anni"]) for e in cfg.etf}
    finally:
        ib.disconnect()
