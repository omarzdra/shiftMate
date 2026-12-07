# Stanje delujočega prototipa ShiftMate Business

Posodobljeno **7. 12. 2026**. ShiftMate Business je samostojni projekt pri predmetu RVIR na UM FERI.

## Povzetek in meja preverjanja

Prototip podpira delovni tok delodajalca in zaposlenega. Dopolnjeni so sočasno osveževanje predpomnilnika, razlogi za nepokrite izmene po ročnem urejanju predloga in prikaz zavrnjene izbire ob izbirniku. **Prestalo je 77 unit/widget testov, integracijski test na Android emulatorju in omrežni integracijski test na lokalnem Supabase.** Statična analiza je čista in povezani Android APK je zgrajen.

Na ločenem lokalnem Supabase sta uspešno uporabljeni obe migraciji. Z dejanskim Auth in Data API je test preveril registracijo s samodejno potrditvijo, prijavo, podjetje, sprejem vabila, razpoložljivost, potrditev urnika, evidenco, odobritev in izračun 3,5 ure oziroma 42 €. Na gostovanem razvojnem projektu shiftMate je Auth health vrnil 200 in neprijavljeno branje izmen 401. Celotno demonstracijo s potrditvenimi sporočili in testnimi uporabniki na gostovanem projektu je še treba izvesti. [Povezava z razvojnim projektom](SUPABASE_CONNECTION.md)

## Zahteve mejnika

| Zahteva | Stanje in dokaz |
|---|---|
| Osnovna struktura in navigacija | Implementirano; widget testi in integracijski test na Android emulatorju |
| Pomemben del poslovnih funkcionalnosti | Implementirani obe vlogi, podjetje, vabila, izmene, razpoložljivost, urnik, ure in izračuni |
| Začetna baza in spletna komunikacija | Dejanski Auth, API in RLS preverjeni na ločeni lokalni instanci. Dosegljivost in zavrnitev anonimnega branja preverjeni na gostovanem projektu. |
| Začetni avtomatizirani testi | 77/77 unit/widget, 1/1 na Android emulatorju in 1/1 prek lokalnega Supabase |
| Statična analiza | `flutter analyze`: No issues found |
| Avtomatizirana gradnja | Lokalni in gostovani debug APK zgrajena; APK artifact naložen |
| GitHub Actions | Objavljen workflow; rezultat gostovanega zagona je naveden spodaj |
| Zgodovina razvoja | Feature veja in ločeni logični commiti, brez prepisovanja zgodovine |
| Issues in Pull Requests | Ustvarjen draft PR #13; Issues #3–#12 posodobljeni z dokazi in preostalimi kriteriji |
| Dokumentacija dejanskega stanja | README, ta pregled, diagrami in navodila za demonstracijo |

Zahteve za osnovno strukturo, funkcionalni prototip, spletno komunikacijo, avtomatizirano testiranje, gradnjo in sledljivost so pokrite. Za gostovani prikaz ostajata odprta dostava potrditvene e-pošte in demonstracija s prijavljenimi testnimi računi.

## Implementirano

- Supabase registracija, prijava, odjava in obnova seje z SDK; validacija obrazcev, prikaz napak in zaščitena navigacija.
- Vloga iz članstva v bazi. Ob izteku seje ali izgubi članstva se odstrani tudi sklad zaščitenih poti.
- Ustvarjanje podjetja, enkratna e-poštno vezana vabila z veljavnostjo 7 dni in sprejem samo s potrjenim naslovom.
- Pregled zaposlenih ter urejanje imena, pozicije, urne postavke in največjega števila tedenskih ur.
- Oba podatkovna pregleda z obdobnimi seštevki, naslednjimi izmenami, nedodeljenimi izmenami in čakajočimi urami.
- Časovno urejeni seznami izmen, ustvarjanje, urejanje, brisanje in ročne dodelitve. Nočna izmena ima izrecni naslednji datum konca.
- Ustvarjanje, urejanje, brisanje razpoložljivosti oziroma nerazpoložljivosti in pregled ekipe.
- Samostojen constraint-based greedy algoritem s konfigurabilnimi utežmi, determinističnim razreševanjem izenačenj in razlogi za nepokrite izmene.
- Izbor obdobja, predlog urnika, ročni popravki in izrecna potrditev. Osnutek ne piše v bazo. Strežnik ponovno preveri pravila in različice vrstic ter shrani celoten predlog v eni transakciji.
- Evidenca intervala dela, odmora in opombe; pending/approved/rejected; odobritev oziroma zavrnitev z razlogom; filtriranje po osebi, statusu in obdobju.
- Informativno plačilo iz potrjenih ur × postavke ob oddaji. Ne predstavlja uradnega obračuna plače.
- Hive CE za podatkovni posnetek in gostoto prikaza, izolacija po projektu/uporabniku in brisanje osebnih podatkov ob odjavi. Offline branje brez zapisovanja.
- Nalaganje, napake, prazna stanja, ročna osvežitev in ponovni poskus. Paginacija Supabase seznamov po 200 vrstic.
- Primarni in sestavljeni tuji ključi, časovni in denarni CHECK pogoji, indeksi, RLS, omejene pravice in preverjeni RPC postopki.

