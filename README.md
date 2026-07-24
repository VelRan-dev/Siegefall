# Siegefall

**Siegefall** ist ein eigenständiges mittelalterliches Incremental-Siege-Spiel für **Godot 4.4+**. Eine immer größere Armee greift automatisch skalierende Festungen an. Käufe werden sichtbar auf dem Schlachtfeld dargestellt.

Das Projekt übernimmt keine Figuren, Benutzeroberflächen oder Inhalte aus anderen Spielen. Die Inspiration liegt ausschließlich in der gut lesbaren, eskalierenden Incremental-Formel.

## Spielbarer erster Stand

- Bauernmiliz, Bogenschützen und Ritter
- automatische Angriffe und sichtbare Pfeilflugbahnen
- skalierende Festungen mit Rissen, Trümmern und Erschütterung
- Gold, Einheitenkosten und Belohnungen
- Schmiede-Upgrades und aktiver Kriegsschrei
- Autosave und Offline-Fortschritt bis acht Stunden
- prozedural gezeichnete, konsistente Medieval-Pixel-Optik
- Headless-Test und GitHub Actions

## Starten

1. Repository klonen.
2. Den Ordner mit Godot **4.4 oder neuer** öffnen.
3. `F6` oder `F5` drücken.

## Test

```bash
godot --headless --path . --script res://tests/test_runner.gd
```

## Status

Früher Vertical Slice. Belagerungsmaschinen, Relikte, Gegnerreaktionen, Audio und Meta-Progression folgen in weiteren Versionen.
