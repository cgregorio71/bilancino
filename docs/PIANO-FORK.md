# Piano del fork italiano di OpenNutriTracker

Decisione dell'utente (13/12/2026): **strada B**, fork di OpenNutriTracker sotto GPL-3.0
(app open source, modello a donazioni). L'analisi dei progetti open source che ha portato a
questa scelta è in `/home/sas/claudecode/riferimenti-contacalorie/ANALISI.md`.

## Base

- **Repo**: clone completo in `/home/sas/claudecode/contacalorie`.
  - Remote `upstream` = https://github.com/simonoppowa/OpenNutriTracker.
  - Remote `origin` = git@github.com:cgregorio71/bilancino.git: fork pubblico creato il
    13/12/2026, Issues attive.
    - Rami: `bilancino` = il lavoro del fork, ramo principale su GitHub. `main` = copia di
      upstream, da aggiornare con «Sync fork» e poi da unire in `bilancino`.
    - Accesso: chiave SSH dedicata `/home/sas/.ssh/bilancino-deploy`, registrata come deploy key
      con scrittura. Il repo la usa tramite `core.sshCommand` nella config locale.
    - Autore dei commit: email personale nella config locale del repo, non quella di lavoro.
  - Ramo `main` al commit `5048a9b5` (release 2.7.0).
  - Lo sviluppo upstream avviene su `develop`; `main` riceve solo le release.
- **Backend upstream (GPL-3.0)**: https://github.com/simonoppowa/OpenNutriTracker-Backend.
  - È una pipeline Python con schema SQL per Supabase.
  - Copia di consultazione in `/home/sas/claudecode/riferimenti-contacalorie/OpenNutriTracker-Backend/repo`.
- **Flutter**: upstream fissa 3.44.6 (`.fvmrc`); in locale c'è 3.44.8 (`/home/sas/dev/flutter/bin`).
- **Setup già fatto**:
  - `.env` copiato da `.env.example`, con valori segnaposto: backend e Sentry spenti;
  - `flutter pub get`;
  - `dart run build_runner build`, che genera `lib/core/utils/env.g.dart` (ignorato da git) e non modifica file tracciati.

## Strategia: fork «sottile»

L'obiettivo è poter continuare a fare merge da `upstream/main` senza troppi conflitti. Le regole:

- **Il nome del pacchetto Dart resta `opennutritracker`**: compare in circa 2.800 import, e
  rinominarlo renderebbe ogni merge un conflitto. Non si vede all'utente.
- Le modifiche del fork stanno in pochi punti: identità dell'app, costanti, configurazione
  del backend, dati.
- Le migliorie generali (non specifiche del fork) si propongono a upstream come pull request.
- Le traduzioni dell'interfaccia passano da Weblate upstream: il fork non modifica i file
  `intl_*.arb` diversi da quello inglese (regola di `AGENTS.md`).

> **Alternativa da valutare**: se la differenza principale è il database alimentare italiano,
> si può contribuire la fonte italiana direttamente al backend upstream. In quel caso anche gli
> utenti italiani di OpenNutriTracker ne beneficiano, senza costi di manutenzione di un fork.
> Il fork ha senso se si vogliono un marchio proprio o funzioni che upstream non accetterebbe.

## Fasi

### Fase 0 — Punto di partenza verificato (fatta)
`flutter analyze`, `flutter test` e la build dell'APK debug sul codice upstream senza
modifiche: esiti in fondo a questo file.

### Fase 1 — Rebrand: stato al 13/12/2026

Decisioni dell'utente:
- nome dell'app: **Bilancino**;
- identificativo: **`com.cdle.bilancino`**;
- distribuzione: come persona fisica, prima gratis con APK su GitHub, poi eventualmente Google Play (25 $);
- iOS rimandato.

**Fatto (Android):**
- `applicationId` = `com.cdle.bilancino` (`android/app/build.gradle`). Il flavor `develop`
  diventa `com.cdle.bilancino.develop`.
  - Il `namespace` e il package Kotlin restano quelli di upstream, apposta: non si vedono e così
    i merge non vanno in conflitto.
- Nome dell'app: «Bilancino», e «Bilancino Dev» per il flavor develop (`res/values/strings.xml`).
- `AppConst.userAgentAppName` = «Bilancino» e URL di Play aggiornato. Aggiornato anche il test
  che verifica quell'URL.
- Testi tradotti:
  - `python3 tool/fork/rebrand_l10n.py` sostituisce il nome in tutte le lingue: 171 righe, script
    idempotente. **Va rilanciato dopo ogni merge da upstream.**
  - In caso di conflitto su un `.arb`: prendere la versione di upstream e rilanciare lo script.
- Attribuzione GPL: nuova chiave `forkAttributionText`, in inglese e italiano, mostrata nella
  finestra «Informazioni» (`settings_screen.dart`).
