import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import '../../features/overlay/domain/overlay_settings.dart';
import 'business.dart';
import 'plan_option.dart';
import 'team_work.dart';

class BusinessScreen extends ConsumerStatefulWidget {
  const BusinessScreen({super.key, this.embedded = false, this.onManage});
  final VoidCallback? onManage;
  final bool embedded;
  @override
  ConsumerState<BusinessScreen> createState() => _BusinessState();
}

class _BusinessState extends ConsumerState<BusinessScreen> {
  bool annual = true;
  String? selection;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(businessProvider).refresh(catalog: true);
    });
  }

  Future<String?> input(String title,
      {String initial = '', int limit = 32}) async {
    var value = initial;
    return showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(title),
                content: TextFormField(
                    initialValue: initial,
                    maxLength: limit,
                    autofocus: true,
                    onChanged: (s) => value = s),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, value.trim()),
                      child: const Text('Continue'))
                ]));
  }

  Future<bool> confirm(String title, String body) async =>
      await showDialog<bool>(
          context: context,
          builder: (ctx) =>
              AlertDialog(title: Text(title), content: Text(body), actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Confirm'))
              ])) ??
      false;

  Future<void> brand(BusinessController b) async {
    final team = b.team!;
    final company =
        await input('Company name', initial: team['company'], limit: 40);
    if (!mounted || company == null || company.isEmpty) return;
    final project =
        await input('Project or site (optional)', initial: team['project']);
    if (!mounted || project == null) return;
    final style = await showDialog<StudioTemplate>(
        context: context,
        builder: (ctx) =>
            SimpleDialog(title: const Text('Team watermark'), children: [
              for (final t in StudioTemplate.values.skip(1))
                SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, t),
                    child: Text(t.label))
            ]));
    if (!mounted || style == null) return;
    var logo = team['logo'] as String;
    if (logo.isEmpty ||
        await confirm('Replace logo?', 'Cancel to keep the current logo.')) {
      try {
        final pick = await ImagePicker().pickImage(
            source: ImageSource.gallery,
            maxWidth: 88,
            maxHeight: 88,
            requestFullMetadata: false);
        if (pick == null) return;
        final image = img.decodeImage(await pick.readAsBytes());
        if (image == null) throw const FormatException();
        final thumbnail =
            img.copyResize(image, width: 88, height: 88, maintainAspect: true);
        thumbnail.exif = img.ExifData();
        logo = base64Encode(img.encodePng(thumbnail));
        if (logo.length > 48000) throw const FormatException();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Choose a small PNG or JPG logo.')));
        }
        return;
      }
    }
    if (mounted &&
        await confirm('Apply to everyone?',
            'Share the logo, $company, $project and ${style.label} with all linked employees.')) {
      await b.admin('brand', {
        'company': company,
        'project': project,
        'template': style.name,
        'logo': logo
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = ref.watch(businessProvider);
    final team = b.active ? b.team : null;
    final disabled = b.busy || b.checkoutOpen;
    final plans = [
      for (final id in businessProducts)
        ...b.plans.where((p) =>
            p.id == id && p.basePlanId == (annual ? 'annual' : 'monthly'))
    ];
    final selected =
        plans.where((p) => p.id == selection).firstOrNull ?? plans.firstOrNull;
    final members = team?['members'] as List? ?? [];
    final configured = team?['company'] != '';
    return Scaffold(
        appBar: widget.embedded
            ? null
            : AppBar(title: const Text('SurveyCam Business')),
        body: SafeArea(
            child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                children: [
              DecoratedBox(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                          colors: [Color(0xff10283c), Color(0xff125f60)])),
                  child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(children: [
                              Icon(Icons.groups_rounded,
                                  color: Color(0xffffd574), size: 26),
                              SizedBox(width: 8),
                              Flexible(
                                  child: Text('SurveyCam Business',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xffffd574))))
                            ]),
                            const SizedBox(height: 12),
                            Text(
                                team != null && configured
                                    ? team['company']
                                    : 'One brand for every site',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 23,
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Text(
                                team == null
                                    ? 'All Pro and Studio tools for one admin and 5, 10, 25 or 50 employees.'
                                    : [
                                        if (team['project'] != '')
                                          team['project'],
                                        if (b.linked) team['label'],
                                        StudioTemplate.parse(team['template'])
                                            .label
                                      ].join(' · '),
                                style: const TextStyle(
                                    color: Colors.white, height: 1.5))
                          ]))),
              const SizedBox(height: 16),
              if (team == null && !b.linked) ...[
                const Text(
                    'Includes branded photos and videos, Before & After PDFs, site checklists and client sign-off.'),
                const SizedBox(height: 14),
                Text('Business exclusives',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                for (final detail in [
                  if (b.advertiseReviews) ...const [
                    (
                      Icons.fact_check_outlined,
                      'Approve a submitted report or request a retake with feedback'
                    ),
                    (
                      Icons.insights_rounded,
                      'See 30 days of reports and capture counts by employee'
                    ),
                    (
                      Icons.radar,
                      'Warn staff when they capture outside your site boundary'
                    ),
                  ],
                  (
                    Icons.branding_watermark_outlined,
                    'Lock a shared logo and template for linked employees'
                  ),
                  (
                    Icons.badge_outlined,
                    'Show project names and staff IDs on captures'
                  ),
                  (
                    Icons.person_add_alt_1_outlined,
                    'Invite staff with private codes and reassign seats'
                  )
                ])
                  Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(children: [
                        Icon(detail.$1,
                            size: 20, color: const Color(0xff74e7c1)),
                        const SizedBox(width: 12),
                        Expanded(child: Text(detail.$2))
                      ])),
              ],
              if (b.reviewTools) ...[
                if (!b.linked)
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.radar),
                      title: const Text('Site boundary'),
                      subtitle: Text(readSite(team?['site']) == null
                          ? 'Set a capture warning for the team'
                          : '${readSite(team?['site'])!['radius']} m · Edit or disable'),
                      onTap: b.busy ? null : () => editSite(context, b)),
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.fact_check_outlined),
                    title: const Text('Report reviews'),
                    subtitle: Text(b.linked
                        ? 'Check feedback on submitted PDFs'
                        : 'Approve, request retakes and see employee activity'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: b.busy
                        ? null
                        : () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                                builder: (_) => const TeamWork()))),
              ],
              if (b.busy) const LinearProgressIndicator(),
              if (b.message != null &&
                  (team != null || b.linked || !b.configured))
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(b.message!)),
              if (!b.configured)
                const Text(
                    'Team access requires the Play version with online verification.')
              else if (b.linked) ...[
                const Text(
                    'Your administrator controls the team watermark. Connect regularly to refresh access. Personal plans remain separate.'),
                OutlinedButton(
                    onPressed: b.busy
                        ? null
                        : () async {
                            if (await confirm('Leave team?',
                                'You will need a new invite to rejoin.')) {
                              await b.leave();
                            }
                          },
                    child: const Text('Leave team')),
              ] else if (team != null) ...[
                Text(
                    '${members.length} of ${team['seats']} employee seats used',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                    value: members.length / team['seats'], minHeight: 7),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                    onPressed: b.busy ? null : () => brand(b),
                    icon: const Icon(Icons.branding_watermark_outlined),
                    label: Text(configured
                        ? 'Edit team branding'
                        : 'Set company logo & template')),
                FilledButton.icon(
                    onPressed: b.busy ||
                            !configured ||
                            members.length >= team['seats']
                        ? null
                        : () async {
                            final label = await input('Employee ID or name');
                            if (label != null && label.isNotEmpty) {
                              await b.admin('invite', {'label': label});
                            }
                          },
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Invite employee')),
                if (b.invite != null)
                  Card(
                      child: ListTile(
                          title: SelectableText(b.invite!),
                          subtitle: const Text(
                              'One use · 24 hours. Share privately with this employee.'),
                          trailing: IconButton(
                              tooltip: 'Copy invite',
                              onPressed: () => Clipboard.setData(
                                  ClipboardData(text: b.invite!)),
                              icon: const Icon(Icons.copy)))),
                for (final row in members)
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(row['label']),
                      subtitle: Text(
                          row['joined'] == 1 ? 'Linked' : 'Invite pending'),
                      trailing: IconButton(
                          tooltip: 'Release seat',
                          icon: const Icon(Icons.person_remove_outlined),
                          onPressed: b.busy
                              ? null
                              : () async {
                                  if (await confirm('Release this seat?',
                                      'Remove ${row['label']}? Linked devices can retain access for up to 15 minutes.')) {
                                    await b.admin('remove', {'id': row['id']});
                                  }
                                })),
                if (widget.onManage != null)
                  OutlinedButton.icon(
                      onPressed: widget.onManage,
                      icon: const Icon(Icons.manage_accounts_outlined),
                      label: const Text('Manage or cancel in Google Play')),
                const Text(
                    'Open Business after renewal to refresh team access. Removing a seat does not change your plan price.'),
              ] else ...[
                OutlinedButton.icon(
                    onPressed: disabled
                        ? null
                        : () async {
                            final code =
                                await input('Enter private invite code');
                            if (code != null && code.isNotEmpty) {
                              await b.join(code);
                            }
                          },
                    icon: const Icon(Icons.key),
                    label: const Text('Join with a team code')),
                const SizedBox(height: 12),
                const Text('Choose your team size',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Monthly')),
                      ButtonSegment(value: true, label: Text('Yearly'))
                    ],
                    selected: {
                      annual
                    },
                    onSelectionChanged: disabled
                        ? null
                        : (s) => setState(() => annual = s.single)),
                const SizedBox(height: 10),
                for (final plan in plans)
                  PlanOption(
                      key: Key('business-plan-${plan.id}'),
                      title: '${plan.id.split('_').last} employees',
                      price: plan.singleIntroPrice == null
                          ? Text(plan.renewalPrice)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                  Text('${plan.introDiscountPercent}% OFF',
                                      style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                          fontWeight: FontWeight.bold)),
                                  Text(plan.renewalPrice,
                                      style: const TextStyle(
                                          decoration:
                                              TextDecoration.lineThrough)),
                                  Text('${plan.singleIntroPrice} first year'),
                                ]),
                      detail: plan.singleIntroPrice == null
                          ? '1 admin included · ${annual ? 'Yearly' : 'Monthly'} team total'
                          : '1 admin included · Then ${plan.renewalPrice}/year',
                      selected: plan == selected,
                      onSelect: disabled
                          ? null
                          : () => setState(() => selection = plan.id)),
                if (selected != null)
                  FilledButton.icon(
                      key: const Key('business-checkout'),
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52)),
                      icon: const Icon(Icons.groups_rounded),
                      onPressed: disabled
                          ? null
                          : () async {
                              final period = annual ? 'year' : 'month';
                              if (await confirm('Start Business?',
                                  '1 admin + ${selected.id.split('_').last} employees. ${selected.singleIntroPrice == null ? '' : '${selected.singleIntroPrice} for the first year. '}The team plan renews at ${selected.renewalPrice} per $period until cancelled in Google Play. Any personal subscription continues separately.')) {
                                if (!mounted) return;
                                await b.buy(selected);
                              }
                            },
                      label: Text(
                          b.checkoutOpen
                              ? 'Waiting for Google Play…'
                              : selected.singleIntroPrice != null
                                  ? 'Subscribe · ${selected.singleIntroPrice} first year'
                                  : 'Subscribe · ${selected.renewalPrice} / ${annual ? 'year' : 'month'}',
                          textAlign: TextAlign.center))
                else if (!b.busy)
                  const Text(
                      'This billing period is unavailable. Try the other period or refresh.'),
                if (b.message != null)
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(b.message!, textAlign: TextAlign.center)),
                const SizedBox(height: 8),
                const Text(
                    'One admin plus employee seats. Auto-renews until cancelled in Google Play. Existing personal subscriptions continue separately.'),
              ],
              if (b.configured)
                TextButton(
                    onPressed: b.busy ? null : () => b.refresh(catalog: true),
                    child: const Text('Restore & refresh')),
              const Divider(),
              const Text(
                  'Team settings and work IDs are shared online. Review requests share report IDs, counts and feedback. You control how you share media and PDFs.'),
            ])));
  }
}
