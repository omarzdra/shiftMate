import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/domain.dart';
import '../providers/app_state.dart';
import '../services/dashboard_summary.dart';
import '../services/hours_report.dart';
import '../widgets/common.dart';
import 'editors.dart';
import 'scheduling_screen.dart';

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({super.key});
  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  int index = 0;
  Timer? refreshTimer;
  @override
  void initState() {
    super.initState();
    refreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      final state = context.read<AppState>();
      if (!state.busy && state.userId != null) unawaited(state.refresh());
    });
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final labels = [
      'Pregled',
      s.isEmployer ? 'Urnik' : 'Moje izmene',
      s.isEmployer ? 'Zaposleni' : 'Na voljo',
      'Delovne ure',
      'Profil',
    ];
    const icons = [
      Icons.space_dashboard_outlined,
      Icons.calendar_month_outlined,
      Icons.people_outline,
      Icons.timer_outlined,
      Icons.person_outline,
    ];
    final content = Column(
      children: [
        if (s.busy) const LinearProgressIndicator(minHeight: 2),
        if (s.offline)
          const MaterialBanner(
            content: Text(
              'Brez povezave · prikaz zadnjih shranjenih podatkov. Svoje obstoječe termine razpoložljivosti lahko urediš.',
            ),
            leading: Icon(Icons.cloud_off_outlined),
            actions: [SizedBox.shrink()],
          ),
        if (s.error != null)
          MaterialBanner(
            content: Text(s.error!),
            actions: [
              TextButton(
                onPressed: s.busy ? null : s.refresh,
                child: const Text('Poskusi znova'),
              ),
            ],
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: s.refresh,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: switch (index) {
                  0 => DashboardPage(
                    onNavigate: (v) => setState(() => index = v),
                  ),
                  1 => const ShiftsPage(),
                  2 =>
                    s.isEmployer
                        ? const EmployeesPage()
                        : const AvailabilityPage(),
                  3 => const WorkHoursPage(),
                  _ => const ProfilePage(),
                },
              ),
            ),
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 840;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ShiftMate',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  s.data!.businessName,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Obvestila',
                icon: Badge(
                  isLabelVisible: s.data!.notices.any(
                    (n) => n['seen'] == false,
                  ),
                  child: const Icon(Icons.notifications_outlined),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const NotificationsPage(),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Osveži podatke',
                onPressed: s.busy ? null : s.refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: wide
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: index,
                      onDestinationSelected: (v) => setState(() => index = v),
                      labelType: NavigationRailLabelType.all,
                      destinations: [
                        for (var i = 0; i < labels.length; i++)
                          NavigationRailDestination(
                            icon: Icon(icons[i]),
                            label: Text(labels[i]),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: content),
                  ],
                )
              : content,
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: index,
                  onDestinationSelected: (v) => setState(() => index = v),
                  destinations: [
                    for (var i = 0; i < labels.length; i++)
                      NavigationDestination(
                        icon: Icon(icons[i]),
                        label: labels[i],
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  DateTimeRange? range;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final now = DateTime.now();
    final from = range?.start ?? DateTime(now.year, now.month);
    final until = range == null
        ? DateTime(now.year, now.month + 1)
        : DateTime(range!.end.year, range!.end.month, range!.end.day + 1);
    final summary = DashboardSummary(s.data!, s.me!, now, from, until);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageHeading(
          'Dober dan, ${s.me!.name.split(' ').first}.',
          s.isEmployer
              ? 'Pregled ekipe in naslednjih izmen.'
              : 'Tvoj delovni dan na enem mestu.',
          actions: [
            if (s.isEmployer) ...[
              FilledButton.icon(
                onPressed: s.busy || s.offline
                    ? null
                    : () => showDialog<void>(
                        context: context,
                        builder: (_) => IntervalEditor(state: s),
                      ),
                icon: const Icon(Icons.add),
                label: const Text('Nova izmena'),
              ),
              OutlinedButton.icon(
                onPressed: () => widget.onNavigate(2),
                icon: const Icon(Icons.people_outline),
                label: const Text('Zaposleni'),
              ),
              OutlinedButton.icon(
                onPressed: s.busy || s.offline
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => SchedulingScreen(state: s),
                        ),
                      ),
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Samodejni urnik'),
              ),
            ] else ...[
              FilledButton(
                onPressed: () => widget.onNavigate(2),
                child: const Text('Moja razpoložljivost'),
              ),
              OutlinedButton(
                onPressed: () => widget.onNavigate(3),
                child: const Text('Oddaj delovne ure'),
              ),
            ],
          ],
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final selected = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime(2100),
              initialDateRange:
                  range ??
                  DateTimeRange(
                    start: from,
                    end: until.subtract(const Duration(days: 1)),
                  ),
            );
            if (selected != null && mounted) setState(() => range = selected);
          },
          icon: const Icon(Icons.date_range),
          label: Text(
            '${dateLabel(from)} – ${dateLabel(until.subtract(const Duration(days: 1)))}',
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final width = c.maxWidth >= 600
                ? (c.maxWidth - 24) / 3
                : (c.maxWidth - 12) / 2;
            final values = s.isEmployer
                ? [
                    ('Zaposleni', '${summary.employees}'),
                    ('Današnje izmene', '${summary.today}'),
                    ('Nedodeljene izmene', '${summary.unassigned}'),
                    ('Čaka na potrditev', '${summary.pending}'),
                    (
                      'Potrjene ure',
                      '${summary.approvedHours.toStringAsFixed(1)} h',
                    ),
                  ]
                : [
                    (
                      'Opravljene ure',
                      '${summary.totalHours.toStringAsFixed(1)} h',
                    ),
                    (
                      'Ure v čakanju',
                      '${summary.pendingHours.toStringAsFixed(1)} h',
                    ),
                    (
                      'Potrjene ure',
                      '${summary.approvedHours.toStringAsFixed(1)} h',
                    ),
                    (
                      'Predvideno plačilo',
                      '${summary.pay.toStringAsFixed(2)} €',
                    ),
                  ];
            return Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final v in values)
                  SizedBox(
                    width: width,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(v.$1),
                            const SizedBox(height: 12),
                            Text(
                              v.$2,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (!s.isEmployer)
          const Padding(
            padding: EdgeInsets.only(bottom: 24),
            child: Text(
              'Informativni izračun iz potrjenih ur. To ni uradni obračun plače.',
            ),
          ),
        const SizedBox(height: 12),
        Text(
          s.isEmployer ? 'Prihajajoče izmene' : 'Naslednje izmene',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        if (summary.upcoming.isEmpty)
          const EmptyState(
            'Ni prihajajočih izmen',
            'Nove dodelitve se bodo pojavile tukaj.',
          ),
        for (final shift in summary.upcoming.take(5))
          ShiftCard(shift: shift, state: s),
      ],
    );
  }
}