- Sentry si attiva solo con un DSN vero nel `.env` (`main.dart`). Con il segnaposto, la build
  release non tenta di inizializzarlo.

**Chiave di firma (NON perderla: è l'identità dell'app):**
- File:
  - `/home/sas/.config/bilancino/upload-keystore.jks`, alias `upload`, RSA 4096, valida fino al 2054;
  - credenziali in `/home/sas/.config/bilancino/key.properties`, con permessi 600;
  - `android/key.properties` nel repo è un link a quel file ed è ignorato da git.
- Impronte del certificato:
  - SHA-1 `63:3C:BB:F4:38:AB:07:FE:E7:0D:7B:F6:96:EF:CA:80:4B:60:49:B3`
  - SHA-256 `59:CA:B5:21:FE:19:D4:9F:F7:53:55:D5:A9:86:94:EF:24:D9:F3:D0:9F:B9:7A:44:97:2B:0A:CE:B9:B6:F0:60`
- Copia di sicurezza: tenere chiave e credenziali anche fuori da questo PC, per esempio in un
  password manager.
- Quando si passa a Google Play: in Play App Signing scegliere di **caricare questa chiave**
  invece di farne generare una a Google. Così la versione del Play aggiorna quella presa da
  GitHub senza reinstallare.

**Ancora da fare prima di distribuire:**
- [x] **Logo e icone** (13/12/2026).
  - **Scelta**: la bilancia «da droghiere», variante A, palette oliva e terracotta, sfondo crema.
    L'iter è in `docs/mockups/logo.html` e `logo-8.html`.
  - **Generazione**: tutto esce da `python3 tool/fork/genera_logo.py`, poi
    `dart run flutter_launcher_icons`. Le sorgenti stanno in `assets/brand/`.
  - **Nomi di upstream mantenuti**, così il codice Dart non cambia:
    - `assets/icon/ont_*` (logo dinamico, finestra «Informazioni», splash Flutter);
    - `splash_spoon_avd.xml`, la splash Android 12+, ora statica.
  - **Unica riga di configurazione cambiata**: `adaptive_icon_background` in `pubspec.yaml`, ora `#FBF3E6`.
  - **Splash Flutter**: il logo intero fa il giro su sé stesso che upstream faceva fare al cucchiaio.
    Se non piace, si cambia l'animazione in `splash_screen.dart`.
- [x] `AppConst.sourceCodeUrl` = https://github.com/cgregorio71/bilancino (13/12/2026).
  - Ne derivano lo User-Agent verso Open Food Facts, le segnalazioni (`newIssueUrl`) e
    `contributingUrl`.
  - Le traduzioni (Weblate) e la wiki dei calcoli restano di upstream.
  - Da fare: i modelli delle issue in `.github/ISSUE_TEMPLATE/` parlano ancora di
    OpenNutriTracker (privacy policy e Discussions di upstream).
- [x] `AppConst.reportErrorEmail`: impostata l'email dell'utente (13/12/2026). È pubblica
  nell'app e nel codice.