## Delno implementirano in naslednji mejnik

| Področje | Preostalo |
|---|---|
| Supabase Auth/API | Projekt je nastavljen; ostaja celoten uporabniški preizkus z vsaj dvema računoma in potrditvijo e-pošte |
| Avtentikacija | Mobilni deep link za e-poštno potrditev in obnovitev gesla |
| Upravljanje ekipe | Deaktivacija zaposlenih, več podjetij na račun |
| Urnik | Koledarska dnevna/tedenska mreža; trajni osnutki in ločeno množično objavljanje |
| Razporejanje | UI za preference in uteži; globalna optimizacija ni cilj greedy algoritma |
| Delovne ure | Ponovna oddaja zavrnjene evidence, urejanje/popravljanje in polna zgodovina sprememb |
| Lokalni podatki | Šifriranje občutljivega predpomnilnika in dvosmerna offline sinhronizacija |
| Osveževanje | Ni Realtime naročnin; podatki se osvežijo na zahtevo oziroma po spremembi |
| Obvestila in izvoz | Lokalna/oddaljena obvestila, PDF in CSV niso implementirani |
| Izdaja | Debug APK; podpisana izdaja za trgovino in iOS gradnja nista preverjeni |

Omejitev ur uporablja UTC tedne od ponedeljka 00:00; prikaz je v lokalnem času naprave. Izračun obdobja izbira evidence po času začetka, ne deli jih med obdobji. Ena razpoložljiva časovna celota mora pokriti celotno izmeno; nerazpoložljivost jo preglasi. Potrditev podpira do 500 dodelitev v eni transakciji. Naknadna sprememba razpoložljivosti ne prekliče obstoječe dodelitve.

## Izvedena preverjanja

| Preverjanje | Rezultat | Okolje / podatki |
|---|---|---|
| `flutter pub get --enforce-lockfile` | Uspešno | Lokalni SDK Flutter 3.47.7 / Dart 3.13.5 |
| Format izvorne kode | 27 datotek, 0 potrebnih popravkov | `dart format --output=none --set-exit-if-changed .` prek začasne krajše poti na Windows |
| `flutter analyze` | No issues found | Celoten projekt |
| `flutter test --coverage` | **77/77 uspešnih** | Unit/widget testi, testni repozitorij, dejanski začasni Hive |
| Pokritost vrstic | 942/1560 = **60,4 %** | `coverage/lcov.info` za unit/widget suite |
| Integracijski test | **1/1 uspešen** | Android 17/API 37, emulator KV, debug; testni repozitorij |
| Postavitve | 4/4 uspešne kombinacije | 390/1200 širine, 1x/2x besedilo; dejanske pisave SDK |
| PostgreSQL migraciji in RLS | Uspešno | Ločena lokalna instanca Supabase CLI 3.5.0. SQL preverjanje se konča z `ROLLBACK`. |
| Omrežni integracijski test | **1/1 uspešen** | Auth in PostgREST na ločeni lokalni instanci. Preverjeni tudi izolacija podjetij, zavrnitev lastne potrditve in ponovni dostop po prijavi. |
| SQL v CI | Uspešno | PostgreSQL 17 service, Auth seam, dejanske vloge in RLS |
| Demo SQL | Uspešno | Lokalni Supabase, 5 članov, 11 izmen, 32 razpoložljivosti. Podatki povrnjeni. |
| Workflow lint | Uspešno | actionlint 1.7.7 |
| `flutter build apk --debug --dart-define-from-file=config.local.json` | Uspešno | Povezani APK za projekt shiftMate |
| Dejanski Supabase Auth/Data API | Auth health 200; zaščiteni REST zahtevki brez seje 401; SQL/RLS testi uspešni | shiftMate (`vmayutnfvhqveztgtudu`); celoten prijavljeni proces še ni preverjen |

`dart format .` je na običajni poti Windows naletel na omejitev dolžine poti do Gradle predpomnilnika. S krajšim začasnim pogonom `subst` sta uspela formatiranje in preverjanje vseh 27 datotek. CI izvaja preverjanje pred gradnjo.

Prvi integracijski poskus je po namestitvi obtičal na emulatorju, zagnanem iz snapshot stanja. Po hladnem zagonu brez brisanja podatkov je isti test prestal. Ne gre za dokaz delovanja na fizični napravi ali povezave s Supabase.

Ponovljivi ukazi so v README. Lokalni dnevniki so v prezrti mapi `build/verification-*.log`, posnetki pa v `build/visual/`.