class ShiftCard extends StatelessWidget {
  const ShiftCard({
    super.key,
    required this.shift,
    required this.state,
    this.onEdit,
    this.onDelete,
  });
  final Shift shift;
  final AppState state;
  final VoidCallback? onEdit, onDelete;
  @override
  Widget build(BuildContext context) {
    final member = state.data!.members
        .where((m) => m.id == shift.memberId)
        .firstOrNull;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(state.compact ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    intervalLabel(shift.start, shift.end),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (onEdit != null)
                  PopupMenuButton<String>(
                    tooltip: 'Možnosti izmene',
                    onSelected: (v) => v == 'edit' ? onEdit!() : onDelete!(),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Uredi')),
                      PopupMenuItem(value: 'delete', child: Text('Izbriši')),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${shift.position} · ${shift.hours.toStringAsFixed(1)} h'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(
                  shift.memberId == null ? 'Nedodeljeno' : 'Dodeljeno',
                  good: shift.memberId != null,
                ),
                if (member != null) Text(member.name),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ShiftsPage extends StatefulWidget {
  const ShiftsPage({super.key});
  @override
  State<ShiftsPage> createState() => _ShiftsPageState();
}

class _ShiftsPageState extends State<ShiftsPage> {
  int days = 0;
  DateTime focus = DateUtils.dateOnly(DateTime.now());

  DateTime offset(DateTime date, int count) =>
      DateTime(date.year, date.month, date.day + count);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final first = days == 7 ? offset(focus, 1 - focus.weekday) : focus;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageHeading(
          s.isEmployer ? 'Urnik' : 'Moje izmene',
          'Razpored po datumu. Časi so prikazani v lokalnem času naprave.',
          actions: [
            if (s.isEmployer) ...[
              FilledButton.icon(
                onPressed: s.busy || s.offline
                    ? null
                    : () => showDialog<void>(
                        context: context,
                        builder: (_) => IntervalEditor(state: s),
                      ),
                icon: const Icon(Icons.add),
                label: const Text('Nova izmena'),
              ),
              OutlinedButton.icon(
                onPressed: s.busy || s.offline
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => SchedulingScreen(state: s),
                        ),
                      ),
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Samodejni urnik'),
              ),
            ],
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final entry in [(0, 'Vse'), (1, 'Dan'), (7, 'Teden')])
              ChoiceChip(
                label: Text(entry.$2),
                selected: days == entry.$1,
                onSelected: (_) => setState(() => days = entry.$1),
              ),
          ],
        ),
        if (days > 0)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: 'Prejšnje obdobje',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() => focus = offset(focus, -days)),
              ),
              TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: focus,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2200),
                  );
                  if (picked != null && mounted) setState(() => focus = picked);
                },
                child: Text(dateLabel(first)),
              ),
              IconButton(
                tooltip: 'Naslednje obdobje',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(() => focus = offset(focus, days)),
              ),
              TextButton(
                onPressed: () =>
                    setState(() => focus = DateUtils.dateOnly(DateTime.now())),
                child: const Text('Danes'),
              ),
            ],
          ),
        if (s.data!.shifts.isEmpty && days == 0)
          const EmptyState(
            'Ni izmen',
            'Delodajalec lahko ustvari prvo izmeno.',
          ),
        for (int day = 0; day < (days == 0 ? 1 : days); day++) ...[
          if (days > 0)
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text(
                dateLabel(offset(first, day)),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          if (days > 0 &&
              !s.data!.shifts.any(
                (shift) =>
                    shift.start.isBefore(offset(first, day + 1)) &&
                    shift.end.isAfter(offset(first, day)),
              ))
            const Text('Ni izmen'),
          for (final shift in s.data!.shifts.where(
            (shift) =>
                days == 0 ||
                shift.start.isBefore(offset(first, day + 1)) &&
                    shift.end.isAfter(offset(first, day)),
          ))
            ShiftCard(
              shift: shift,
              state: s,
              onEdit: s.isEmployer && !s.offline && !s.busy
                  ? () => showDialog<void>(
                      context: context,
                      builder: (_) => IntervalEditor(state: s, shift: shift),
                    )
                  : null,
              onDelete: () => deleteEntry(context, s, 'shifts', shift.id),
            ),
        ],
      ],
    );
  }
}

