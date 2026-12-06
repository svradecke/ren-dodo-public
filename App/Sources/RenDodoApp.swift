import AppKit
import SwiftUI

@main
struct RenDodoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.openWindow) private var openWindow
    private let model = AppModel.shared

    var body: some Scene {
        Window(AppInfo.name, id: "main") {
            MainView(model: model)
                .onAppear { UpdaterModel.shared.start() }
        }
        .defaultSize(width: 1100, height: 680)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(L("Dateien hinzufügen …", "Add Files…")) { model.chooseFiles() }
                    .keyboardShortcut("o")
            }
            CommandMenu(L("Liste", "List")) {
                Button(L("Umbenennen", "Rename")) { model.rename() }
                    .keyboardShortcut(.return)
                    .disabled(!model.canRename)
                Button(L("Letzte Umbenennung rückgängig", "Undo Last Renaming")) { model.undoLastRename() }
                    .keyboardShortcut("z", modifiers: [.command, .option])
                    .disabled(!model.canUndo)
                Divider()
                Button(L("Markierte nach oben", "Move Selected Up")) { model.moveSelection(by: -1) }
                    .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                    .disabled(model.selection.isEmpty)
                Button(L("Markierte nach unten", "Move Selected Down")) { model.moveSelection(by: 1) }
                    .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                    .disabled(model.selection.isEmpty)
                Divider()
                Button(L("Markierte aus Liste entfernen", "Remove Selected from List")) { model.removeSelected() }
                    .disabled(model.selection.isEmpty)
                Button(L("Liste leeren", "Clear List")) { model.clear() }
                    .keyboardShortcut(.delete, modifiers: [.command, .shift])
                    .disabled(model.items.isEmpty)
            }
            CommandGroup(replacing: .appInfo) {
                Button(L("Über ren-dodo", "About ren-dodo")) { AppInfo.showAbout() }
                UpdateMenuButton()
            }
            CommandGroup(replacing: .help) {
                Button(L("ren-dodo Hilfe", "ren-dodo Help")) { openWindow(id: "help") }
                    .keyboardShortcut("?")
                Button(L("Lizenzen", "Licenses")) { openWindow(id: "licenses") }
            }
        }

        Window(L("ren-dodo Hilfe", "ren-dodo Help"), id: "help") {
            HelpView()
        }
        .defaultSize(width: 560, height: 640)
        .windowResizability(.contentMinSize)

        Window(L("Lizenzen", "Licenses"), id: "licenses") {
            LicensesView()
        }
        .defaultSize(width: 620, height: 560)
        .windowResizability(.contentMinSize)

        Settings { SettingsView() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Dateien, die auf das Programmsymbol gezogen oder mit „Öffnen mit“ übergeben werden, kommen in die Liste.
    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in AppModel.shared.add(urls) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// Textfelder und das Vorschlagsfenster von macOS (es hängt an einem aktiven Textfeld):
    /// - Beim Start soll kein Feld aktiv sein. Sonst setzt macOS die Eingabe ins erste Feld („Suchen“) und öffnet
    ///   dazu sein Vorschlagsfenster.
    /// - Kommt ein anderes Fenster des Programms nach vorn (Nachfrage des Updaters, Hilfe, Einstellungen), gibt das
    ///   Hauptfenster die Eingabe ab. Sonst bleibt das Vorschlagsfenster leer über dem neuen Fenster stehen.
    ///   Fenster ohne Titelleiste zählen nicht: Das Vorschlagsfenster ist selbst eines.
    func applicationWillFinishLaunching(_ notification: Notification) {
        var started = false
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { note in
            guard let window = note.object as? NSWindow else { return }
            MainActor.assumeIsolated {
                if window.identifier?.rawValue == "main" {
                    guard !started else { return }
                    started = true
                    window.makeFirstResponder(nil)
                    DispatchQueue.main.async { if window.firstResponder is NSText { window.makeFirstResponder(nil) } }
                } else if window.styleMask.contains(.titled) {
                    for main in NSApp.windows where main.identifier?.rawValue == "main" && main.firstResponder is NSText {
                        main.makeFirstResponder(nil)
                    }
                }
            }
        }
    }

    #if DEBUG
    /// Nur in der Debug-Version, zum Prüfen der Oberfläche ohne Bildschirmzugriff:
    ///   ren-dodo --snapshot bild.png [--demo | --pattern | --conflict] [--move] [--rename] [--files datei …]
    /// lädt die Dateien, setzt mit --demo Beispielschritte (sie werden nicht gesichert), benennt mit --rename um,
    /// schreibt ein Bild des Fensterinhalts und beendet sich.
    func applicationDidFinishLaunching(_ notification: Notification) {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--snapshot"), arguments.indices.contains(flag + 1) else { return }
        let target = URL(fileURLWithPath: arguments[flag + 1])
        Task { @MainActor in
            let model = AppModel.shared
            let saved = UserDefaults.standard.data(forKey: "steps")
            if arguments.contains("--demo") { model.steps = AppModel.demoSteps }
            if arguments.contains("--pattern") { model.steps = AppModel.patternSteps }
            if arguments.contains("--conflict") { model.steps = [AppModel.demoSteps[0]] }
            if let files = arguments.firstIndex(of: "--files") {
                model.add(arguments[(files + 1)...].map { URL(fileURLWithPath: $0) })
            }
            try? await Task.sleep(for: .seconds(1.5))
            if arguments.contains("--move"), let lastItem = model.items.last, let lastStep = model.steps.last,
               let firstStep = model.steps.first {
                // Stellt das Ziehen mit der Maus nach: letzte Zeile ganz nach oben, letzter Schritt auf den ersten.
                model.handleDrop([ListDrop(text: ListDrop.item(lastItem.id))], row: 0)
                model.handleDrop([ListDrop(text: ListDrop.step(lastStep.id))], step: firstStep.id)
                try? await Task.sleep(for: .seconds(0.5))
            }
            if arguments.contains("--rename") {
                model.rename()
                try? await Task.sleep(for: .seconds(0.5))
            }
            if let view = NSApp.windows.first(where: { $0.isVisible })?.contentView,
               let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: image)
                try? image.representation(using: .png, properties: [:])?.write(to: target)
            }
            UserDefaults.standard.set(saved, forKey: "steps")
            NSApp.terminate(nil)
        }
    }
    #endif
}
