import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/services/pdf_proof_report_service.dart';
import '../../../core/services/pdf_report_approval.dart';
import 'pdf_signature_pad.dart';

class VisitDraft {
  bool compare = false, reverse = false, checklist = false, sign = false;
  String client = '';
  final tasks = [
    (task: 'Site overview captured', done: false),
    (task: 'Work completed', done: false),
    (task: 'Final inspection complete', done: false),
  ];

  Future<VisitDetails?> finish(BuildContext context) async {
    if (checklist && tasks.isEmpty) {
      throw const FormatException(
          'Add a checklist item or turn off the checklist.');
    }
    if (sign && client.trim().isEmpty) {
      throw const FormatException('Enter the client name before signing.');
    }
    final bytes = sign ? await showPdfSignaturePad(context) : null;
    if (sign && bytes == null) return null;
    return VisitDetails(
        compare: compare,
        checks: checklist ? List.unmodifiable(tasks) : const [],
        client: bytes == null
            ? null
            : PdfReportApproval(
                signerName: client.trim(), signatureImage: bytes));
  }
}

class VisitEditor extends StatefulWidget {
  const VisitEditor({super.key, required this.draft, required this.files});
  final VisitDraft draft;
  final List<File> files;
  @override
  State<VisitEditor> createState() => _VisitEditorState();
}

class _VisitEditorState extends State<VisitEditor> {
  VisitDraft get d => widget.draft;
  Future<void> edit([int? index]) async {
    var text = index == null ? '' : d.tasks[index].task;
    final value = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                title:
                    Text(index == null ? 'Add a site task' : 'Edit site task'),
                content: TextFormField(
                    initialValue: text,
                    autofocus: true,
                    maxLength: 80,
                    onChanged: (s) => text = s),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, text.trim()),
                      child: const Text('Save')),
                ]));
    if (value == null || value.isEmpty || !mounted) return;
    setState(() {
      final row = (task: value, done: false);
      if (index == null) {
        d.tasks.add(row);
      } else {
        d.tasks[index] = row;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final pair = widget.files.length == 2 &&
        widget.files.every((f) =>
            RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false)
                .hasMatch(f.path));
    final files = d.reverse ? widget.files.reversed.toList() : widget.files;
    return Theme(
        data: ThemeData.dark(useMaterial3: true).copyWith(
            colorScheme: const ColorScheme.dark(
                primary: Color(0xffffd575), onPrimary: Colors.black)),
        child: Card(
            margin: EdgeInsets.zero,
            color: const Color(0xff132333),
            child: ExpansionTile(
                initiallyExpanded: d.compare || d.sign || d.checklist,
                leading: const Icon(Icons.assignment_outlined,
                    color: Color(0xffffd575)),
                title: const Text('Studio report tools'),
                subtitle: Text([
                  if (d.compare) 'Before & After',
                  if (d.checklist)
                    '${d.tasks.where((c) => c.done).length}/${d.tasks.length} done',
                  if (d.sign) 'Client sign-off',
                  if (!d.compare && !d.checklist && !d.sign)
                    'Compare photos, add tasks or collect a signature'
                ].join(' · ')),
                children: [
                  SwitchListTile(
                      title: const Text('Before & After'),
                      subtitle: Text(pair
                          ? 'Two photos side by side'
                          : 'Select exactly two photos in Gallery'),
                      value: d.compare,
                      onChanged:
                          pair ? (v) => setState(() => d.compare = v) : null),
                  if (d.compare)
                    Row(children: [
                      for (var i = 0; i < 2; i++) ...[
                        if (i == 1)
                          IconButton(
                              tooltip: 'Swap photos',
                              icon: const Icon(Icons.swap_horiz),
                              onPressed: () =>
                                  setState(() => d.reverse = !d.reverse)),
                        Expanded(
                            child: Column(children: [
                          Image.file(files[i],
                              height: 86,
                              cacheWidth: 300,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.broken_image)),
                          Text(i == 0 ? 'Before' : 'After')
                        ]))
                      ]
                    ]),
                  SwitchListTile(
                      title: const Text('Site checklist'),
                      subtitle:
                          const Text('Unfinished items appear as pending.'),
                      value: d.checklist,
                      onChanged: (v) => setState(() => d.checklist = v)),
                  if (d.checklist) ...[
                    for (var i = 0; i < d.tasks.length; i++)
                      Row(children: [
                        Checkbox(
                            value: d.tasks[i].done,
                            onChanged: (v) => setState(() => d.tasks[i] =
                                (task: d.tasks[i].task, done: v == true))),
                        Expanded(
                            child: InkWell(
                                onTap: () => edit(i),
                                child: Text(d.tasks[i].task))),
                        IconButton(
                            tooltip: 'Edit task',
                            onPressed: () => edit(i),
                            icon: const Icon(Icons.edit_outlined, size: 18)),
                        IconButton(
                            tooltip: 'Remove task',
                            onPressed: () =>
                                setState(() => d.tasks.removeAt(i)),
                            icon: const Icon(Icons.close, size: 18)),
                      ]),
                    if (d.tasks.length < 12)
                      TextButton.icon(
                          onPressed: () => edit(),
                          icon: const Icon(Icons.add),
                          label: const Text('Add task')),
                  ],
                  SwitchListTile(
                      title: const Text('Client sign-off'),
                      subtitle: const Text(
                          'The client signs when you generate this PDF. The signature image stays in this report.'),
                      value: d.sign,
                      onChanged: (v) => setState(() => d.sign = v)),
                  if (d.sign)
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: TextFormField(
                            initialValue: d.client,
                            onChanged: (s) => d.client = s,
                            maxLength: 80,
                            decoration: const InputDecoration(
                                labelText: 'Client name'))),
                ])));
  }
}