class EmployeesPage extends StatelessWidget {
  const EmployeesPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final members = s.data!.members.where((m) => !m.isEmployer).toList();
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageHeading(
          'Zaposleni',
          'Ekipa, delovne pozicije in urne postavke.',
          actions: [
            FilledButton.icon(
              onPressed: s.busy || s.offline ? null : () => invite(context, s),
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Povabi zaposlenega'),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Razpoložljivost ekipe')),
                    body: const AvailabilityPage(),
                  ),
                ),
              ),
              icon: const Icon(Icons.event_available),
              label: const Text('Razpoložljivost ekipe'),
            ),
          ],
        ),
        if (members.isEmpty)
          const EmptyState(
            'Ekipa še ni povezana',
            'Povabi zaposlenega z njegovim e-poštnim naslovom.',
          ),
        for (final m in members)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                child: Text(m.name.substring(0, 1).toUpperCase()),
              ),
              title: Text(m.active ? m.name : '${m.name} · neaktiven'),
              subtitle: Text(
                '${m.position}\n${m.hourlyRate.toStringAsFixed(2)} €/h · največ ${m.maxWeeklyHours.toStringAsFixed(0)} h/teden',
              ),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                enabled: !s.offline && !s.busy,
                tooltip: 'Upravljaj zaposlenega',
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Uredi zaposlenega'),
                  ),
                  PopupMenuItem(
                    value: 'active',
                    child: Text(m.active ? 'Deaktiviraj' : 'Ponovno aktiviraj'),
                  ),
                ],
                onSelected: (action) async {
                  if (action == 'edit') {
                    await editMember(context, s, m);
                    return;
                  }
                  await s.run(
                    () => s.repository.save('business_members', {
                      'id': m.id,
                      'active': !m.active,
                    }),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  Future<void> invite(BuildContext context, AppState s) async {
    final values = await editFields(context, 'Povabi zaposlenega', const [
      EditorField('email', 'E-pošta'),
      EditorField('position', 'Delovna pozicija', value: 'Strežba'),
      EditorField('rate', 'Urna postavka (€)', value: '10', numeric: true),
      EditorField('hours', 'Največ ur na teden', value: '40', numeric: true),
    ]);
    if (values == null) return;
    String? token;
    final ok = await s.run(() async {
      token = await s.repository.invite(
        values['email']!,
        values['position']!,
        double.parse(values['rate']!.replaceAll(',', '.')),
        double.parse(values['hours']!.replaceAll(',', '.')),
      );
    });
    if (ok && context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Vabilo je pripravljeno'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kodo posreduj osebi ${values['email']}. Velja 7 dni in jo lahko uporabi samo ta potrjeni e-poštni naslov.',
              ),
              const SizedBox(height: 16),
              SelectableText(token!),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: token!));
              },
              child: const Text('Kopiraj kodo'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Zapri'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> editMember(BuildContext context, AppState s, Member m) async {
    final v = await editFields(context, 'Podatki zaposlenega', [
      EditorField('name', 'Ime in priimek', value: m.name),
      EditorField('position', 'Delovna pozicija', value: m.position),
      EditorField(
        'rate',
        'Urna postavka (€)',
        value: '${m.hourlyRate}',
        numeric: true,
      ),
      EditorField(
        'hours',
        'Največ ur na teden',
        value: '${m.maxWeeklyHours}',
        numeric: true,
      ),
    ]);
    if (v != null) {
      await s.run(
        () => s.repository.save('business_members', {
          'id': m.id,
          'name': v['name'],
          'position': v['position'],
          'hourly_rate': double.parse(v['rate']!.replaceAll(',', '.')),
          'max_weekly_hours': double.parse(v['hours']!.replaceAll(',', '.')),
        }),
      );
    }
  }
}

