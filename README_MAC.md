# AtlantiX Mac

Progetto macOS nativo e separato dalla versione iPhone.

## Avvio
1. Apri `AtlantiXMac.xcodeproj`.
2. Seleziona il target `AtlantiXMac` e `My Mac`.
3. In Signing & Capabilities scegli il tuo Team.
4. Premi Run.

## GitHub / TestFlight
Puoi caricare l'intera cartella in una nuova repository. Configura un nuovo workflow Xcode Cloud sul progetto `AtlantiXMac.xcodeproj` e crea una nuova app macOS in App Store Connect con bundle ID `com.dmb.atlantixmac` (o cambialo prima del caricamento).

Nota: questa prima build include login, Home, Diretta, Film, Serie, player nativo e Impostazioni. La sezione Download è presente come base e sarà completata in un aggiornamento successivo.


## Build 2
- Compatibilità mantenuta con macOS 13.
- Sostituiti i componenti ContentUnavailableView disponibili solo da macOS 14.


Build 3: aggiunto CFBundleIdentifier e metadati bundle obbligatori per l’archiviazione macOS/Xcode Cloud.
