import 'package:flutter_test/flutter_test.dart';
import 'package:shiftmate_business/models/domain.dart';
import 'package:shiftmate_business/providers/app_state.dart';
import 'package:shiftmate_business/services/hours_report.dart';
import 'package:shiftmate_business/services/scheduling_service.dart';

import 'fixtures.dart';

class SyncRepository extends FakeRepository {
  SyncRepository() : super(userId: 'user-a', data: workspace());
  bool conflict = true;
  final sent = <Json>[];
  @override
  Future<bool> syncAvailability(String id, Json before, Json after) async {
    sent.add({'id': id, 'before': before, 'after': after});
    return !conflict;
  }
}

void main() {
  test('Stari član je aktiven, neaktivnega ne moremo razporediti', () {
    final row = employee().toJson()..remove('active');
    expect(Member.fromJson(row).active, isTrue);
    final former = Member.fromJson({...row, 'active': false});
    final proposal = const SchedulingService().generate(
      members: [former],
      unassigned: [shift()],
      availability: [window()],
      assigned: [],
      minRestHours: 11,
    );
    expect(proposal.shifts.single.memberId, isNull);
  });
  test('Izvoz uporablja potrjene ure in pravilno zaščiti besedilo', () {
    final data = workspace();
    final selected = Workspace.fromJson({
      ...data.toJson(),
      'business_name': 'A & B',
      'members': [
        {...employee().toJson(), 'name': '=Test; "Žiga"'},
      ],
    });
    final report = HoursReport(selected, [
      log(),
      log(status: LogStatus.rejected),
      log(status: LogStatus.approved),
      WorkLog.fromJson({
        ...log(status: LogStatus.approved).toJson(),
        'business_id': 'other',
      }),
    ]);
    expect(report.rows, hasLength(1));
    expect(report.hours, 7.5);
    expect(report.pay, 75);
    expect(report.csv, contains('''"'=Test; ""Žiga"""'''));
    expect(report.html, contains('A &amp; B'));
    expect(report.html, contains('75.00'));
  });
  test(
    'Ponovljena offline sprememba ohrani osnovo in konflikt do potrditve',
    () async {
      final repo = SyncRepository();
      final state = AppState(repo, MemoryCache());
      addTearDown(state.dispose);
      addTearDown(repo.close);
      await state.refresh();
      repo.failure = Exception('offline');
      await state.refresh();
      expect(state.offline, true);
      final old = window();
      final first = {...old.toJson(), 'available': false};
      expect(await state.queueAvailability(old, first), true);
      final second = {...first, 'preference': 2};
      expect(
        await state.queueAvailability(Availability.fromJson(first), second),
        true,
      );
      repo.failure = null;
      await state.refresh();
      expect(state.pending, contains('v'));
      expect(repo.sent.last['before'], old.toJson());
      expect(repo.sent.last['after'], second);
      repo.conflict = false;
      await state.refresh();
      expect(state.pending, isEmpty);
    },
  );
}