class AvailabilityPage extends StatelessWidget {
  const AvailabilityPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final entries = s.data!.availabilities;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageHeading(
          s.isEmployer ? 'Razpoložljivost ekipe' : 'Moja razpoložljivost',
          'Določi celoten časovni interval. Nerazpoložljivost ima prednost.',
          actions: [
            if (!s.isEmployer)
              FilledButton.icon(
                onPressed: s.busy || s.offline
                    ? null
                    : () => showDialog<void>(
                        context: context,
                        builder: (_) => IntervalEditor(state: s),
                      ),
                icon: const Icon(Icons.add),
                label: const Text('Dodaj razpoložljivost'),
              ),
          ],
        ),
        for (final entry in s.pending.entries)
          Card(
            child: ListTile(
              title: Text(
                s.offline
                    ? 'Lokalna sprememba čaka na povezavo'
                    : 'Sprememba čaka na uskladitev',
              ),
              subtitle: Text(
                intervalLabel(
                  instant(entry.value['after']['starts_at']),
                  instant(entry.value['after']['ends_at']),
                ),
              ),
              trailing: IconButton(
                tooltip: 'Zavrzi lokalno spremembo',
                icon: const Icon(Icons.undo),
                onPressed: s.busy ? null : () => s.discardPending(entry.key),
              ),
            ),
          ),
        if (entries.isEmpty)
          const EmptyState(
            'Ni razpoložljivosti',
            'Dodaj termine, da bo mogoče načrtovati izmene.',
          ),
        for (final a in entries)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    intervalLabel(a.start, a.end),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (s.isEmployer)
                    Text(
                      s.data!.members
                              .where((m) => m.id == a.memberId)
                              .firstOrNull
                              ?.name ??
                          'Zaposleni',
                    ),
                  const SizedBox(height: 8),
                  StatusBadge(
                    a.available ? 'Na voljo' : 'Ni na voljo',
                    good: a.available,
                    bad: !a.available,
                  ),
                  if (!s.isEmployer)
                    Wrap(
                      children: [
                        TextButton(
                          onPressed:
                              s.busy ||
                                  (!s.offline && s.pending.containsKey(a.id))
                              ? null
                              : () => showDialog<void>(
                                  context: context,
                                  builder: (_) => IntervalEditor(
                                    state: s,
                                    availability: s.pending[a.id] == null
                                        ? a
                                        : Availability.fromJson(
                                            s.pending[a.id]['after'] as Json,
                                          ),
                                  ),
                                ),
                          child: const Text('Uredi'),
                        ),
                        TextButton(
                          onPressed: s.busy || s.offline
                              ? null
                              : () => deleteEntry(
                                  context,
                                  s,
                                  'availabilities',
                                  a.id,
                                ),
                          child: const Text('Izbriši'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class WorkHoursPage extends StatefulWidget {
  const WorkHoursPage({super.key});
  @override
  State<WorkHoursPage> createState() => _WorkHoursPageState();
}

class _WorkHoursPageState extends State<WorkHoursPage> {
  String status = 'all', member = 'all';
  DateTimeRange? range;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final logs = s.data!.logs
        .where(
          (l) =>
              (status == 'all' || l.status.name == status) &&
              (member == 'all' || l.memberId == member) &&
              (range == null ||
                  !l.start.isBefore(range!.start) &&
                      l.start.isBefore(
                        DateTime(
                          range!.end.year,
                          range!.end.month,
                          range!.end.day + 1,
                        ),
                      )),
        )
        .toList();
    final pay = logs.fold<double>(0, (v, l) => v + l.pay);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageHeading(
          'Delovne ure',
          s.isEmployer
              ? 'Preglej oddane evidence in potrdi opravljeno delo.'
              : 'Oddaj ure za opravljeno izmeno in spremljaj potrditev.',
          actions: [
            if (s.isEmployer)
              for (final format in ['CSV', 'PDF'])
                OutlinedButton(
                  onPressed: logs.any((l) => l.status == LogStatus.approved)
                      ? () async {
                          try {
                            await HoursReport(
                              s.data!,
                              logs,
                            ).export(format == 'PDF');
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Izvoz ni uspel. Preveri dovoljenja za shranjevanje ali tiskanje.',
                                  ),
                                ),
                              );
                            }
                          }
                        }
                      : null,
                  child: Text('Izvozi $format'),
                ),
            if (!s.isEmployer)
              FilledButton.icon(
                onPressed: s.busy || s.offline
                    ? null
                    : () => submit(context, s),
                icon: const Icon(Icons.add),
                label: const Text('Oddaj evidenco'),
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final pair in [
              ('all', 'Vse'),
              ('pending', 'V čakanju'),
              ('approved', 'Potrjeno'),
              ('rejected', 'Zavrnjeno'),
            ])
              ChoiceChip(
                label: Text(pair.$2),
                selected: status == pair.$1,
                onSelected: (_) => setState(() => status = pair.$1),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (s.isEmployer)
          DropdownButtonFormField<String>(
            initialValue: member,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Zaposleni'),
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('Vsi zaposleni'),
              ),
              for (final m in s.data!.members.where((m) => !m.isEmployer))
                DropdownMenuItem(value: m.id, child: Text(m.name)),
            ],
            onChanged: (v) => setState(() => member = v!),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final v = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                  initialDateRange: range,
                );
                if (v != null && mounted) setState(() => range = v);
              },
              icon: const Icon(Icons.date_range),
              label: Text(
                range == null
                    ? 'Izberi obdobje'
                    : '${dateLabel(range!.start)} – ${dateLabel(range!.end)}',
              ),
            ),
            if (range != null)
              TextButton(
                onPressed: () => setState(() => range = null),
                child: const Text('Vsa obdobja'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Predvideno plačilo · ${pay.toStringAsFixed(2)} €',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Informativni izračun iz potrjenih ur v prikazanem izboru. To ni uradni obračun plače.',
                ),
              ],
            ),
          ),
        ),
        if (logs.isEmpty)
          const EmptyState(
            'Ni evidenc',
            'Oddane evidence se bodo pojavile tukaj.',
          ),
        for (final l in logs)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.data!.members
                            .where((m) => m.id == l.memberId)
                            .firstOrNull
                            ?.name ??
                        'Moja evidenca',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(intervalLabel(l.start, l.end)),
                  Text(
                    '${l.hours.toStringAsFixed(2)} h · odmor ${l.breakMinutes} min · ${l.hourlyRate.toStringAsFixed(2)} €/h',
                  ),
                  if (l.note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(l.note),
                    ),
                  const SizedBox(height: 12),
                  StatusBadge(
                    switch (l.status) {
                      LogStatus.pending => 'V čakanju',
                      LogStatus.approved => 'Potrjeno',
                      LogStatus.rejected => 'Zavrnjeno',
                    },
                    good: l.status == LogStatus.approved,
                    bad: l.status == LogStatus.rejected,
                  ),
                  if (!s.offline)
                    TextButton(
                      onPressed: () async {
                        final history = s.repository.history(l.id);
                        await showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Zgodovina evidence'),
                            content: SizedBox(
                              width: 440,
                              child: FutureBuilder<List<Json>>(
                                future: history,
                                builder: (_, snapshot) {
                                  if (snapshot.hasError) {
                                    return Text(
                                      AppState.message(snapshot.error!),
                                    );
                                  }
                                  if (!snapshot.hasData) {
                                    return const LinearProgressIndicator();
                                  }
                                  return ListView(
                                    shrinkWrap: true,
                                    children: [
                                      for (final row in snapshot.data!)
                                        Builder(
                                          builder: (_) {
                                            final old = WorkLog.fromJson(
                                              row['details'] as Json,
                                            );
                                            final actor =
                                                s.data?.members
                                                    .where(
                                                      (m) =>
                                                          m.userId ==
                                                          row['actor'],
                                                    )
                                                    .firstOrNull
                                                    ?.name ??
                                                (row['actor'] == s.userId
                                                    ? 'Jaz'
                                                    : 'Delodajalec');
                                            final status = switch (old.status) {
                                              LogStatus.pending => 'V čakanju',
                                              LogStatus.approved => 'Potrjeno',
                                              LogStatus.rejected => 'Zavrnjeno',
                                            };
                                            final recorded = instant(
                                              row['recorded_at'],
                                            );
                                            return ListTile(
                                              title: Text('$status · $actor'),
                                              subtitle: Text(
                                                '${dateLabel(recorded)} ${timeLabel(recorded)}\n${intervalLabel(old.start, old.end)} · ${old.hours.toStringAsFixed(2)} h\nOdmor: ${old.breakMinutes} min ${old.note} ${old.rejectionReason}',
                                              ),
                                            );
                                          },
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Zapri'),
                              ),
                            ],
                          ),
                        );
                      },
                      child: const Text('Zgodovina'),
                    ),
                  if ((s.isEmployer && l.status == LogStatus.pending) ||
                      (!s.isEmployer && l.status == LogStatus.rejected))
                    TextButton(
                      onPressed: s.busy || s.offline
                          ? null
                          : () => showDialog<void>(
                              context: context,
                              builder: (_) => IntervalEditor(state: s, log: l),
                            ),
                      child: Text(
                        s.isEmployer
                            ? 'Popravi in potrdi'
                            : 'Popravi in ponovno oddaj',
                      ),
                    ),
                  if (l.rejectionReason.isNotEmpty)
                    Text('Razlog: ${l.rejectionReason}'),
                  if (s.isEmployer && l.status == LogStatus.pending)
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: s.busy || s.offline
                              ? null
                              : () => s.run(
                                  () => s.repository.review(l.id, true, ''),
                                ),
                          icon: const Icon(Icons.check),
                          label: const Text('Potrdi'),
                        ),
                        TextButton(
                          onPressed: s.busy || s.offline
                              ? null
                              : () async {
                                  final v = await editFields(
                                    context,
                                    'Zavrni evidenco',
                                    const [
                                      EditorField('reason', 'Razlog zavrnitve'),
                                    ],
                                  );
                                  if (v != null) {
                                    await s.run(
                                      () => s.repository.review(
                                        l.id,
                                        false,
                                        v['reason']!,
                                      ),
                                    );
                                  }
                                },
                          child: const Text('Zavrni'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> submit(BuildContext context, AppState s) async {
    final shifts = s.data!.shifts
        .where(
          (shift) =>
              shift.memberId == s.me!.id &&
              shift.start.isBefore(DateTime.now()) &&
              !s.data!.logs.any((l) => l.shiftId == shift.id),
        )
        .toList();
    final selected = await showDialog<Shift>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Izberi opravljeno izmeno'),
        children: shifts.isEmpty
            ? [
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Ni izmen brez oddane evidence.'),
                ),
              ]
            : [
                for (final shift in shifts)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, shift),
                    child: Text(intervalLabel(shift.start, shift.end)),
                  ),
              ],
      ),
    );
    if (selected != null && context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (_) => IntervalEditor(state: s, logShift: selected),
      );
    }
  }
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final items = s.data?.notices ?? [];
    return Scaffold(
      appBar: AppBar(title: const Text('Obvestila')),
      body: RefreshIndicator(
        onRefresh: s.refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SwitchListTile(
              title: const Text('Obvestila o izmenah in urah'),
              value: s.me?.notifyUpdates ?? false,
              onChanged: s.offline || s.busy
                  ? null
                  : (v) => s.run(() => s.repository.setNotifications(v)),
            ),
            if (items.isEmpty)
              const EmptyState(
                'Ni obvestil',
                'Tu bodo prikazane spremembe urnika in evidenc.',
              ),
            for (final n in items)
              ListTile(
                leading: Icon(
                  n['seen'] == true
                      ? Icons.notifications_none
                      : Icons.notifications_active_outlined,
                ),
                title: Text(n['message'] as String),
                subtitle: Text(
                  '${dateLabel(instant(n['event_time']))} · ${timeLabel(instant(n['event_time']))}',
                ),
                trailing: n['seen'] == true
                    ? null
                    : IconButton(
                        tooltip: 'Označi kot prebrano',
                        icon: const Icon(Icons.done),
                        onPressed: s.offline || s.busy
                            ? null
                            : () => s.run(
                                () => s.repository.save('notifications', {
                                  'id': n['id'],
                                  'seen': true,
                                }),
                              ),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const PageHeading('Profil', 'Račun in nastavitve prikaza.'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.me!.name, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(s.repository.email ?? ''),
                const SizedBox(height: 16),
                StatusBadge(
                  s.isEmployer ? 'Delodajalec' : 'Delavec',
                  good: true,
                ),
                const SizedBox(height: 16),
                Text(s.data!.businessName),
              ],
            ),
          ),
        ),
        Card(
          child: SwitchListTile(
            title: const Text('Strnjen prikaz izmen'),
            subtitle: const Text('Nastavitev se shrani na tej napravi.'),
            value: s.compact,
            onChanged: s.setCompact,
          ),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: s.busy
              ? null
              : () async {
                  if (s.pending.isNotEmpty) {
                    final discard = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text(
                          'Zavrzi neusklajene spremembe in se odjavi?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Ostani prijavljen'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Zavrzi in odjavi'),
                          ),
                        ],
                      ),
                    );
                    if (discard != true) return;
                  }
                  await s.signOut();
                },
          icon: const Icon(Icons.logout),
          label: const Text('Odjava'),
        ),
      ],
    );
  }
}
