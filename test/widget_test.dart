import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftmate_business/main.dart';
import 'package:shiftmate_business/models/domain.dart';
import 'package:shiftmate_business/providers/app_state.dart';

import 'fixtures.dart';

void main() {
  testWidgets('Iztek seje odstrani zaščitene poti iz sklada', (tester) async {
    final repository = FakeRepository(
      userId: 'user-owner',
      data: workspace(shifts: [shift()]),
    );
    final state = AppState(repository, MemoryCache());
    addTearDown(state.dispose);
    addTearDown(repository.close);
    await state.refresh();
    await tester.pumpWidget(ShiftMateApp(state: state));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Samodejni urnik'));
    await tester.pumpAndSettle();
    expect(find.text('Predlog urnika'), findsOneWidget);
    await repository.signOut();
    await tester.pumpAndSettle();
    expect(find.text('Dobrodošli nazaj'), findsOneWidget);
    expect(find.text('Predlog urnika'), findsNothing);
  });
  Future<AppState> launch(
    WidgetTester tester, {
    bool signedIn = false,
    bool employer = false,
    bool populated = false,
  }) async {
    final r = FakeRepository(
      userId: signedIn ? (employer ? 'user-owner' : 'user-a') : null,
      data: workspace(shifts: populated ? [shift(member: 'a')] : []),
    );
    final s = AppState(r, MemoryCache());
    addTearDown(s.dispose);
    addTearDown(r.close);
    if (signedIn) await s.refresh();
    await tester.pumpWidget(ShiftMateApp(state: s));
    await tester.pumpAndSettle();
    return s;
  }

  testWidgets('Brez konfiguracije ni lažne prijave', (tester) async {
    await tester.pumpWidget(const ShiftMateApp());
    expect(find.text('Priprava povezave'), findsOneWidget);
    expect(find.text('Prijava'), findsNothing);
  });
  testWidgets('Prijavni obrazec vsebuje e-pošto in geslo', (tester) async {
    await launch(tester);
    expect(find.widgetWithText(TextFormField, 'E-pošta'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Geslo'), findsOneWidget);
  });
  testWidgets('Prazen prijavni obrazec prikaže validacijo', (tester) async {
    await launch(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Prijava'));
    await tester.pumpAndSettle();
    expect(find.text('Vnesi veljaven e-poštni naslov.'), findsOneWidget);
    expect(find.text('Geslo naj vsebuje vsaj 8 znakov.'), findsOneWidget);
  });
  testWidgets('Registracija je dostopna iz prijave', (tester) async {
    await launch(tester);
    await tester.tap(find.text('Nov uporabnik? Registracija'));
    await tester.pumpAndSettle();
    expect(find.text('Ustvari račun'), findsOneWidget);
  });
  testWidgets('Navigacija na prazen seznam izmen', (tester) async {
    await launch(tester, signedIn: true);
    await tester.tap(find.text('Moje izmene'));
    await tester.pumpAndSettle();
    expect(find.text('Ni izmen'), findsOneWidget);
  });
  testWidgets('Podatki testnega repozitorija so prikazani', (tester) async {
    await launch(tester, signedIn: true, populated: true);
    await tester.tap(find.text('Moje izmene'));
    await tester.pumpAndSettle();
    expect(find.text('Dodeljeno'), findsOneWidget);
    expect(find.textContaining('Strežba'), findsOneWidget);
    expect(find.text('Kavarna Test'), findsOneWidget);
  });
  testWidgets('Napaka prijave ostane na zaščitenem obrazcu', (tester) async {
    final s = await launch(tester);
    (s.repository as FakeRepository).failure = ArgumentError('Napačno geslo');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-pošta'),
      'a@example.test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Geslo'),
      'password123',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Prijava'));
    await tester.pumpAndSettle();
    expect(find.text('Napačno geslo'), findsOneWidget);
    expect(find.text('Dobrodošli nazaj'), findsOneWidget);
  });
  testWidgets('Delodajalec vidi upravljanje zaposlenih', (tester) async {
    await launch(tester, signedIn: true, employer: true);
    await tester.tap(find.text('Zaposleni').last);
    await tester.pumpAndSettle();
    expect(find.text('Povabi zaposlenega'), findsOneWidget);
    expect(find.text('Oseba a'), findsOneWidget);
  });
  testWidgets('Nočna izmena pripada obema dnevoma in tedenskemu pogledu', (
    tester,
  ) async {
    final s = await launch(tester, signedIn: true);
    final now = DateTime.now();
    final night = DateTime(now.year, now.month, now.day, 22);
    (s.repository as FakeRepository).data = workspace(
      shifts: [
        shift(
          member: 'a',
          start: night,
          end: night.add(const Duration(hours: 8)),
        ),
      ],
    );
    await s.refresh();
    await tester.tap(find.text('Moje izmene'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dan'));
    await tester.pumpAndSettle();
    expect(find.text('Dodeljeno'), findsOneWidget);
    await tester.tap(find.byTooltip('Naslednje obdobje'));
    await tester.pumpAndSettle();
    expect(find.text('Dodeljeno'), findsOneWidget);
    await tester.tap(find.byTooltip('Naslednje obdobje'));
    await tester.pumpAndSettle();
    expect(find.text('Dodeljeno'), findsNothing);
    await tester.tap(find.text('Teden'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Prejšnje obdobje'), findsOneWidget);
  });
  testWidgets('Zasebni osnutek se odpre po vrnitvi na urnik', (tester) async {
    final s = await launch(tester, signedIn: true, employer: true);
    final original = s.data!;
    final from = DateTime.now().add(const Duration(hours: 1));
    final until = from.add(const Duration(hours: 2));
    (s.repository as FakeRepository).data = Workspace(
      businessId: original.businessId,
      businessName: original.businessName,
      members: original.members,
      shifts: [shift(start: from, end: until)],
      availabilities: [window(start: from, end: until)],
      logs: [],
    );
    await s.refresh();
    await tester.tap(find.text('Samodejni urnik'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pripravi predlog'));
    await tester.pumpAndSettle();
    final save = find.text('Shrani osnutek na napravi');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(s.cache.draft('user-owner'), isNotNull);
    expect((s.repository as FakeRepository).confirmations, isEmpty);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Samodejni urnik'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 dodeljenih'), findsOneWidget);
  });
  testWidgets('Zavrnjena ročna dodelitev ne spremeni izbirnika', (
    tester,
  ) async {
    final state = await launch(tester, signedIn: true, employer: true);
    final data = state.data!;
    final start = DateTime.now().add(const Duration(hours: 1));
    final end = start.add(const Duration(hours: 1));
    (state.repository as FakeRepository).data = Workspace(
      businessId: data.businessId,
      businessName: data.businessName,
      members: [
        ...data.members,
        employee(id: 'k', position: 'Kuhinja'),
      ],
      shifts: [shift(start: start, end: end)],
      availabilities: [window(start: start, end: end)],
      logs: [],
    );
    await state.refresh();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Samodejni urnik'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pripravi predlog'));
    await tester.pumpAndSettle();
    final dropdown = find.byType(DropdownButton<String>);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oseba k').last);
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButton<String>>(dropdown).value, 'a');
    expect(find.text('Oseba a'), findsOneWidget);
    expect(find.text('Neustrezna delovna pozicija'), findsOneWidget);
  });
  testWidgets('Prijava pridobi podjetje in omogoči odjavo', (tester) async {
    await launch(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-pošta'),
      'a@example.test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Geslo'),
      'password123',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Prijava'));
    await tester.pumpAndSettle();
    expect(find.text('Kavarna Test'), findsOneWidget);
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odjava'));
    await tester.pumpAndSettle();
    expect(find.text('Dobrodošli nazaj'), findsOneWidget);
  });
}
