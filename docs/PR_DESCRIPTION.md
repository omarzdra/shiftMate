Aplikacija je doslej vsebovala začetni zaslon. Sprememba doda delovni poti delodajalca in zaposlenega: Supabase Auth in članstva, varna vabila, izmene, razpoložljivost, predlog razporejanja s potrditvijo, oddajo/pregled ur in informativno plačilo. Provider upravlja stanje, Hive CE omogoča izoliran predpomnilnik za branje brez povezave.

Migracija vzpostavi RLS in preverjene RPC postopke. Potrditev urnika v transakciji ponovno preveri omejitve ter zastarele podatke. CI preveri PostgreSQL politike, Flutter format, analizo, teste in APK artifact.

Preverjeno 7. 12. 2026.

- 77/77 unit/widget testov, 60,4 % pokritosti vrstic in čista statična analiza.
- Uspešen lokalni debug APK z javno Supabase konfiguracijo in uspešen Android test prijava–urnik–odjava s testnim repozitorijem.
- Uspešen omrežni test na ločenem Supabase od registracije in sprejema vabila do potrjene evidence in plačila. Test uporablja dejanski Auth in Data API ter lokalno samodejno potrjevanje e-pošte.
- Ločeni SQL preizkusi obeh migracij, izolacije podjetij, atomarnosti in demo seeda s petimi člani.
- Zadnji predhodni referenčni commit `c423150` je prestal oba [GitHub Actions joba](https://github.com/omarzdra/shiftMate/actions/runs/46072449176).

PR ostaja draft za pregled in gostovano demonstracijo. Na gostovanem projektu je bil potrjen HTTP 200 za Auth health ter 401 za neprijavljeno branje izmen. Dostava potrditvene e-pošte in prijavljena demonstracija na tem projektu ostajata odprti.

Povezani Issues so #3, #4, #5, #6, #7, #8, #9, #10 in #12. Za naslednji mejnik ostajajo obvestila, PDF/CSV, deaktivacija zaposlenih, naprednejši pogledi urnika in zgodovina popravkov ur. [Poročilo in demonstracija](https://github.com/omarzdra/shiftMate/blob/feature/working-prototype/docs/PROTOTYPE_STATUS.md)
