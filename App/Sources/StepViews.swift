import RenameKit
import SwiftUI

/// Linke Seite: die Kette der Umbenennungsschritte.
struct StepsPane: View {
    @Bindable var model: AppModel
    @State private var askPresetName = false
    @State private var presetName = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("Schritte", "Steps")).font(.headline)
                Spacer()
                presetMenu
                addMenu
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            Divider()
            if model.steps.isEmpty {
                ContentUnavailableView {
                    Label(L("Noch kein Schritt", "No steps yet"), systemImage: "list.bullet.indent")
                } description: {
                    Text(L("Mit „+“ legst du fest, wie die Namen geändert werden.",
                           "Use “+” to define how the names are changed."))
                }
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach($model.steps) { $step in
                            StepCard(step: $step, model: model,
                                     number: (model.steps.firstIndex { $0.id == step.id } ?? 0) + 1)
                                // Dateinamen sind keine Sätze: nichts automatisch „verbessern“.
                                .autocorrectionDisabled()
                        }
                        Text(L("Die Schritte wirken von oben nach unten auf den Namen ohne Erweiterung.",
                               "Steps are applied top to bottom to the name without its extension."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(12)
                }
            }
        }
        .alert(L("Vorlage sichern", "Save Preset"), isPresented: $askPresetName) {
            TextField(L("Name der Vorlage", "Preset name"), text: $presetName)
            Button(L("Sichern", "Save")) { model.savePreset(named: presetName) }
            Button(L("Abbrechen", "Cancel"), role: .cancel) {}
        } message: {
            Text(L("Die aktuellen Schritte lassen sich später mit einem Klick wieder laden.",
                   "The current steps can be loaded again later with one click."))
        }
    }

    private var addMenu: some View {
        Menu {
            ForEach(StepType.allCases, id: \.self) { type in
                Button { model.addStep(type) } label: { Label(type.title, systemImage: type.symbol) }
            }
        } label: {
            Label(L("Schritt hinzufügen", "Add Step"), systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help(L("Schritt hinzufügen", "Add step"))
    }

    private var presetMenu: some View {
        Menu {
            if model.presets.isEmpty {
                Text(L("Noch keine Vorlagen", "No presets yet"))
            }
            ForEach(model.presets) { preset in
                Button(preset.name) { model.apply(preset) }
            }
            Divider()
            Button(L("Aktuelle Schritte als Vorlage sichern …", "Save Current Steps as Preset…")) {
                presetName = ""
                askPresetName = true
            }
            .disabled(model.steps.isEmpty)
            if !model.presets.isEmpty {
                Menu(L("Vorlage löschen", "Delete Preset")) {
                    ForEach(model.presets) { preset in
                        Button(preset.name, role: .destructive) { model.delete(preset) }
                    }
                }
            }
        } label: {
            Label(L("Vorlagen", "Presets"), systemImage: "bookmark")
        }
        .labelStyle(.iconOnly)
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help(L("Vorlagen: Schritte sichern und wieder laden", "Presets: save and reload steps"))
    }
}

/// Ein Schritt als Karte: Kopfzeile mit Ein/Aus, Reihenfolge und Löschen, darunter die Einstellungen.
struct StepCard: View {
    @Binding var step: RenameStep
    var model: AppModel
    var number: Int
    @State private var isDropTarget = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Toggle("", isOn: $step.enabled).labelsHidden().toggleStyle(.checkbox)
                    .help(L("Schritt ein- oder ausschalten", "Turn step on or off"))
                // Am Titel anfassen und auf einen anderen Schritt ziehen – der gezogene nimmt dessen Platz ein.
                HStack(spacing: 6) {
                    Label("\(number). \(step.type.title)", systemImage: step.type.symbol)
                        .font(.system(.body, weight: .semibold))
                    Spacer(minLength: 0)
                    Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
                .draggable(ListDrop.step(step.id)) {
                    Label(step.type.title, systemImage: step.type.symbol)
                        .padding(8).background(.background, in: RoundedRectangle(cornerRadius: 6))
                }
                .help(L("Ziehen, um die Reihenfolge zu ändern", "Drag to change the order"))
                headerButtons
            }
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 6) {
                editor
            }
            .disabled(!step.enabled)
            .opacity(step.enabled ? 1 : 0.5)
        }
        .padding(10)
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8)
            .strokeBorder(isDropTarget ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.separator),
                          lineWidth: isDropTarget ? 2 : 1))
        .dropDestination(for: ListDrop.self) { drops, _ in
            model.handleDrop(drops, step: step.id)
        } isTargeted: { isDropTarget = $0 }
    }

    private var headerButtons: some View {
        Group {
            Button { model.moveStep(step.id, by: -1) } label: { Image(systemName: "chevron.up") }
                .disabled(number == 1)
                .help(L("Nach oben", "Move up"))
            Button { model.moveStep(step.id, by: 1) } label: { Image(systemName: "chevron.down") }
                .disabled(number == model.steps.count)
                .help(L("Nach unten", "Move down"))
            Button { model.removeStep(step.id) } label: { Image(systemName: "trash") }
                .help(L("Schritt löschen", "Delete step"))
        }
        .buttonStyle(.borderless)
    }

    @ViewBuilder private var editor: some View {
        switch step.type {
        case .replace:
            row(L("Suchen", "Find")) { TextField("", text: $step.find) }
            row(L("Ersetzen durch", "Replace with")) {
                TextField("", text: $step.replacement, prompt: Text(L("leer = löschen", "empty = delete")))
            }
            row("") {
                VStack(alignment: .leading, spacing: 4) {
                    Toggle(L("Groß-/Kleinschreibung beachten", "Match case"), isOn: $step.caseSensitive)
                    Toggle(L("Nur das erste Vorkommen", "First occurrence only"), isOn: $step.firstOnly)
                    Toggle(L("Regulärer Ausdruck", "Regular expression"), isOn: $step.useRegex)
                    if let error = step.regexError {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption).foregroundStyle(.red)
                    }
                }
            }
        case .insert:
            row(L("Text", "Text")) { TextField("", text: $step.text) }
            row(L("Wo", "Where")) {
                Picker("", selection: $step.insertPosition) {
                    Text(L("Am Anfang", "At the start")).tag(InsertPosition.start)
                    Text(L("Am Ende", "At the end")).tag(InsertPosition.end)
                    Text(L("An bestimmter Stelle", "At a position")).tag(InsertPosition.index)
                }
                .labelsHidden()
            }
            if step.insertPosition == .index {
                row(L("Nach Zeichen", "After character")) {
                    HStack {
                        IntField(value: $step.index, range: 0...250)
                        directionPicker
                    }
                }
            }
        case .remove:
            row(L("Ab Zeichen", "From character")) {
                HStack {
                    IntField(value: $step.removeFrom, range: 1...250)
                    directionPicker
                }
            }
            row(L("Anzahl", "Count")) { IntField(value: $step.removeCount, range: 1...250) }
        case .number:
            row(L("Beginnen bei", "Start at")) { IntField(value: $step.start, range: 0...999_999) }
            row(L("Schrittweite", "Increment")) { IntField(value: $step.increment, range: 1...1000) }
            row(L("Stellen", "Digits")) { IntField(value: $step.digits, range: 1...8) }
            placeRows
            row("") { Toggle(L("In jedem Ordner neu beginnen", "Restart in each folder"), isOn: $step.perFolder) }
        case .date:
            row(L("Datum", "Date")) { dateSourcePicker }
            dateFormatRows
            placeRows
            captureHint
        case .pattern:
            row(L("Muster", "Pattern")) { TextField("", text: $step.pattern) }
            row("") {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Platzhalter anhängen:", "Append a placeholder:"))
                        .font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 4) {
                        ForEach(Self.placeholders, id: \.token) { placeholder in
                            Button(placeholder.token) { step.pattern += placeholder.token }
                                .help(placeholder.help)
                        }
                    }
                    .controlSize(.small)
                }
            }
            if step.usesNumber {
                row(L("Nummer ab", "Number from")) { IntField(value: $step.start, range: 0...999_999) }
                row(L("Stellen", "Digits")) { IntField(value: $step.digits, range: 1...8) }
                row("") { Toggle(L("In jedem Ordner neu beginnen", "Restart in each folder"), isOn: $step.perFolder) }
            }
            if step.usesDate {
                row(L("Datum", "Date")) { dateSourcePicker }
                dateFormatRows
                captureHint
            }
        case .changeCase:
            row(L("Schreibweise", "Style")) {
                Picker("", selection: $step.caseStyle) {
                    Text("kleinbuchstaben").tag(CaseStyle.lower)
                    Text("GROSSBUCHSTABEN").tag(CaseStyle.upper)
                    Text(L("Jedes Wort Groß", "Every Word Capitalized")).tag(CaseStyle.title)
                    Text(L("Nur der erste buchstabe groß", "Only the first letter")).tag(CaseStyle.sentence)
                }
                .labelsHidden()
            }
        case .clean:
            row("") {
                VStack(alignment: .leading, spacing: 4) {
                    Toggle(L("Leerzeichen am Rand entfernen", "Trim spaces at the ends"), isOn: $step.trim)
                    Toggle(L("Mehrfache Leerzeichen zusammenfassen", "Collapse repeated spaces"), isOn: $step.collapseSpaces)
                    Toggle(L("Umlaute und Akzente auflösen (ä → ae, é → e)", "Resolve umlauts and accents (ä → ae, é → e)"),
                           isOn: $step.transliterate)
                    Toggle(L("Sonderzeichen entfernen", "Remove special characters"), isOn: $step.removeSpecial)
                }
            }
            row(L("Leerzeichen", "Spaces")) {
                Picker("", selection: $step.spaces) {
                    Text(L("lassen", "keep")).tag(SpaceHandling.keep)
                    Text(L("durch _ ersetzen", "replace with _")).tag(SpaceHandling.underscore)
                    Text(L("durch - ersetzen", "replace with -")).tag(SpaceHandling.hyphen)
                    Text(L("entfernen", "remove")).tag(SpaceHandling.remove)
                }
                .labelsHidden()
            }
        case .fileExtension:
            row(L("Erweiterung", "Extension")) {
                Picker("", selection: $step.extensionMode) {
                    Text(L("klein schreiben (.jpg)", "lowercase (.jpg)")).tag(ExtensionMode.lower)
                    Text(L("groß schreiben (.JPG)", "uppercase (.JPG)")).tag(ExtensionMode.upper)
                    Text(L("ersetzen durch …", "replace with…")).tag(ExtensionMode.replace)
                    Text(L("entfernen", "remove")).tag(ExtensionMode.remove)
                }
                .labelsHidden()
            }
            if step.extensionMode == .replace {
                row(L("Neu", "New")) { TextField("", text: $step.newExtension, prompt: Text("jpg")) }
            }
            if step.extensionMode == .replace || step.extensionMode == .remove {
                row("") {
                    Text(L("Ändert nur den Namen, nicht das Dateiformat.", "Changes only the name, not the file format."))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var dateSourcePicker: some View {
        Picker("", selection: $step.dateSource) {
            Text(L("Aufnahme (Foto)", "Taken (photo)")).tag(DateSource.captured)
            Text(L("Erstellt", "Created")).tag(DateSource.created)
            Text(L("Geändert", "Modified")).tag(DateSource.modified)
        }
        .labelsHidden()
    }

    @ViewBuilder private var captureHint: some View {
        if step.dateSource == .captured {
            row("") {
                Text(L("Ohne Aufnahmedatum gilt das Erstellungsdatum.",
                       "Without a capture date the creation date is used."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    /// Gemeinsam für „Datum einfügen“ und das Datum im Muster: eines der üblichen Formate oder ein eigenes.
    @ViewBuilder private var dateFormatRows: some View {
        row(L("Format", "Format")) {
            Picker("", selection: Binding(
                get: { step.customDateFormat ? Self.customFormat : step.dateFormat },
                set: { choice in
                    // Das eigene Format beginnt mit dem zuletzt gewählten – so ist gleich etwas zum Ändern da.
                    step.customDateFormat = choice == Self.customFormat
                    if choice != Self.customFormat { step.dateFormat = choice }
                })) {
                ForEach(Self.dateFormats, id: \.self) { format in
                    Text(Self.example(format)).tag(format)
                }
                Divider()
                Text(L("Eigenes Format …", "Custom format…")).tag(Self.customFormat)
            }
            .labelsHidden()
        }
        if step.customDateFormat {
            row("") {
                VStack(alignment: .leading, spacing: 4) {
                    TextField("", text: $step.dateFormat, prompt: Text("yyyy-MM-dd"))
                    Group {
                        Text(L("yyyy Jahr · MM Monat · dd Tag · HH Stunde · mm Minute · ss Sekunde",
                               "yyyy year · MM month · dd day · HH hour · mm minute · ss second"))
                        Text(L("Heute wäre das: ", "Today that gives: ") + Self.example(step.dateFormat))
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    /// Gemeinsam für Nummer und Datum: wohin, und womit vom Namen getrennt.
    @ViewBuilder private var placeRows: some View {
        row(L("Wo", "Where")) {
            Picker("", selection: $step.place) {
                Text(L("Vor dem Namen", "Before the name")).tag(Place.prefix)
                Text(L("Nach dem Namen", "After the name")).tag(Place.suffix)
                Text(L("Ersetzt den Namen", "Replaces the name")).tag(Place.replaceName)
            }
            .labelsHidden()
        }
        if step.place != .replaceName {
            row(L("Trennzeichen", "Separator")) { TextField("", text: $step.separator).frame(width: 60) }
        }
    }

    private var directionPicker: some View {
        Picker("", selection: $step.fromEnd) {
            Text(L("von vorn", "from start")).tag(false)
            Text(L("von hinten", "from end")).tag(true)
        }
        .labelsHidden()
        .fixedSize()
    }

    private func row<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary).gridColumnAlignment(.trailing)
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    static let dateFormats = ["yyyy-MM-dd", "yyyyMMdd", "yyyy-MM-dd_HH-mm-ss", "yyyyMMdd_HHmmss", "dd.MM.yyyy", "yyyy-MM",
                              "yyyy"]

    /// Marke in der Format-Auswahl für „Eigenes Format …“; kein gültiges Format.
    static let customFormat = "custom"

    static func example(_ format: String) -> String { RenameEngine.format(Date(), format) }

    /// Die Platzhalter des Musters in der Sprache der Oberfläche; das Muster versteht beide Sprachen.
    static var placeholders: [(token: String, help: String)] {
        [("{name}", L("Der bisherige Name ohne Erweiterung", "The current name without its extension")),
         (L("{nummer}", "{number}"), L("Fortlaufende Nummer", "Running number")),
         (L("{datum}", "{date}"), L("Datum der Datei", "The file's date")),
         (L("{ordner}", "{folder}"), L("Name des Ordners, in dem die Datei liegt", "Name of the folder containing the file"))]
    }
}

/// Zahlenfeld mit Pfeilen, auf einen Bereich begrenzt.
struct IntField: View {
    @Binding var value: Int
    var range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 2) {
            TextField("", value: $value, format: .number.grouping(.never))
                .multilineTextAlignment(.trailing)
                .frame(width: 64)
            Stepper("", value: $value, in: range).labelsHidden()
        }
        .onChange(of: value) { _, new in
            let clamped = min(max(new, range.lowerBound), range.upperBound)
            if clamped != new { value = clamped }
        }
    }
}
