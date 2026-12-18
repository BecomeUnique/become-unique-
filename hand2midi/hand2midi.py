#!/usr/bin/env python3
"""
hand2midi: muovi un parametro della DAW con la mano, davanti alla webcam.

La webcam trova le mani (MediaPipe), misura la distanza tra il centro del palmo
della mano "di controllo" e un punto fisso (l'ancora) e la trasforma in un
messaggio MIDI Control Change (0-127). In Logic, Ableton & co. quel CC si
assegna a quello che vuoi: il taglio di un filtro, un wet, un volume...

Avvio rapido:
    python hand2midi.py                  # webcam 0, porta MIDI virtuale "Hand2MIDI"
    python hand2midi.py --list-ports     # elenca le porte MIDI disponibili
    python hand2midi.py --port loopMIDI  # Windows: usa una porta loopMIDI

Tasti (nella finestra video):
    q / Esc   esci
    c         l'ancora va dove si trova adesso il palmo (posizione "a riposo")
    clic      l'ancora va dove clicchi
    [   ]     la distanza attuale diventa il minimo / il massimo (CC 0 / CC 127)
    h         cambia mano di controllo (Right <-> Left)
    i         inverte il verso (mano lontana = CC basso)
    spazio    blocca / sblocca il valore (hold)
"""

from __future__ import annotations

import argparse
import math
import os
import sys
import time
import urllib.request

import cv2
import mediapipe as mp
from mediapipe.tasks.python import vision
from mediapipe.tasks.python.core.base_options import BaseOptions

HERE = os.path.dirname(os.path.abspath(__file__))
MODEL_URL = (
    "https://storage.googleapis.com/mediapipe-models/hand_landmarker/"
    "hand_landmarker/float16/latest/hand_landmarker.task"
)
DEFAULT_MODEL = os.path.join(HERE, "models", "hand_landmarker.task")
WINDOW = "HAND2MIDI"

# Colori in BGR (OpenCV)
MAGENTA = (255, 0, 255)
WHITE = (255, 255, 255)
RED = (0, 0, 255)
GREEN = (0, 255, 0)
BLUE = (255, 80, 0)
CYAN = (230, 220, 60)
YELLOW = (0, 220, 255)
GREY = (170, 170, 170)

HAND_CONNECTIONS = [(c.start, c.end) for c in vision.HandLandmarksConnections.HAND_CONNECTIONS]
# Polso + nocche: il loro baricentro e' stabile anche quando muovi le dita.
PALM_IDS = (0, 5, 9, 13, 17)


# --------------------------------------------------------------------------- #
# MIDI
# --------------------------------------------------------------------------- #
class MidiOut:
    """Manda Control Change su una porta MIDI (virtuale o esistente)."""

    def __init__(self, cc: int, channel: int, port: str | None, virtual_name: str):
        try:
            import rtmidi
        except ImportError:
            sys.exit(
                "Manca python-rtmidi. Installa con:  pip install python-rtmidi\n"
                "(ha i pacchetti pronti fino a Python 3.12; oppure avvia con --no-midi)"
            )
        try:
            self._out = rtmidi.MidiOut()
        except Exception as exc:
            sys.exit(f"Il sistema MIDI non risponde ({exc}). Prova con --no-midi per testare solo il video.")
        ports = self._out.get_ports()
        if port:
            matches = [i for i, name in enumerate(ports) if port.lower() in name.lower()]
            if not matches:
                listing = "\n  ".join(ports) or "(nessuna)"
                sys.exit(f"Porta MIDI '{port}' non trovata. Porte disponibili:\n  {listing}")
            self._out.open_port(matches[0])
            self.label = ports[matches[0]]
        else:
            try:
                self._out.open_virtual_port(virtual_name)
            except Exception as exc:  # Windows non supporta le porte virtuali
                sys.exit(
                    f"Non riesco a creare la porta virtuale ({exc}).\n"
                    "Su Windows installa loopMIDI, crea una porta e avvia con:\n"
                    "  python hand2midi.py --port loopMIDI"
                )
            self.label = f"{virtual_name} (virtuale)"
        self.status = 0xB0 | (channel - 1)
        self.cc = cc
        self.last: int | None = None

    def send(self, value: int) -> None:
        if value != self.last:
            self._out.send_message([self.status, self.cc, value])
            self.last = value

    def close(self) -> None:
        self._out.close_port()


def list_ports() -> None:
    import rtmidi

    out = rtmidi.MidiOut()
    ports = out.get_ports()
    print("Porte MIDI in uscita:")
    for i, name in enumerate(ports):
        print(f"  [{i}] {name}")
    if not ports:
        print("  (nessuna: senza --port ne viene creata una virtuale)")


