# Monolite

Rompicapo 3D in Godot 4.8: cammini tra blocchi di cemento e ti sdoppi. Ogni eco ripete i tuoi passi e tiene premute le lastre che muovono i blocchi.

| Azione | Tocco / mouse | Tastiera |
|---|---|---|
| Camminare | tocca il punto | WASD o frecce |
| Sdoppiarsi | Sdoppiati | E o spazio |
| Togliere l'ultimo eco | Togli eco | Q |
| Ricominciare il livello | Da capo | R |

I livelli sono dati in `scripts/levels.gd`, ognuno con la sua soluzione.

## Prove

    godot --headless --path game --fixed-fps 60 -s tests/solve.gd    # risolve i 7 livelli
    xvfb-run godot --path game --fixed-fps 60 -s tests/flow.gd       # tocchi veri sui livelli 1 e 2

## Versione web

Serve un export template web senza thread in `build/web_template.zip` (in `export_presets.cfg`). Poi:

    godot --headless --path game --export-release Web build/web/index.html

Fisica: Jolt. Percorsi: Recast, tramite NavigationServer3D. Font: Jost (licenza in `fonts/OFL.txt`).