## APK in GitHub Actions

Lokalni APK: `build/app/outputs/flutter-apk/app-debug.apk` (202.161.392 bajtov). Podpis je preverjen z apksigner (v2, en podpisnik). Običajni APK je ponovno nameščen na emulator in njegova aktivnost se uspešno zažene. Za povezan APK vpiši javno konfiguracijo in uporabi `flutter build apk --debug --dart-define-from-file=config.local.json`.

[Gostovani zagon 46018722397](https://github.com/omarzdra/shiftMate/actions/runs/46018722397) je sprožen s push na commit `6a747fa82fde6c9d153039b8ad2f136dbf6f65d4`. Celotni zagon je uspešen: PostgreSQL job, formatiranje, analiza, 73 testov, gradnja APK in nalaganje artifactov. To potrjuje tudi gostovano gradnjo, ne potrjuje pa dejanske Supabase povezave. Tudi [zagon 46020135210](https://github.com/omarzdra/shiftMate/actions/runs/46020135210) za dokumentacijski commit 5c877be je uspešen. PR in poznejši dokumentacijski commiti sprožijo dodatne zagone.

Oba joba sta uspešna tudi na [PR zagonu za c423150](https://github.com/omarzdra/shiftMate/actions/runs/46072449176). Rezultat za aktualni commit je v [Actions](https://github.com/omarzdra/shiftMate/actions/workflows/flutter-ci.yml).

Workflow uporablja obe repository Variables/Secrets `SUPABASE_URL` in `SUPABASE_PUBLISHABLE_KEY`. Brez obeh nastane tehnični APK z ustreznim `BUILD_STATUS.txt`; ena manjkajoča vrednost povzroči neuspešno gradnjo. Testi ne potrebujejo produkcijskih skrivnosti.

## Veja, commiti, Issues in PR

Veja: [feature/working-prototype](https://github.com/omarzdra/shiftMate/tree/feature/working-prototype), objavljena brez force push ali združevanja v main.

- `7e8e024` – podatkovna shema, RLS, RPC, SQL testi in demo podatki.
- `7e869ab` – modeli, podatkovni dostop, Provider, Hive CE in razporejevalnik z unit testi.
- `ecd8e48` – zasloni, obrazci, zaščitena navigacija, widget testi in integracijski test.
- `6a747fa` – PostgreSQL in Flutter CI, APK artifact in konfiguracija okolja.
- Dokumentacija se predaja v ločenem `docs:` commitu; točen seznam: `git log main..feature/working-prototype --oneline`.
- `e37acf2` – osveževanje Hive predpomnilnika med sočasnimi zahtevami in odjavo.
- `3a60496` – razlogi za nepokrite izmene in ponovna uporaba zadnje veljavne ročne izbire.
- Nadaljnja commita dodata omrežni test in posodobljena navodila.

Pregledani so obstoječi Issues #1–#12. Po uporabnikovi izrecni odobritvi je bil prek CLI ustvarjen [draft PR #13](https://github.com/omarzdra/shiftMate/pull/13), Issues #3–#12 pa so bili posodobljeni z napredkom, obsegom preverjanja in povezavo na PR. Označene so samo preverjene naloge; preostali Supabase in razširjeni kriteriji ostajajo odprti. Stanja obstoječih Issues niso bila spreminjana: #3 je bil že zaprt, #4–#12 ostajajo odprti. Main ni bil spremenjen.

[Draft PR #13](https://github.com/omarzdra/shiftMate/pull/13), [opis PR](PR_DESCRIPTION.md), [pregled posodobljenih Issues #3–#12](GITHUB_HANDOFF.md). PR ostaja draft za pregled in demonstracijo na gostovanem projektu.

## Spremenjene in ustvarjene datoteke

- Konfiguracija: `pubspec.yaml`, `pubspec.lock`, `.gitignore`, `config.example.json`, `.github/workflows/flutter-ci.yml`, `android/app/src/main/AndroidManifest.xml`.
- Aplikacija: `lib/main.dart`, `lib/core/theme.dart`, `lib/models/domain.dart`, `lib/providers/app_state.dart`, `lib/providers/scheduling_state.dart`, `lib/repositories/workspace_repository.dart`, `lib/repositories/supabase_repository.dart`.
- Poslovne storitve: `lib/services/validation.dart`, `scheduling_service.dart`, `dashboard_summary.dart`, `local_cache.dart`.
- UI: `lib/screens/auth_screen.dart`, `editors.dart`, `workspace_screen.dart`, `scheduling_screen.dart`, `lib/widgets/common.dart`.
- Testi: `test/fixtures.dart`, `domain_test.dart`, `scheduling_test.dart`, `scheduling_state_test.dart`, `app_state_test.dart`, `dashboard_test.dart`, `hive_cache_test.dart`, `layout_test.dart`, `widget_test.dart`, `integration_test/session_test.dart`.
- Omrežni test: `tool/supabase_flow_test.dart`.
- Baza: `supabase/.gitignore`, `supabase/config.jsonc`, `supabase/migrations/20261127213651_prototype.sql`, `supabase/tests/auth_stub.sql`, `supabase/tests/rls.sql`, `supabase/demo.sql`; dodana je `supabase/migrations/20261127213859_complete_hosted_setup.sql` in konfiguracija zagona `.vscode/launch.json`.
- Dokumentacija: `README.md`, `docs/PROTOTYPE_STATUS.md`, `docs/GITHUB_HANDOFF.md`, `docs/PR_DESCRIPTION.md`.

Obstoječa uporabnikova sprememba `dokumentacija/prototipna_dokumentacija.md` (dodana povezava do repozitorija) je ostala nedotaknjena in ni vključena v nove commite.

## Ročna priprava in demonstracija

1. Uporabi že nastavljen razvojni Supabase projekt shiftMate in lokalno konfiguracijo. Migraciji sta že uporabljeni; ne izvajaj ju znova. E-poštna prijava in potrditev naslova sta omogočeni; `private` ni namenjen izpostavitvi v Data API.
2. Nastavi `config.local.json` po `config.example.json` in zaženi povezano aplikacijo. Nikoli ne uporabljaj service_role ključa v Flutterju.
3. Za demonstracijo iz nič registriraj delodajalca, potrdi e-pošto, se prijavi in ustvari podjetje. Povabi štiri zaposlene z njihovimi naslovi, pozicijami in postavkami; vsak naj se registrira, potrdi naslov in sprejme lastno kodo vabila.
4. Vsak zaposleni naj doda razpoložljivost za naslednje dni. Delodajalec jo vidi pod Zaposleni → Razpoložljivost ekipe.
5. Delodajalec naj ustvari več nedodeljenih izmen, vključno z izmeno brez ustreznega kandidata, odpre Samodejni urnik in izbere obdobje.
6. Preveri predlagane dodelitve in razloge nepokritih izmen; ročno spremeni predlog in ga potrdi. Zaposleni naj osveži Moje izmene in preveri dodelitev.
7. Za preizkus oddaje uporabi že zaključeno izmeno in ustrezno razpoložljivost v preteklosti. Zaposleni odda dejanski interval, odmor in opombo pod Delovne ure. Prihodnjih ur ni mogoče oddati.
8. Delodajalec naj pod Delovne ure izbere osebo/status, odobri evidenco ali jo zavrne z razlogom.
9. Zaposleni naj osveži pregled in izbere ustrezno obdobje; vidi potrjene ure in informativno plačilo. Ponovni zagon povezane aplikacije mora obnoviti sejo in pridobiti ohranjene podatke.
10. Po uspešnem nalaganju izklopi povezavo, ročno osveži in preveri oznako predpomnilnika. Zapisovanje je blokirano. Po odjavi na isti napravi ni prikaza podatkov prejšnjega uporabnika.

Za hitrejši ponovljivi prikaz v ločenem razvojnem Auth ustvari in potrdi račune `owner@shiftmate.example.test`, `ana@shiftmate.example.test`, `bor@shiftmate.example.test`, `cilka@shiftmate.example.test`, `denis@shiftmate.example.test`. Gesla izberi zunaj repozitorija. V SQL Editorju **tega razvojnega projekta** dodaj `SET shiftmate.allow_demo = 'yes';` pred vsebino [demo skripte](../supabase/demo.sql) in izvedi oboje v isti seji. Seed zavrne obstoječa članstva. Pripravi podjetje Kavarna Jutro · DEMO, 4 zaposlene, 10 prihodnjih nedodeljenih izmen in eno včerajšnjo dodeljeno izmeno za oddajo ur.

Ti naslovi so rezervirani primeri in praviloma ne prejemajo e-pošte; za seed jih ustvari kot že potrjene testne račune v Auth dashboardu. Za demonstracijo dejanske e-poštne registracije/vabila uporabi ločene testne predale, ki jih nadzoruješ. Seed ne dokazuje dostave e-pošte.

## Preostali pogoji za zaključek mejnika

- Demonstracija s potrditveno e-pošto in testnimi prijavami na gostovanem projektu shiftMate.
- Za CI artifact, povezan z gostovanim projektom, vnos javnih vrednosti `SUPABASE_URL` in `SUPABASE_PUBLISHABLE_KEY` v GitHub.
- Pregled draft PR #13 pred morebitnim združevanjem.

Uporaba obstoječe GitHub poverilnice v CLI je bila izrecno odobrena in omejena na zahtevana GitHub opravila. Poverilnica ni bila izpisana ali trajno shranjena; prijava CLI ni bila spremenjena.
