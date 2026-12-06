# ren-dodo

Programm für macOS, das viele Dateien auf einmal umbenennt (SwiftUI). Links stehen die Schritte, rechts sofort die
Vorschau: bisheriger und neuer Name nebeneinander. Stand: **1.3.1**. Download, Hilfe, Datenschutz und
Nutzungsbedingungen: https://fu-sion.info/ren-dodo/ – das Programm wird kostenlos abgegeben.

## Bedienung

1. Dateien oder Ordner ins Fenster ziehen (oder ⌘O, oder aufs Programmsymbol ziehen).
2. Links festlegen, wie die Namen geändert werden – ein Schritt oder mehrere hintereinander.
3. Rechts steht sofort, wie jede Datei danach heißt.
4. „Umbenennen“ (⌘↩).

Solange nicht auf „Umbenennen“ geklickt wird, fasst das Programm keine Datei an.

## Funktionsstand

**Schritte** (beliebig viele, von oben nach unten angewendet, einzeln abschaltbar; Reihenfolge durch Ziehen am
Titel auf einen anderen Schritt oder mit den Pfeilen):

| Schritt | Was er kann |
|---|---|
| Ersetzen | Suchen und Ersetzen; Groß-/Kleinschreibung beachten; nur das erste Vorkommen; reguläre Ausdrücke mit `$1`, `$2` |
| Text einfügen | am Anfang, am Ende, an bestimmter Stelle (von vorn oder hinten gezählt) |
| Zeichen entfernen | Anzahl Zeichen ab einer Stelle, von vorn oder hinten gezählt |
| Nummerieren | Startwert, Schrittweite, Stellenzahl; vor oder nach dem Namen oder statt des Namens; je Ordner neu beginnen |
| Datum einfügen | Aufnahmedatum des Fotos (EXIF), Erstellungs- oder Änderungsdatum; sieben Formate oder ein eigenes (`yyyy`, `MM`, `dd`, `HH`, `mm`, `ss`) mit Beispiel darunter |
| Neuer Name nach Muster | Text mit Platzhaltern `{name}`, `{nummer}`, `{datum}`, `{ordner}` (englisch `{number}`, `{date}`, `{folder}`); Einstellungen zu Nummer und Datum erscheinen nur, wenn der Platzhalter vorkommt |
| Groß-/Kleinschreibung | klein, groß, jedes Wort groß, nur erster Buchstabe groß |
| Bereinigen | Leerzeichen am Rand und mehrfache Leerzeichen; Leerzeichen durch `_` oder `-`; Umlaute und Akzente auflösen; Sonderzeichen entfernen |
| Erweiterung ändern | klein, groß, ersetzen, entfernen |

Die Schritte ändern den Namen ohne Erweiterung; für die Erweiterung gibt es den eigenen Schritt.

**Liste:** Dateien und Ordner per Drag & Drop, Dateiauswahl oder aufs Programmsymbol. Bei Ordnern fragt das Programm:
Dateien im Ordner, Dateien einschließlich Unterordnern oder der Ordner selbst. Sortieren über die Spaltentitel;
Zeilen mit der Maus an eine andere Stelle ziehen (eine markierte Zeile nimmt die ganze Markierung mit) oder mit
⌥⌘↑/⌥⌘↓ verschieben. Die Reihenfolge bestimmt die Nummerierung. Dateien aus dem Finder landen an der Stelle der
Liste, an der sie fallen gelassen werden.

**Sicherheit:**
- Namen, die nicht möglich sind, stehen rot in der Vorschau (leer, `/` oder `:`, zu lang, doppelt, im Ordner schon
  vorhanden); solange es solche gibt, ist „Umbenennen“ gesperrt.
- Es wird nie eine vorhandene Datei überschrieben. Tausch und Ketten (a→b, b→a) funktionieren.
- Geht mitten im Lauf etwas schief, wird alles zurückgenommen.
- „Letzte Umbenennung rückgängig“ (⌥⌘Z), auch mehrfach hintereinander, bis das Programm beendet wird.

**Außerdem:** Vorlagen (Schritte sichern und wieder laden), die zuletzt benutzten Schritte bleiben erhalten, Hilfe im
Programm (⌘?), Lizenzen der enthaltenen freien Software (Hilfe ▸ Lizenzen), Suche nach Updates (Menü „ren-dodo“ ▸ „Nach Updates suchen …“, Einstellungen ⌘,), Deutsch und Englisch, Version/Build/Copyright unten im Fenster und unter „Über ren-dodo“, dort und in der Hilfe auch der Hinweis auf Open Source (MIT) mit Link zum Quelltext auf GitHub; beim ersten Umbenennen einmalig der Hinweis, vorher ein Backup zu machen.