# --------------------------------------------------------------------------- #
# Hand tracking
# --------------------------------------------------------------------------- #
def ensure_model(path: str) -> str:
    if os.path.exists(path):
        return path
    os.makedirs(os.path.dirname(path), exist_ok=True)
    print(f"Scarico il modello delle mani (~8 MB) in {path} ...")
    tmp = path + ".part"
    urllib.request.urlretrieve(MODEL_URL, tmp)
    os.replace(tmp, path)
    return path


def make_landmarker(model_path: str, num_hands: int) -> vision.HandLandmarker:
    options = vision.HandLandmarkerOptions(
        base_options=BaseOptions(model_asset_path=model_path),
        running_mode=vision.RunningMode.VIDEO,
        num_hands=num_hands,
        min_hand_detection_confidence=0.5,
        min_hand_presence_confidence=0.5,
        min_tracking_confidence=0.5,
    )
    return vision.HandLandmarker.create_from_options(options)


def detect_hands(landmarker, frame_bgr, ts_ms: int, mirror: bool, swap: bool):
    """Ritorna una lista di (label, punti_in_pixel) nelle coordinate dell'immagine mostrata."""
    h, w = frame_bgr.shape[:2]
    rgb = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2RGB)
    image = mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb)
    result = landmarker.detect_for_video(image, ts_ms)

    hands = []
    for lms, handed in zip(result.hand_landmarks, result.handedness):
        label = handed[0].category_name if handed else "?"
        if swap:
            label = {"Left": "Right", "Right": "Left"}.get(label, label)
        pts = []
        for lm in lms:
            x = (1.0 - lm.x) if mirror else lm.x
            pts.append((int(x * w), int(lm.y * h)))
        hands.append((label, pts))
    return hands


def palm_center(pts):
    x = sum(pts[i][0] for i in PALM_IDS) / len(PALM_IDS)
    y = sum(pts[i][1] for i in PALM_IDS) / len(PALM_IDS)
    return int(x), int(y)


def pick_control(hands, wanted: str, prev_palm):
    """Sceglie la mano di controllo. Se per un attimo entrambe le mani hanno la
    stessa etichetta (succede con il motion blur), prende quella piu' vicina a
    dove era il palmo nel frame precedente."""
    candidates = [pts for label, pts in hands if label == wanted]
    if not candidates:
        return None
    if len(candidates) == 1 or prev_palm is None:
        return candidates[0]
    return min(candidates, key=lambda pts: math.dist(palm_center(pts), prev_palm))


# --------------------------------------------------------------------------- #
# Disegno
# --------------------------------------------------------------------------- #
def draw_hand(img, label, pts, is_control: bool) -> None:
    for a, b in HAND_CONNECTIONS:
        cv2.line(img, pts[a], pts[b], WHITE, 2, cv2.LINE_AA)
    for p in pts:
        cv2.circle(img, p, 4, RED, -1, cv2.LINE_AA)
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    pad = 20
    x1, y1, x2, y2 = min(xs) - pad, min(ys) - pad, max(xs) + pad, max(ys) + pad
    cv2.rectangle(img, (x1, y1), (x2, y2), MAGENTA, 3 if is_control else 2)
    cv2.putText(img, label, (x1, y1 - 10), cv2.FONT_HERSHEY_PLAIN, 2.2, MAGENTA, 2, cv2.LINE_AA)


def text(img, s, org, color, scale=0.7, thick=2, font=cv2.FONT_HERSHEY_SIMPLEX):
    # contorno scuro sotto: leggibile su qualsiasi sfondo
    cv2.putText(img, s, org, font, scale, (0, 0, 0), thick + 3, cv2.LINE_AA)
    cv2.putText(img, s, org, font, scale, color, thick, cv2.LINE_AA)


def draw_cc_bar(img, value: int) -> None:
    h, w = img.shape[:2]
    x, y0, y1 = w - 30, 60, h - 60
    cv2.rectangle(img, (x, y0), (x + 14, y1), GREY, 1)
    fill = int((y1 - y0) * value / 127)
    cv2.rectangle(img, (x + 2, y1 - fill), (x + 12, y1), GREEN, -1)


# --------------------------------------------------------------------------- #
# Logica
# --------------------------------------------------------------------------- #
def distance_to_cc(dist: float, dmin: float, dmax: float, invert: bool) -> int:
    if dmin > dmax:  # calibrato "al contrario": va bene lo stesso, si inverte il verso
        dmin, dmax, invert = dmax, dmin, not invert
    span = dmax - dmin
    t = (dist - dmin) / span if span > 0 else 0.0
    t = min(max(t, 0.0), 1.0)
    if invert:
        t = 1.0 - t
    return int(round(t * 127))


