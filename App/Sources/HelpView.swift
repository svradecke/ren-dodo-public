import SwiftUI

/// Die Hilfe im Programm (⌘?), deutsch und englisch. Bei jeder Änderung am Verhalten mitpflegen.
struct HelpView: View {
    private struct Section: Identifiable {
        var title: String
        var text: String
        var id: String { title }
    }

    private var sections: [Section] {
        [
            Section(title: L("So geht's", "How it works"), text: L(
                """
                1. Dateien oder Ordner ins Fenster ziehen (oder ⌘O).
                2. Links festlegen, wie die Namen geändert werden – ein Schritt oder mehrere hintereinander.
                3. Rechts steht sofort, wie jede Datei danach heißt.
                4. „Umbenennen“ klicken (⌘↩).

                Solange du nicht auf „Umbenennen“ klickst, wird keine Datei angefasst.
                """,
                """
                1. Drag files or folders into the window (or press ⌘O).
                2. Define on the left how the names change – one step or several in a row.
                3. The right side immediately shows what each file will be called.
                4. Click “Rename” (⌘↩).

                No file is touched until you click “Rename”.
                """)),
            Section(title: L("Schritte", "Steps"), text: L(
                """
                Ersetzen – Text suchen und ersetzen; auf Wunsch mit regulären Ausdrücken ($1, $2 für Gruppen).
                Text einfügen – am Anfang, am Ende oder an einer bestimmten Stelle.
                Zeichen entfernen – eine Anzahl Zeichen ab einer Stelle, von vorn oder von hinten gezählt.
                Nummerieren – fortlaufende Nummer vor oder nach dem Namen, oder statt des Namens.
                Datum einfügen – Aufnahmedatum des Fotos, Erstellungs- oder Änderungsdatum; das Format wählst du \
                aus oder gibst es unter „Eigenes Format …“ selbst vor (yyyy Jahr, MM Monat, dd Tag, HH Stunde, \
                mm Minute, ss Sekunde).
                Neuer Name nach Muster – der Name wird aus Text und Platzhaltern zusammengesetzt: {name} bisheriger \
                Name, {nummer} fortlaufende Nummer, {datum} Datum, {ordner} Name des Ordners. \
                Beispiel: „{ordner}_{nummer}“ macht aus allen Dateien im Ordner Urlaub „Urlaub_001“, „Urlaub_002“ …
                Groß-/Kleinschreibung – klein, groß, jedes Wort groß, nur der erste Buchstabe groß.
                Bereinigen – überflüssige Leerzeichen, Umlaute und Sonderzeichen.
                Erweiterung ändern – klein oder groß schreiben, ersetzen, entfernen.

                Die Schritte wirken von oben nach unten. Sie ändern den Namen ohne Erweiterung; für die Erweiterung gibt \
                es den eigenen Schritt. Mit dem Häkchen lässt sich ein Schritt vorübergehend ausschalten.
                """,
                """
                Replace – find and replace text; optionally with regular expressions ($1, $2 for groups).
                Insert Text – at the start, at the end or at a given position.
                Remove Characters – a number of characters from a position, counted from the start or the end.
                Number – a running number before or after the name, or instead of it.
                Insert Date – the photo's capture date, the creation date or the modification date; pick a format \
                or define your own under “Custom format…” (yyyy year, MM month, dd day, HH hour, mm minute, \
                ss second).
                New Name from Pattern – the name is built from text and placeholders: {name} current name, \
                {number} running number, {date} date, {folder} name of the folder. \
                Example: “{folder}_{number}” turns all files in the folder Holiday into “Holiday_001”, “Holiday_002” …
                Change Case – lowercase, uppercase, every word capitalized, only the first letter.
                Clean Up – superfluous spaces, umlauts and special characters.
                Change Extension – lowercase or uppercase, replace, remove.

                Steps are applied top to bottom. They change the name without its extension; the extension has its own \
                step. Use the checkbox to switch a step off temporarily.
                """)),
            Section(title: L("Reihenfolge und Nummern", "Order and numbers"), text: L(
                """
                Die Nummerierung folgt der Reihenfolge der Liste. Ein Klick auf einen Spaltentitel sortiert sie. \
                Zeilen lassen sich mit der Maus an eine andere Stelle ziehen – eine markierte Zeile nimmt die ganze \
                Markierung mit – oder mit ⌥⌘↑ und ⌥⌘↓ verschieben.

                Auch die Schritte lassen sich umordnen: am Titel anfassen und auf einen anderen Schritt ziehen, oder \
                die Pfeile in der Karte benutzen.
                """,
                """
                Numbering follows the order of the list. Click a column header to sort. Drag rows to another \
                position with the mouse – a selected row takes the whole selection along – or move them with \
                ⌥⌘↑ and ⌥⌘↓.

                Steps can be reordered too: grab the title and drag it onto another step, or use the arrows in \
                the card.
                """)),
            Section(title: L("Ordner", "Folders"), text: L(
                """
                Beim Hinzufügen eines Ordners fragt ren-dodo, was gemeint ist: die Dateien darin, die Dateien \
                einschließlich aller Unterordner oder der Ordner selbst. Unsichtbare Dateien bleiben außen vor.
                """,
                """
                When you add a folder, ren-dodo asks what you mean: the files in it, the files including all \
                subfolders, or the folder itself. Invisible files are left out.
                """)),
            Section(title: L("Sicherheit", "Safety"), text: L(
                """
                Rot markierte Namen sind nicht möglich – etwa weil zwei Dateien gleich heißen würden oder im Ordner \
                schon eine Datei mit dem Namen liegt. Solange es solche Einträge gibt, bleibt „Umbenennen“ gesperrt. \
                Es wird nie eine vorhandene Datei überschrieben. ren-dodo ändert nur Namen und kann jede Umbenennung \
                zurücknehmen, solange es läuft. Für wichtige Ordner vorher ein Backup machen.

                Geht beim Umbenennen etwas schief, stellt ren-dodo den vorherigen Zustand wieder her. Klappt auch das \
                nicht (sehr selten, etwa wenn ein Laufwerk verschwindet), geht trotzdem keine Datei verloren: ren-dodo \
                zeigt, wo die betroffenen Dateien jetzt liegen. Ein Zwischenname beginnt dann mit „ren-dodo-“ und \
                enthält den bisherigen Namen.

                „Letzte Umbenennung rückgängig“ (⌥⌘Z) gibt allen Dateien ihre alten Namen zurück – auch mehrfach \
                hintereinander, bis das Programm beendet wird. Ist ein alter Name inzwischen anders belegt, hält \
                „Rückgängig“ dort an, ohne etwas zu überschreiben; nach dem Beheben setzt ein weiterer Versuch an \
                dieser Stelle fort.
                """,
                """
                Names marked in red are not possible – for example because two files would get the same name or the \
                folder already contains a file with that name. “Rename” stays disabled while such items exist. \
                An existing file is never overwritten. ren-dodo only changes names and can undo every rename while it is \
                running. Back up important folders first.

                If something goes wrong while renaming, ren-dodo restores the previous state. If even that fails \
                (very rare, for example when a drive disappears), no file is lost: ren-dodo shows where the affected \
                files are now. A temporary name then starts with “ren-dodo-” and contains the previous name.

                “Undo Last Renaming” (⌥⌘Z) gives all files their old names back – repeatedly, until you quit the app. \
                If an old name has been taken in the meantime, “Undo” stops there without overwriting anything; once \
                that is fixed, another attempt continues from that point.
                """)),
            Section(title: L("Vorlagen", "Presets"), text: L(
                """
                Über das Lesezeichen-Symbol lassen sich die aktuellen Schritte als Vorlage sichern und später mit \
                einem Klick wieder laden. Die zuletzt benutzten Schritte merkt sich ren-dodo von selbst.
                """,
                """
                Use the bookmark button to save the current steps as a preset and load them again with one click. \
                ren-dodo remembers the most recently used steps by itself.
                """)),
        ] + (UpdaterModel.isConfigured ? [
            Section(title: L("Updates", "Updates"), text: L(
                """
                Im Menü „ren-dodo“ sucht „Nach Updates suchen …“ nach einer neueren Version. Ob ren-dodo das \
                regelmäßig selbst tut, fragt es beim zweiten Start; dort lässt sich auch wählen, dass Updates von \
                selbst geladen und installiert werden. Die regelmäßige Suche schaltest du in den Einstellungen (⌘,) \
                unter „Aktualisierung“ ein und aus.

                Dabei wird nur die Versionsliste des Herstellers abgerufen; über dich, deinen Mac oder deine Dateien \
                wird nichts gesendet. Jedes Update wird vor der Installation auf seine Signatur geprüft. Schlägt die \
                Suche fehl: Internetverbindung prüfen und später erneut versuchen – die aktuelle Version gibt es \
                auch auf der Website.
                """,
                """
                In the “ren-dodo” menu, “Check for Updates…” looks for a newer version. Whether ren-dodo does this \
                regularly by itself is asked on the second launch; there you can also choose to have updates \
                downloaded and installed automatically. Turn the regular check on and off in Settings (⌘,) under \
                “Updates”.

                Only the developer’s version list is fetched; nothing about you, your Mac or your files is sent. \
                Every update’s signature is verified before it is installed. If the check fails: check your \
                internet connection and try again later – the current version is also available on the website.
                """)),
        ] : []) + [
            Section(title: L("Voraussetzungen und Kontakt", "Requirements and contact"), text: L(
                """
                ren-dodo braucht einen Mac mit Apple-Chip (M1 oder neuer) und macOS 14 oder neuer. Auf Macs mit \
                Intel-Prozessor läuft es nicht.

                ren-dodo ist kostenlos und Open Source (MIT-Lizenz). Den Quelltext gibt es auf GitHub: \
                github.com/svradecke/ren-dodo-public. Es gelten die Nutzungsbedingungen auf fu-sion.info/ren-dodo. \
                Die Lizenzen der enthaltenen freien Software stehen im Menü „Hilfe“ unter „Lizenzen“.

                Hilfe und Kontakt: fu-sion.info/ren-dodo · info@fu-sion.info
                """,
                """
                ren-dodo needs a Mac with Apple silicon (M1 or later) and macOS 14 or later. It does not run on \
                Macs with an Intel processor.

                ren-dodo is free of charge and open source (MIT License). The source code is on GitHub: \
                github.com/svradecke/ren-dodo-public. The terms of use at fu-sion.info/ren-dodo/en apply. The licenses of \
                the included free software are in the “Help” menu under “Licenses”.

                Help and contact: fu-sion.info/ren-dodo/en · info@fu-sion.info
                """)),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(sections) { section in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.title).font(.title3.weight(.semibold))
                        Text(section.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Divider()
                Text(AppInfo.line).font(.caption).foregroundStyle(.secondary)
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 460, minHeight: 360)
    }
}

/// Lizenztexte der enthaltenen freien Software (Hilfe ▸ Lizenzen). Die Lizenzen verlangen, dass ihr Text der App
/// beiliegt. `App/Resources/Lizenz-Sparkle.txt` ist die Datei LICENSE aus dem Sparkle-Paket.
struct LicensesView: View {
    private var text: String {
        guard let url = Bundle.main.url(forResource: "Lizenz-Sparkle", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("ren-dodo enthält freie Software: Sparkle (Suche nach Updates) samt den darin verwendeten Bausteinen. Hier stehen ihre Lizenzen im Wortlaut.",
                       "ren-dodo contains free software: Sparkle (update check) including the components it uses. Their licenses are reproduced here."))
                    .fixedSize(horizontal: false, vertical: true)
                Text("Sparkle").font(.title3.weight(.semibold))
                Text(text)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 480, minHeight: 320)
    }
}