**Noch nicht enthalten**: Metadaten aus Musik und Videos,
Umbenennen nach einer Namensliste, Rückgängig nach einem Neustart.

## Voraussetzungen

- Mac mit Apple-Chip (seit 1.2 nur arm64; Intel-Macs werden nicht unterstützt)
- macOS 14 oder neuer, Xcode 16 oder neuer (gebaut und getestet mit Xcode 27.2 / Swift 6.4)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) – nur nötig, wenn `project.yml` geändert
  wird oder Dateien hinzukommen

## Bauen und starten

```bash
xcodegen generate            # erzeugt ren-dodo.xcodeproj aus project.yml
open ren-dodo.xcodeproj      # in Xcode: Schema „ren-dodo“, ⌘R
```

Oder ohne Xcode-Oberfläche:

```bash
xcodebuild -project ren-dodo.xcodeproj -scheme ren-dodo -derivedDataPath .build/xcode build
open .build/xcode/Build/Products/Debug/ren-dodo.app
```

In den Programme-Ordner (Release, Apple Silicon):

```bash
Scripts/install.sh                          # baut und installiert
Scripts/install.sh .build/dist/ren-dodo.app # installiert eine fertige App, z. B. die beglaubigte
```

## Lizenz

ren-dodo ist Open Source unter der [MIT-Lizenz](LICENSE) (© 2026 Stephan van Radecke); Nutzung, Änderung und Weitergabe
sind nach dieser Lizenz erlaubt. Fremdcode: nur Sparkle (Updater) samt dessen eingebundenen Teilen, Lizenztexte in
`App/Resources/Lizenz-Sparkle.txt`, Übersicht in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

## Tests

```bash
swift test
```

Die Tests prüfen die Regeln (`EngineTests`) und das Umbenennen auf der Platte in einem Wegwerf-Ordner
(`RenamerTests`) sowie das Verschieben in Listen (`ReorderTests`): Tausch, nur geänderte Groß-/Kleinschreibung, belegte Namen, Zurücknehmen nach einem Fehler,
Ordner samt Inhalt, Rückgängig. Dazu die Fehlerfälle: Abbruch an jeder
Stelle eines gemischten Stapels (Tausch, Ringtausch, Kette, Schreibweise, Ordner), scheiterndes Zurücknehmen,
gleiche Zielnamen auch in anderer Schreibweise, Rechtefehler mitten im Stapel, blockiertes und abgebrochenes
„Rückgängig“ mit Fortsetzen, unlesbare Vorlagen. Dazu der einmalige Backup-Hinweis (`OneTimeNoticeTests`). Stand 6.12.2026: 35 Tests, alle bestanden.

Die Oberfläche lässt sich ohne Bildschirmzugriff prüfen – die Debug-Version schreibt ein Bild ihres Fensters und
beendet sich (`--demo` setzt Beispielschritte, `--pattern` ein Muster mit eigenem Datumsformat, `--move` stellt das Ziehen einer Zeile und eines Schritts nach, `--rename` benennt
die übergebenen Dateien wirklich um):

```bash
open -W -a "$PWD/.build/xcode/Build/Products/Debug/ren-dodo.app" /pfad/zu/testdateien/* --args --snapshot /tmp/ren-dodo.png --demo
```

## Version und Build

Die Version steht in `project.yml` (`CFBundleShortVersionString`). Die Build-Nummer zählt
`Scripts/set-build-number.sh` bei jedem Build um eins hoch (Zähler in `.build-number`, nicht im Repository).

## Icon

Das Icon (Dodo mit Namensfeld und Schreibmarke) zeichnet `Scripts/make-icon.swift` in allen Größen nach
`App/Resources/Assets.xcassets`. Der Dodo selbst steht in der gemeinsamen Datei `Scripts/DodoMarke.swift` (unverändert
aus `dodo-marke` kopiert, hier nie ändern); `make-icon.swift` liefert nur Palette und Zeichen. Aufruf:

```bash
swiftc -O -parse-as-library Scripts/DodoMarke.swift Scripts/make-icon.swift -o /tmp/make-icon && /tmp/make-icon
```
