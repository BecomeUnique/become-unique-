"""Lettura e controllo di config.toml."""

import tomllib
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class Rischio:
    peso_massimo: float = 0.40
    riserva_cassa: float = 0.02
    volatilita_massima: float = 0.12
    perdita_massima: float = 0.20
    soglia_ordine: float = 0.05

    def __post_init__(self):
        for nome in ("peso_massimo", "volatilita_massima", "perdita_massima"):
            if not 0 < getattr(self, nome) <= 1:
                raise ValueError(f"rischio.{nome} deve stare tra 0 e 1")
        for nome in ("riserva_cassa", "soglia_ordine"):
            if not 0 <= getattr(self, nome) < 1:
                raise ValueError(f"rischio.{nome} deve stare tra 0 e 1")


@dataclass(frozen=True)
class Costi:
    commissione_percentuale: float = 0.0005
    commissione_minima: float = 3.0
    slippage: float = 0.0005
    tassa_guadagni: float = 0.26
    imposta_annua: float = 0.002

    def __post_init__(self):
        if self.commissione_minima < 0:
            raise ValueError("costi.commissione_minima non può essere negativa")
        for nome in ("commissione_percentuale", "slippage", "tassa_guadagni", "imposta_annua"):
            if not 0 <= getattr(self, nome) < 1:
                raise ValueError(f"costi.{nome} deve stare tra 0 e 1")


@dataclass(frozen=True)
class Config:
    capitale: float
    cartella_dati: Path
    cartella_stato: Path
    confronto: str
    etf: tuple
    rischio: Rischio
    costi: Costi
    ibkr: dict

    @property
    def simboli(self):
        return [e["simbolo"] for e in self.etf]


def carica(percorso) -> Config:
    percorso = Path(percorso)
    with open(percorso, "rb") as f:
        c = tomllib.load(f)
    radice = percorso.resolve().parent
    cfg = Config(
        capitale=float(c["capitale"]),
        cartella_dati=radice / c["cartella_dati"],
        cartella_stato=radice / c["cartella_stato"],
        confronto=c["confronto"],
        etf=tuple(c["etf"]),
        rischio=Rischio(**c.get("rischio", {})),
        costi=Costi(**c.get("costi", {})),
        ibkr=c.get("ibkr", {}),
    )
    if cfg.capitale <= 0:
        raise ValueError("capitale deve essere maggiore di zero")
    if len(set(cfg.simboli)) != len(cfg.simboli):
        raise ValueError("lo stesso ETF compare due volte")
    if cfg.confronto not in cfg.simboli:
        raise ValueError("'confronto' deve essere uno degli ETF elencati")
    return cfg
