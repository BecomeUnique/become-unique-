# hand2midi

Muovi un parametro della DAW con la mano, davanti alla webcam.

Il tool trova le mani con MediaPipe e misura la distanza tra il palmo della mano
di controllo (pallino verde) e un punto fisso, l'ancora (pallino blu). Quella
distanza diventa un MIDI Control Change da 0 a 127. In Logic, Ableton o
qualsiasi altra DAW assegni il CC a quello che vuoi: il taglio del filtro di un
EQ, il wet di un riverbero, un volume...

Esempio con la chitarra: l'ancora sta dove la mano destra pizzica le corde. Se
la alzi, il filtro si apre; se torni sulle corde, si richiude.

## Installazione (Mac)

Serve **Python 3.12**, perché `python-rtmidi` ha i pacchetti pronti solo fino
alla 3.12. Se non ce l'hai: `brew install python@3.12`.

```bash
cd hand2midi
python3.12 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python hand2midi.py
```

Al primo avvio scarica da Google il modello delle mani (~8 MB) nella cartella
`models/`. macOS ti chiederà il permesso di usare la fotocamera per il
Terminale: concedilo, poi rilancia.

> Su un Mac **Intel** l'ultima versione di MediaPipe non c'è (esiste solo per
> Apple Silicon). Puoi provare con `pip install "mediapipe<1" python-rtmidi`,
> ma non l'ho testato.

## Collegarlo alla DAW

All'avvio compare una porta MIDI virtuale chiamata **Hand2MIDI**: non c'è
niente da installare.

**Logic Pro**: apri il plugin (per esempio il Channel EQ), clicca sul
parametro da controllare (per esempio la frequenza del passa-basso), premi
**⌘L** (*Learn New Assignment*), muovi la mano davanti alla webcam e premi di
nuovo **⌘L**. Fatto.

**Ableton Live**: in *Settings → Link, Tempo & MIDI*, sulla porta d'ingresso
`Hand2MIDI` attiva **Remote**. Poi **⌘M** (MIDI Map), clicca sul parametro,
muovi la mano e premi di nuovo **⌘M**.

**Windows**: le porte virtuali non esistono. Installa
[loopMIDI](https://www.tobias-erichsen.de/software/loopmidi.html), crea una
porta e avvia con `python hand2midi.py --port loopMIDI`.

## Come si usa

Nella finestra video:

| Tasto | Cosa fa |
|---|---|
| `c` | l'ancora va dove sta adesso il palmo: fallo con la mano in posizione di riposo |
| clic | l'ancora va dove clicchi |
| `[` / `]` | la distanza attuale diventa il minimo (CC 0) / il massimo (CC 127) |
| `h` | cambia mano di controllo (Right ↔ Left) |
| `i` | inverte il verso |
| spazio | blocca il valore (hold) |
| `q` / Esc | esci |

Calibrazione in 10 secondi: mano a riposo, premi `c` e poi `[`. Alza la mano
fin dove vuoi il massimo e premi `]`.

Se la mano sparisce dall'inquadratura, il CC resta fermo sull'ultimo valore.
Prima di inviarlo il valore viene ammorbidito, così il parametro non trema;
con `--smooth` regoli quanto (0 = reattivo, 0.9 = molto morbido).

## Opzioni utili

```bash
python hand2midi.py --cc 1 --channel 2       # CC1 (mod wheel) sul canale 2
python hand2midi.py --hand Left              # controlla con la sinistra (es. chitarristi mancini)
python hand2midi.py --source 1               # seconda webcam
python hand2midi.py --list-ports             # elenca le porte MIDI
python hand2midi.py --no-midi                # solo video, per provare il tracking
python hand2midi.py --swap-hands             # se le etichette Left/Right ti sembrano invertite
python hand2midi.py --help                   # tutto il resto
```

Il CC predefinito è **74**: per convenzione è il "cutoff/brightness", quindi
molti synth lo collegano già al filtro senza assegnazioni.

## Provarlo su un video

```bash
python hand2midi.py --source clip.mp4 --no-midi --headless --output annotato.mp4 --verbose
```
