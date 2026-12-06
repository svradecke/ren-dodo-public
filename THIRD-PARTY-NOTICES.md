# Third-party notices / Fremdlizenzen

ren-dodo itself is licensed under the MIT License (`LICENSE`). The only third-party software it includes is
Sparkle (used for update checks, linked into the app target only). `RenameKit` and the tests use no third-party code.

| Component | Used for | License |
|---|---|---|
| [Sparkle](https://github.com/sparkle-project/Sparkle) 2.x (Swift package, `from: 2.6.0` in `project.yml`) | Update checks | MIT (Andy Matuschak, Elgato Systems, Kornel Lesiński, Mayur Pawashe, C.W. Betts, Petroules, Big Nerd Ranch) |
| bspatch.c / bsdiff.c (bsdiff 4.3, inside Sparkle) | Delta updates | BSD 2-clause (Colin Percival) |
| sais.c / sais.h (sais-lite, inside Sparkle) | Delta updates | MIT (Yuta Mori) |
| Ed25519 C implementation (orlp/ed25519, inside Sparkle) | Update signatures | zlib-style (Orson Peters) |
| SUSignatureVerifier.m (inside Sparkle) | Signature check | BSD-style (Mark Hamlin) |

The full license texts are in [`App/Resources/Lizenz-Sparkle.txt`](App/Resources/Lizenz-Sparkle.txt); they are also
shown in the app under Help ▸ Licenses. The app icon is drawn by `Scripts/make-icon.swift` and `Scripts/DodoMarke.swift`
(own work, covered by the MIT License of this project). No fonts, images or other assets from third parties are included.

Deutsch: ren-dodo steht unter der MIT-Lizenz (`LICENSE`). Fremder Code ist nur Sparkle (Update-Prüfung, nur im
App-Ziel); die vollständigen Lizenztexte stehen in `App/Resources/Lizenz-Sparkle.txt` und in der App unter
Hilfe ▸ Lizenzen.