def parse_point(s: str):
    x, y = (float(v) for v in s.split(","))
    return x, y


def open_source(src: str):
    is_cam = src.isdigit()
    cap = cv2.VideoCapture(int(src) if is_cam else src)
    if is_cam:
        cap.set(cv2.CAP_PROP_FRAME_WIDTH, 1280)
        cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 720)
    if not cap.isOpened():
        hint = " (su macOS: dai al Terminale il permesso per la fotocamera)" if is_cam else ""
        sys.exit(f"Non riesco ad aprire la sorgente video '{src}'{hint}")
    return cap, is_cam


def main() -> None:
    ap = argparse.ArgumentParser(description="Controlla un MIDI CC con la distanza della mano.")
    ap.add_argument("--source", default="0", help="indice webcam (0, 1, ...) o file video (default 0)")
    ap.add_argument("--cc", type=int, default=74, help="numero del Control Change (default 74)")
    ap.add_argument("--channel", type=int, default=1, help="canale MIDI 1-16 (default 1)")
    ap.add_argument("--port", help="nome (o parte) di una porta MIDI esistente; se omesso crea una porta virtuale")
    ap.add_argument("--virtual-name", default="Hand2MIDI", help="nome della porta virtuale")
    ap.add_argument("--list-ports", action="store_true", help="elenca le porte MIDI ed esce")
    ap.add_argument("--no-midi", action="store_true", help="non manda MIDI (solo video, per provare)")
    ap.add_argument("--hand", choices=["Right", "Left"], default="Right", help="mano di controllo (default Right)")
    ap.add_argument("--swap-hands", action="store_true", help="scambia Left/Right se le etichette risultano invertite")
    ap.add_argument("--anchor", type=parse_point, default=(0.80, 0.85),
                    help="posizione iniziale dell'ancora, in frazioni di larghezza,altezza (default 0.80,0.85)")
    ap.add_argument("--range", type=float, nargs=2, metavar=("MIN", "MAX"),
                    help="distanze in pixel che corrispondono a CC 0 e CC 127 (default: 5%%-95%% dell'altezza)")
    ap.add_argument("--invert", action="store_true", help="inverte il verso del controllo")
    ap.add_argument("--smooth", type=float, default=0.5,
                    help="ammorbidimento 0-0.95: piu' alto = piu' morbido ma piu' lento (default 0.5)")
    ap.add_argument("--mirror", action=argparse.BooleanOptionalAction, default=None,
                    help="specchia l'immagine come un selfie (default: si' per la webcam, no per i file)")
    ap.add_argument("--model", default=DEFAULT_MODEL, help="percorso del modello hand_landmarker.task")
    ap.add_argument("--output", help="salva il video annotato in questo file .mp4")
    ap.add_argument("--headless", action="store_true", help="nessuna finestra (utile con --output)")
    ap.add_argument("--verbose", action="store_true", help="stampa ogni cambio di CC nel terminale")
    args = ap.parse_args()

    if args.list_ports:
        list_ports()
        return
    if not 0 <= args.cc <= 127:
        sys.exit("--cc deve essere tra 0 e 127")
    if not 1 <= args.channel <= 16:
        sys.exit("--channel deve essere tra 1 e 16")
    smooth = min(max(args.smooth, 0.0), 0.95)

    cap, is_cam = open_source(args.source)
    mirror = is_cam if args.mirror is None else args.mirror
    landmarker = make_landmarker(ensure_model(args.model), num_hands=2)
    midi = None if args.no_midi else MidiOut(args.cc, args.channel, args.port, args.virtual_name)

    ok, frame = cap.read()
    if not ok:
        sys.exit("La sorgente video non restituisce immagini.")
    h, w = frame.shape[:2]

    state = {
        "anchor": (int(args.anchor[0] * w), int(args.anchor[1] * h)),
        "dmin": args.range[0] if args.range else 0.05 * h,
        "dmax": args.range[1] if args.range else 0.95 * h,
        "hand": args.hand,
        "invert": args.invert,
        "hold": False,
    }

    writer = None
    if args.output:
        fps_out = cap.get(cv2.CAP_PROP_FPS) or 30.0
        writer = cv2.VideoWriter(args.output, cv2.VideoWriter_fourcc(*"mp4v"), fps_out, (w, h))

    if not args.headless:
        cv2.namedWindow(WINDOW, cv2.WINDOW_NORMAL)

        def on_mouse(event, x, y, _flags, _param):
            if event == cv2.EVENT_LBUTTONDOWN:
                state["anchor"] = (x, y)

        cv2.setMouseCallback(WINDOW, on_mouse)

    print(f"MIDI: {midi.label if midi else 'disattivato'} | CC {args.cc} ch {args.channel} | "
          f"mano di controllo: {state['hand']} | premi q per uscire")

    smoothed: float | None = None
    cc_value = 0
    last_printed = None
    palm = last_palm = None
    last_ts = -1
    frame_idx = 0
    prev_t = time.perf_counter()
    fps = 0.0
    src_fps = cap.get(cv2.CAP_PROP_FPS) or 30.0

    try:
        while ok:
            # Timestamp in ms, sempre crescente (richiesto da MediaPipe in modalita' VIDEO)
            ts = int(time.monotonic() * 1000) if is_cam else int(frame_idx * 1000 / src_fps)
            ts = max(ts, last_ts + 1)
            last_ts = ts

            hands = detect_hands(landmarker, frame, ts, mirror, args.swap_hands)
            img = cv2.flip(frame, 1) if mirror else frame.copy()

            control = pick_control(hands, state["hand"], last_palm)
            for label, pts in hands:
                draw_hand(img, label, pts, pts is control)

            ax, ay = state["anchor"]
            if control is not None:
                palm = last_palm = palm_center(control)
                dist = math.hypot(palm[0] - ax, palm[1] - ay)
                smoothed = dist if smoothed is None else smoothed + (1 - smooth) * (dist - smoothed)
                if not state["hold"]:
                    cc_value = distance_to_cc(smoothed, state["dmin"], state["dmax"], state["invert"])
                cv2.line(img, palm, (ax, ay), CYAN, 2, cv2.LINE_AA)
                cv2.circle(img, palm, 9, GREEN, -1, cv2.LINE_AA)
            else:
                palm = None  # mano non vista: il CC resta fermo all'ultimo valore
            cv2.circle(img, (ax, ay), 9, BLUE, -1, cv2.LINE_AA)

            if args.verbose and cc_value != last_printed:
                print(f"t={frame_idx / src_fps:6.2f}s  dist={smoothed or 0:6.1f}px  CC{args.cc}={cc_value}")
                last_printed = cc_value
            if midi:
                midi.send(cc_value)

            # FPS
            now = time.perf_counter()
            dt = now - prev_t
            prev_t = now
            if dt > 0:
                fps = 0.9 * fps + 0.1 * (1 / dt) if fps else 1 / dt

            text(img, f"FPS: {int(fps)}", (20, 30), YELLOW, font=cv2.FONT_HERSHEY_COMPLEX)
            text(img, f"Distance: {int(smoothed or 0)} px", (20, 60), WHITE)
            text(img, f"MIDI CC{args.cc}: {cc_value}" + ("  [HOLD]" if state["hold"] else ""), (20, 95), GREEN)
            if palm:
                text(img, f"X: {palm[0]} | Y: {palm[1]}", (20, 130), GREEN)
            info = (f"mano: {state['hand']}  range: {int(state['dmin'])}-{int(state['dmax'])} px"
                    f"{'  invertito' if state['invert'] else ''}   "
                    "c=ancora  [ ]=min/max  h=mano  i=inverti  spazio=hold  q=esci")
            text(img, info, (20, h - 20), GREY, scale=0.5, thick=1)
            draw_cc_bar(img, cc_value)

            if writer:
                writer.write(img)

            if not args.headless:
                cv2.imshow(WINDOW, img)
                key = cv2.waitKey(1) & 0xFF
                if key in (ord("q"), 27):
                    break
                if key == ord("c") and palm:
                    state["anchor"] = palm
                elif key == ord("[") and smoothed is not None:
                    state["dmin"] = smoothed
                elif key == ord("]") and smoothed is not None:
                    state["dmax"] = smoothed
                elif key == ord("h"):
                    state["hand"] = "Left" if state["hand"] == "Right" else "Right"
                    smoothed = last_palm = None
                elif key == ord("i"):
                    state["invert"] = not state["invert"]
                elif key == ord(" "):
                    state["hold"] = not state["hold"]
                if cv2.getWindowProperty(WINDOW, cv2.WND_PROP_VISIBLE) < 1:
                    break

            ok, frame = cap.read()
            frame_idx += 1
    except KeyboardInterrupt:
        pass
    finally:
        cap.release()
        if writer:
            writer.release()
        if midi:
            midi.close()
        landmarker.close()
        if not args.headless:
            cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
