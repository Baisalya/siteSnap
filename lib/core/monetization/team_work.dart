import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../features/location/presentation/location_viewmodel.dart';
import 'business.dart';
import 'premium_policy.dart';

TeamData? readSite(Object? raw) {
  if (raw is! String) return null;
  try {
    final s = jsonDecode(raw) as TeamData;
    if ((s['lat'] as num).abs() <= 90 &&
        (s['lng'] as num).abs() <= 180 &&
        s['radius'] is int &&
        s['radius'] >= 50 &&
        s['radius'] <= 5000) {
      return s;
    }
  } catch (_) {
    return null;
  }
  return null;
}

String? siteWarning(TeamData site, Position? fix, DateTime now) {
  if (fix == null ||
      now.difference(fix.timestamp).inSeconds.abs() > 120 ||
      !fix.accuracy.isFinite ||
      fix.accuracy <= 0 ||
      !fix.latitude.isFinite ||
      !fix.longitude.isFinite) {
    return 'No recent GPS fix. The site boundary could not be checked.';
  }
  final distance = Geolocator.distanceBetween(fix.latitude, fix.longitude,
      (site['lat'] as num).toDouble(), (site['lng'] as num).toDouble());
  final radius = site['radius'] as int;
  if (distance + fix.accuracy <= radius) return null;
  if (distance - fix.accuracy <= radius) {
    return 'GPS accuracy is ±${fix.accuracy.round()} m. The site boundary is uncertain.';
  }
  return 'About ${distance.round()} m from the site centre, outside the $radius m boundary.';
}

Future<bool> confirmSiteCapture(BuildContext context, WidgetRef ref) async {
  if (!ref.read(premiumPolicyProvider).hasBusiness) return true;
  final b = ref.read(businessProvider);
  final site = readSite(b.team?['site']);
  if (!b.assigned || site == null) return true;
  final fix = ref.read(locationStreamProvider).asData?.value;
  final warning = siteWarning(
      site, fix?.fromCache == true ? null : fix?.position, DateTime.now());
  if (warning == null) return true;
  return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('Check site location'),
                  content: Text(warning),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Go back')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Capture anyway'))
                  ])) ??
      false;
}

Future<void> offerTeamReview(
    BuildContext context, WidgetRef ref, String proof, int count) async {
  final b = ref.read(businessProvider);
  if (!b.reviewTools || !b.assigned) return;
  final team = b.team;
  final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
              title: const Text('Request supervisor review?'),
              content: Text(
                  'Send report ${proof.substring(0, 8).toUpperCase()} and the count of $count captures to ${team!['company']} under your work ID. Share the PDF separately. SurveyCam sends no media, signatures or GPS coordinates.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Skip')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Send request'))
              ]));
  if (yes != true || !context.mounted) return;
  String message;
  try {
    if (b.team != team) throw StateError('Team changed. Request was not sent.');
    await b.reviewRequest('submit', {'proof': proof, 'captures': count});
    message =
        'Submitted. Check Business → Report reviews for a decision.';
  } catch (e) {
    message = e is StateError
        ? e.message
        : 'Could not confirm submission. Check Report reviews.';
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

Future<void> editSite(BuildContext context, BusinessController b) async {
  final site = readSite(b.team?['site']);
  final key = GlobalKey<FormState>();
  final data = <String, dynamic>{};
  final result = await showDialog<TeamData>(
      context: context,
      builder: (ctx) => AlertDialog(
              title: const Text('Site boundary'),
              content: SingleChildScrollView(
                  child: Form(
                      key: key,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text(
                            'Share one site centre with your team. Employees see a warning at capture. Their location stays on the phone.'),
                        for (final item in [
                          ('lat', 'Latitude', 90),
                          ('lng', 'Longitude', 180),
                          ('radius', 'Radius in metres', 5000)
                        ])
                          TextFormField(
                              initialValue: site?[item.$1]?.toString() ??
                                  (item.$1 == 'radius' ? '200' : ''),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true, signed: true),
                              decoration: InputDecoration(labelText: item.$2),
                              validator: (text) {
                                final radius = item.$1 == 'radius';
                                final n = radius
                                    ? int.tryParse(text ?? '')
                                    : double.tryParse(text ?? '');
                                if (n == null ||
                                    !n.isFinite ||
                                    n.abs() > item.$3 ||
                                    (radius && n < 50)) {
                                  return radius
                                      ? 'Use 50 to 5000 m'
                                      : 'Use −${item.$3} to ${item.$3}';
                                }
                                data[item.$1] = n;
                                return null;
                              })
                      ]))),
              actions: [
                if (site != null)
                  TextButton(
                      onPressed: () =>
                          Navigator.pop(ctx, <String, dynamic>{'radius': 0}),
                      child: const Text('Disable')),
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () {
                      if (key.currentState!.validate()) {
                        Navigator.pop(ctx, data);
                      }
                    },
                    child: const Text('Save'))
              ]));
  if (context.mounted && result != null && b.reviewTools && !b.linked) {
    await b.admin('site', result);
  }
}

