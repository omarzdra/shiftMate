import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiftmate_business/models/domain.dart';
import 'package:shiftmate_business/providers/app_state.dart';
import 'package:shiftmate_business/providers/scheduling_state.dart';
import 'package:shiftmate_business/repositories/supabase_repository.dart';
import 'package:shiftmate_business/services/dashboard_summary.dart';
import 'package:shiftmate_business/services/hours_report.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../test/fixtures.dart' show MemoryCache;

class _PkceStorage implements GotrueAsyncStorage {
  final _items = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _items[key];

  @override
  Future<void> setItem({required String key, required String value}) async {
    _items[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _items.remove(key);
  }
}

void main() {
  test(
    'Lokalni Supabase: od registracije do potrjenih ur in plačila',
    () async {
      const url = String.fromEnvironment('SUPABASE_URL');
      const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
      final uri = Uri.parse(url);
      if (!const {'localhost', '127.0.0.1', '::1'}.contains(uri.host) ||
          key.isEmpty) {
        fail('Nastavi URL ločenega lokalnega Supabase in javni ključ.');
      }

      final nonce = DateTime.now().microsecondsSinceEpoch;
      final password = 'ShiftMate!${Random.secure().nextInt(1 << 32)}-$nonce';
      Future<SupabaseRepository> register(String role) async {
        final client = SupabaseClient(
          url,
          key,
          authOptions: AuthClientOptions(pkceAsyncStorage: _PkceStorage()),
        );
        addTearDown(client.dispose);
        final repository = SupabaseRepository(client);
        final email = 'shiftmate-$role-$nonce@example.com';
        await repository.signUp(email, password);
        expect(
          client.auth.currentSession,
          isNotNull,
          reason: 'Uporabi lokalni Auth s samodejno potrditvijo e-pošte.',
        );
        await repository.signOut();
        expect(repository.userId, isNull);
        await repository.signIn(email, password);
        expect(await repository.load(), isNull);
        return repository;
      }

      final owner = await register('owner');
      final worker = await register('employee');
      final outsider = await register('other-owner');
      await owner.createBusiness('Kavarna Demo $nonce', 'Lastnik Demo');
      await outsider.createBusiness('Druga kavarna $nonce', 'Drugi Lastnik');
      final token = await owner.invite(worker.email!, 'Strežba', 12, 40);
      await worker.join(token, 'Zaposleni Demo');
      final workspace = (await worker.load())!;
      final businessId = workspace.businessId;
      final workerId = workspace.members.single.id;
      expect(workspace.members.single.role, 'employee');
      final start = DateTime.now().toUtc().subtract(const Duration(days: 3));
      final end = start.add(const Duration(hours: 4));
      final availability = Availability(
        id: '',
        businessId: businessId,
        memberId: workerId,
        start: start,
        end: end,
        available: true,
      );
      await worker.save('availabilities', availability.toJson());
      final available = (await worker.load())!.availabilities.single;
      await worker.save('availabilities', {
        ...available.toJson(),
        'ends_at': end.add(const Duration(hours: 1)).toIso8601String(),
      });
      final shift = Shift(
        id: '',
        businessId: businessId,
        position: 'Strežba',
        start: start,
        end: end,
      );
      await owner.save('shifts', shift.toJson());
      expect((await worker.load())!.shifts, isEmpty);
      expect(
        await outsider.client
            .from('business_members')
            .select()
            .eq('id', workerId),
        isEmpty,
      );

      final state = AppState(owner, MemoryCache());
      addTearDown(state.dispose);
      await state.refresh();
      expect(state.error, isNull);
      expect(state.isEmployer, isTrue);
      expect(
        state.data!.availabilities.single.end,
        available.end.add(const Duration(hours: 1)),
      );
      final draft = SchedulingState(state);
      addTearDown(draft.dispose);
      draft.generate(start.subtract(const Duration(minutes: 1)), end);
      expect(draft.proposal!.shifts.single.memberId, workerId);
      expect((await worker.load())!.shifts, isEmpty);
      expect(await draft.confirm(), isTrue, reason: draft.error);
      final assigned = (await worker.load())!.shifts.single;
      final workLog = {
        'business_id': businessId,
        'member_id': workerId,
        'shift_id': assigned.id,
        'starts_at': start.toIso8601String(),
        'ends_at': end.toIso8601String(),
        'break_minutes': 30,
        'note': 'Demonstracija',
      };
      await worker.save('work_logs', workLog);
      final pending = (await owner.load())!.logs.single;
      expect(pending.status, LogStatus.pending);
      await expectLater(
        worker.review(pending.id, true, ''),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(
        outsider.review(pending.id, true, ''),
        throwsA(isA<PostgrestException>()),
      );
      await owner.review(pending.id, false, 'Preveri odmor');
      final rejected = (await worker.load())!.logs.single;
      await worker.revise(rejected, start, end, 45, 'Dopolnitev');
      final corrected = (await owner.load())!.logs.single;
      await owner.revise(corrected, start, end, 30, 'Potrjeno po pregledu');
      expect(await owner.history(pending.id), hasLength(4));
      await worker.signOut();
      await worker.signIn('shiftmate-employee-$nonce@example.com', password);
      final reloaded = (await worker.load())!;
      expect(reloaded.logs.single.status, LogStatus.approved);
      final summary = DashboardSummary(
        reloaded,
        reloaded.members.single,
        DateTime.now(),
        start.subtract(const Duration(minutes: 1)),
        end,
      );
      expect(summary.approvedHours, 3.5);
      expect(summary.pay, 42);
      final reportData = (await owner.load())!;
      final report = HoursReport(reportData, reportData.logs);
      expect(report.csv, contains('42.00'));
      expect(report.html, contains('Zaposleni Demo'));
      expect(reloaded.notices, hasLength(3));
      final notice = reloaded.notices.first;
      await worker.save('notifications', {'id': notice['id'], 'seen': true});
      expect((await worker.load())!.notices.first['seen'], true);
      final base = reloaded.availabilities.single.toJson();
      final next = {...base, 'preference': 2};
      expect(await worker.syncAvailability(available.id, base, next), true);
      expect(await worker.syncAvailability(available.id, base, next), true);
      expect(
        await worker.syncAvailability(available.id, base, {
          ...next,
          'preference': 3,
        }),
        false,
      );
      await owner.save('business_members', {'id': workerId, 'active': false});
      expect((await worker.load())!.members.single.active, false);
      await worker.delete('availabilities', available.id);
      expect((await worker.load())!.availabilities, isEmpty);
    },
  );
}