- [x] **Pagina «Supporta» → donazioni via PayPal** (scelta dell'utente, 13/12/2026). Link
  impostato in `AppConst.donationUrl`. Non l'ho aperto io: va provato toccando la riga nell'app.
  - Nell'app i pagamenti in-app di upstream (tip jar) sono sostituiti da una riga «Fai una
    donazione» che apre `AppConst.donationUrl` nel browser.
    - Con `donationUrl` vuoto la sezione non compare.
    - Manca il link PayPal.me dell'utente.
  - **Codice**: parametro `SupportScreen.donationUrl`.
    - Con `null` resta il comportamento di upstream, così i loro test non cambiano.
    - L'app passa `AppConst.donationUrl`.
    - Test del fork in `test/fork/support_donation_test.dart`.
  - `appStoreUrl` punta ancora all'app iOS di upstream.
  - **Attenzione**: non lanciare `dart format` sui file di upstream (es. `settings_screen.dart`).
    Il loro formato è di un'altra versione dell'SDK: riformattarli crea centinaia di righe di
    diff e conflitti nei merge. Formattare solo i file del fork.
- [ ] README, privacy policy, metadati fastlane: oggi sono di upstream.
- [ ] Facoltativi:
  - nomi dei file di export (`opennutritracker-export.zip`);
  - grammatica del nome in alcune lingue, per esempio i suffissi turchi.
- [ ] iOS, quando servirà:
  - bundle id e App Group (`project.pbxproj`, `ExportOptions.plist`);
  - costanti `CalorieWidgetSnapshot.appGroupId` e i relativi test.

### Fase 1 — Rebrand: elenco originale dei punti
La GPL permette il fork, ma nome e logo «OpenNutriTracker» vanno cambiati, e così gli id
degli store. Punti da cambiare:

| Cosa | Dove |
|---|---|
| applicationId e namespace Android | `android/app/build.gradle:35,62` (+ suffisso `.develop` alla riga 94) |
| Bundle id iOS (app, widget, develop) | `ios/Runner.xcodeproj/project.pbxproj:501,868,972,1064` |
| Nome visualizzato | `@string/app_name` (Android), `BUNDLE_DISPLAY_NAME` (iOS), `appTitle` negli ARB |
| User-Agent verso Open Food Facts | `lib/core/utils/app_const.dart:5,40-44` |
| Email, URL sorgente, store, Weblate, issue | `lib/core/utils/app_const.dart:8-23` |
| Icone e logo | `assets/`, icone launcher Android/iOS |
| Sentry (segnalazione crash) | `.env` (`SENTRY_DNS`): spento o progetto proprio |
| Donazioni (`in_app_purchase`) | id dei prodotti da creare negli store del fork |
| Privacy policy, README, fastlane | testi e metadati degli store |

Obblighi GPL-3.0:
- conservare `LICENSE` e le note di copyright;
- dichiarare che è un'opera derivata e indicare le modifiche;
- pubblicare il sorgente completo: un repo pubblico, per esempio un fork su GitHub.

### Fase 2 — Backend alimenti proprio
- **Perché serve**: senza un backend Supabase il fork cerca solo su Open Food Facts. Il backend
  di upstream appartiene al maintainer e la sua chiave non è nel repo.
- **Come**:
  - creare un progetto Supabase; il piano gratuito basta per i circa 27.700 alimenti di base,
    mentre i prodotti di marca FDC (circa 2 milioni) non ci stanno;
  - eseguire la pipeline del backend (`run_pipeline.py --source fdc bls ...`);
  - mettere URL e chiave anonima nel `.env` del fork.
- **Alternativa**: chiedere al maintainer di upstream se un fork può usare il suo backend.

### Fase 3 — Dati alimentari italiani (il vero valore del fork)
1. **Fonte italiana nel backend**:
   - un nuovo `scripts/<fonte>/` sul modello di `bls/`: download, conversione nel CSV comune,
     import con `--append`;
   - nomi italiani nativi in `food_translation` con `source='native'`;
   - **da verificare prima**: le condizioni di riuso delle tabelle CREA e della BDA dell'IEO,
     da chiedere agli enti se non sono pubblicate.
2. **Traduzioni verificate**: oggi i nomi italiani di FDC e BLS sono tradotti a macchina. Il
   backend prevede già un CSV che una persona di madrelingua può correggere
   (`source='verified'`).
3. **Open Food Facts**: preferire i prodotti venduti in Italia e i nomi in italiano nella
   ricerca. Va verificato come lo fa oggi l'app (`lib/core/utils/off_const.dart`).
4. Valutare di proporre la fonte italiana a upstream (vedi l'alternativa sopra).

### Fase 4 — Differenze di prodotto (da decidere)
Idee emerse dall'analisi:
- pasti configurabili (oggi sono 4 fissi);
- «prodotto non trovato» che apre la creazione del prodotto e l'invio a Open Food Facts,
  come in FitBook;
- account e sync: per ora assenti, e upstream è per scelta «solo sul telefono».

## Funzioni e correzioni del fork (oltre al rebrand)
- **Riepilogo del pasto** (14/12/2026). Toccando il titolo di colazione, pranzo, cena o spuntini,
  in Home o nel Diario, si apre un pannello con:
  - kcal, carboidrati, proteine e grassi: grammi, quota delle calorie e quota dell'obiettivo
    DEL PASTO, cioè obiettivo del giorno × quota del pasto; compare solo con l'obiettivo per
    pasto attivo;
  - la ripartizione delle calorie;
  - l'elenco dei cibi.

  Il codice è in `lib/features/home/presentation/widgets/meal_recap_sheet.dart`. La riga dei
  macro sotto il titolo ora dice «Carb 67 g (60%) · Prot 43 g (119%) · Grassi 28 g (93%)»; prima
  era «45 c 12 g 20 p», dove «g» stava per grassi. Le percentuali dicono quanto dell'obiettivo DEL
  PASTO è stato mangiato, come «702 / 801 kcal» accanto al titolo (scelta dell'utente del
  15/12/2026). Senza obiettivo per pasto la riga mostra solo i grammi.
- **Modifica pasto, «Quantità totale»** (14/12/2026). I controlli dei valori usano il peso
  della confezione invece di 100 g, e i messaggi sono tradotti. È un difetto anche di upstream,
  da segnalare se l'utente lo vuole.
- **Home, riquadri dei macro in alto** (14/12/2026): sotto «100/375 g» c'è anche «27% del
  giorno». La quota del giorno va qui; nel riepilogo del pasto va quella del pasto (scelta
  dell'utente).
- **Incolla dati** (14/12/2026). Nella schermata dell'alimento il pulsante «Incolla dati da
  testo o tabella» compila i campi da ciò che c'è negli appunti. Se non riconosce niente apre una
  finestra con un esempio. Formati accettati:
  - «chiave = valore»;
  - una tabella con intestazioni e valori (tab, «;», «|» o «,»);
  - la tabella nutrizionale di un'etichetta.

  Con quantità o micronutrienti passa al modulo avanzato, senza cambiare la preferenza salvata.
  «Annulla» rimette i campi com'erano. Riconosce tutti i micronutrienti del modulo e converte le
  unità: g, mg, µg/mcg e UI (solo vitamina D); salta le percentuali NRV. Il codice è in
  `lib/features/edit_meal/presentation/fork_paste_meal.dart`.
  - Modello per l'utente in `docs/esempio-incolla-dati.txt`: tutti i campi, con l'asterisco su
    quelli obbligatori. Un test controlla che compili tutti i campi.
- **Dettagli di alimenti e attività registrati** (18/12/2026). Toccando un alimento o
  un'attività nel Diario o nella Home, la finestra «Modifica» mostra anche i dettagli:
  - alimento: nome e marca; energia, carboidrati (di cui zuccheri), grassi (di cui saturi),
    proteine e fibre; i micronutrienti che ha, in una sezione da aprire; la fonte (banca dati,
    Open Food Facts, alimento personalizzato, ricetta);
  - attività: nome e descrizione, durata, energia bruciata, MET; per gli allenamenti importati
    le kcal indicate dal dispositivo al posto del MET.

  Accanto ai grammi di carboidrati, grassi e proteine c'è la quota delle calorie dell'alimento,
  «27 g · 70%», con una nota che la spiega (scelta dell'utente, 27/12/2026: non l'obiettivo del
  pasto né il peso). È lo stesso calcolo del riepilogo del pasto (4/4/9 kcal per grammo), non
  cambia con la quantità e non compare se manca uno dei tre dati.

  I valori seguono la quantità o la durata scritta nel campo, prima di premere OK. Un dato che
  l'alimento non ha resta «—» o non compare: mai uno 0 inventato. Il codice è in
  `lib/core/presentation/widgets/fork_item_details.dart`. Il test upstream
  `diary_page_delete_test.dart` (#1360) ora cerca «Toast» solo nella pagina del Diario, perché
  il nome compare anche nella finestra.
- Test del fork in `test/fork/`.

## Rilascio (regola dell'utente, 14/12/2026)
Finito un lavoro, al via dell'utente:
1. commit sul ramo `bilancino`;
2. push su GitHub;
3. caricamento dell'APK nella cartella «Bilancino» di Google Drive con
   `/home/sas/claudecode/riferimenti-contacalorie/carica_apk_drive.py`, che usa il server MCP
   google-drive.

## Decisioni aperte (utente)
1. ~~Nome dell'app e package id~~: deciso, Bilancino, `com.cdle.bilancino`.
2. ~~Dove pubblicare il sorgente~~: deciso, fork pubblico github.com/cgregorio71/bilancino.
3. Fork con marchio proprio, o contributo della parte italiana a upstream.
4. Backend: progetto Supabase proprio, oppure richiesta a upstream.

## Esiti della Fase 0 (13/12/2026, codice upstream senza modifiche)

| Verifica | Esito |
|---|---|
| `flutter analyze` | 0 problemi (19 s) |
| `flutter test` | **3583 superati, 1 saltato**, 0 falliti (2 min 12 s) |
| `flutter build apk --debug` | APK prodotti per **entrambi i flavor**: `build/app/outputs/flutter-apk/app-develop-debug.apk` e `app-full-debug.apk`, 213 MB ciascuno, debug con tutte le architetture. Il comando esce con codice 1 solo perché, senza `--flavor`, Flutter cerca `app-debug.apk`. |

I log sono in `/home/sas/claudecode/riferimenti-contacalorie/log/`.

**Flavor Android**:
- `develop`: id con suffisso `.develop`, installabile accanto all'altro;
- `full`: id pieno.

Comando corretto, per esempio: `flutter build apk --debug --flavor develop`.

**Build release:** `flutter build apk --release --flavor full`, che produce un APK unico per tutti
i processori.
- **NON usare `--split-per-abi` con il flavor `full`**: `android/app/build.gradle` rinomina ogni
  output in `app-release.apk`, quindi le tre varianti ABI scrivono e firmano lo stesso file.
- Il 13/12/2026 la firma è rimasta bloccata quasi 2 ore (diagnosi: jstack su `apksig`), finché
  non ho fermato la build.