class TeamWork extends ConsumerStatefulWidget {
  const TeamWork({super.key});
  @override
  ConsumerState<TeamWork> createState() => _TeamWorkState();
}

class _TeamWorkState extends ConsumerState<TeamWork> {
  TeamData? result;
  bool loading = false;
  String? error;
  int offset = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({TeamData? review, int page = 0}) async {
    if (loading) return;
    final b = ref.read(businessProvider);
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final value = await b.reviewRequest(
          b.linked
              ? 'mine'
              : review == null
                  ? 'inbox'
                  : 'review',
          {'cursor': page, ...?review});
      if (mounted) {
        setState(() {
          result = value;
          offset = page;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => error =
            e is StateError ? e.message : 'Check connection and refresh.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> decide(TeamData row, bool approve) async {
    var reason = '';
    final choice = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                    title: Text(
                        approve ? 'Approve this report?' : 'Request a retake'),
                    content: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                          'Check the report proof ID in the shared PDF before deciding.\n${row['proof'].toString().toUpperCase()}'),
                      if (!approve)
                        TextField(
                            maxLength: 140,
                            decoration: const InputDecoration(
                                labelText: 'What needs to change?'),
                            onChanged: (s) => update(() => reason = s.trim()))
                    ])),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: !approve && reason.isEmpty
                              ? null
                              : () => Navigator.pop(ctx, true),
                          child: Text(approve ? 'Approve' : 'Send feedback'))
                    ])));
    if (mounted && choice == true) {
      await load(page: offset, review: {
        'member': row['member'],
        'proof': row['proof'],
        'decision': approve ? 'approved' : 'retake',
        'reason': reason
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = ref.watch(businessProvider);
    final rows = (result?['reviews'] as List? ?? []).cast<TeamData>();
    final activity = (result?['activity'] as List? ?? []).cast<TeamData>();
    return Scaffold(
        appBar: AppBar(title: const Text('Report reviews'), actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: loading ? null : () => load(),
              icon: const Icon(Icons.refresh))
        ]),
        body: !b.reviewTools
            ? const Center(child: Text('Refresh Business access.'))
            : ListView(padding: const EdgeInsets.all(16), children: [
                if (loading) const LinearProgressIndicator(),
                if (error != null) Text(error!),
                if (!b.linked) ...[
                  Text('Employee activity',
                      style: Theme.of(context).textTheme.titleLarge),
                  const Text(
                      'Last 30 days · Submitted reports only. A capture can appear in more than one report.'),
                  for (final a in activity)
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(a['label']),
                        subtitle: Text(
                            "${a['reports']} reports · ${a['captures']} captures\n${a['approved']} approved · ${a['pending']} pending · ${a['retakes']} retakes")),
                  const Divider()
                ],
                Text(
                    b.linked
                        ? 'Your latest 100 requests · 30 days'
                        : 'Review queue',
                    style: Theme.of(context).textTheme.titleMedium),
                if (rows.isEmpty && !loading && error == null)
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                          'No requests yet. Employees can request review after sharing a Gallery PDF.')),
                for (final row in rows)
                  Card(
                      child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    "${row['label'] ?? 'My report'} · ${row['decision'].toString().toUpperCase()}",
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                Text(
                                    "${DateTime.fromMillisecondsSinceEpoch(row['submitted']).toString().substring(0, 16)} · ${row['captures']} captures"),
                                SelectableText(
                                    row['proof'].toString().toUpperCase(),
                                    style: const TextStyle(fontSize: 12)),
                                if (row['reason'] != '') Text(row['reason']),
                                if (!b.linked && row['decision'] == 'pending')
                                  Wrap(spacing: 8, children: [
                                    TextButton(
                                        onPressed: loading
                                            ? null
                                            : () => decide(row, false),
                                        child: const Text('Retake')),
                                    FilledButton(
                                        onPressed: loading
                                            ? null
                                            : () => decide(row, true),
                                        child: const Text('Approve'))
                                  ])
                              ]))),
                if (offset > 0)
                  TextButton(
                      onPressed:
                          loading ? null : () => load(page: offset - 100),
                      child: const Text('Newer reports')),
                if (result?['more'] == true)
                  TextButton(
                      onPressed:
                          loading ? null : () => load(page: offset + 100),
                      child: const Text('Older reports'))
              ]));
  }
}
