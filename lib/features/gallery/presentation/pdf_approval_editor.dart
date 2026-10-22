import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:surveycam/core/services/company_stamp_storage.dart';
import 'package:surveycam/core/services/pdf_report_approval.dart';

import 'pdf_signature_pad.dart';

enum PdfApprovalMode { stamp, signature, both }

class PdfApprovalDraft extends ChangeNotifier {
  PdfApprovalDraft({CompanyStampStorage? storage})
      : storage = storage ?? CompanyStampStorage() {
    company.addListener(notifyListeners);
    name.addListener(notifyListeners);
    role.addListener(notifyListeners);
  }
  final CompanyStampStorage storage;
  final company = TextEditingController();
  final name = TextEditingController();
  final role = TextEditingController();
  bool enabled = false;
  bool expanded = false;
  PdfApprovalMode mode = PdfApprovalMode.stamp;
  Uint8List? stamp;
  Uint8List? signature;
  Uint8List? _stampSource;
  Uint8List? _signatureSource;
  bool cleanStamp = true;
  bool cleanSignature = true;
  bool busy = false;
  bool _disposed = false;
  List<SavedCompanyStamp> savedStamps = [];
  String? _selectedStampId;

  bool get usesStamp => mode != PdfApprovalMode.signature;
  bool get usesSignature => mode != PdfApprovalMode.stamp;
  void setEnabled(bool value) {
    enabled = value;
    notifyListeners();
  }

  void setMode(PdfApprovalMode value) {
    mode = value;
    notifyListeners();
  }

  Future<void> loadStamps() async {
    final stamps = await storage.load();
    if (_disposed) return;
    savedStamps = stamps;
    notifyListeners();
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    if (busy || _disposed) return;
    busy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  void _assignImage(
    Uint8List source,
    Uint8List image, {
    required bool isStamp,
    required bool clean,
  }) {
    if (isStamp) {
      _selectedStampId = null;
      _stampSource = Uint8List.fromList(source);
      stamp = image;
      cleanStamp = clean;
    } else {
      _signatureSource = Uint8List.fromList(source);
      signature = image;
      cleanSignature = clean;
    }
  }

  Future<void> setImage(
    Uint8List source, {
    required bool isStamp,
    bool? removeWhiteBackground,
  }) =>
      _runBusy(() async {
        final clean =
            removeWhiteBackground ?? (isStamp ? cleanStamp : cleanSignature);
        final image = await compute(prepareApprovalImage,
            ApprovalImageRequest(source, removeWhiteBackground: clean));
        if (!_disposed) {
          _assignImage(source, image, isStamp: isStamp, clean: clean);
        }
      });

  Future<void> setCleanup(bool value, {required bool isStamp}) async {
    final source = isStamp ? _stampSource : _signatureSource;
    if (source != null) {
      await setImage(source, isStamp: isStamp, removeWhiteBackground: value);
    }
  }

  void removeImage({required bool isStamp}) {
    if (isStamp) {
      _selectedStampId = null;
      stamp = null;
      _stampSource = null;
    } else {
      signature = null;
      _signatureSource = null;
    }
    notifyListeners();
  }

  Future<void> chooseStamp(SavedCompanyStamp selected) => _runBusy(() async {
        final bytes = await storage.read(selected.id);
        final image = await compute(prepareApprovalImage,
            ApprovalImageRequest(bytes, removeWhiteBackground: false));
        if (_disposed) return;
        _assignImage(bytes, image, isStamp: true, clean: false);
        _selectedStampId = selected.id;
        company.text = selected.companyName;
      });

  Future<void> saveStamp() => _runBusy(() async {
        if (stamp == null) {
          throw const FormatException('Upload a company stamp first.');
        }
        final saved = await storage.save(company.text, stamp!);
        if (_disposed) return;
        _selectedStampId = saved.id;
        await loadStamps();
      });

  Future<void> deleteStamp(String id) => _runBusy(() async {
        await storage.delete(id);
        if (_disposed) return;
        if (_selectedStampId == id) removeImage(isStamp: true);
        await loadStamps();
      });

  bool showValidation = false;

  void triggerValidation() {
    showValidation = true;
    expanded = true;
    notifyListeners();
  }

  void clearValidation() {
    showValidation = false;
    notifyListeners();
  }

  bool get isCompanyValid =>
      !enabled || !usesStamp || company.text.trim().isNotEmpty;
  bool get isStampValid => !enabled || !usesStamp || stamp != null;
  bool get isSignerValid =>
      !enabled || !usesSignature || name.text.trim().isNotEmpty;
  bool get isSignatureValid => !enabled || !usesSignature || signature != null;

  bool get isValid =>
      isCompanyValid && isStampValid && isSignerValid && isSignatureValid;

  String? get validationError {
    if (!enabled) return null;
    if (usesStamp && company.text.trim().isEmpty) {
      return 'Enter company name for authorisation stamp.';
    }
    if (usesStamp && stamp == null) {
      return 'Upload or choose a saved company stamp.';
    }
    if (usesSignature && name.text.trim().isEmpty) {
      return 'Enter authorised signatory name.';
    }
    if (usesSignature && signature == null) {
      return 'Draw or upload the signature.';
    }
    return null;
  }

  PdfReportApproval? buildApproval() {
    if (!enabled) return null;
    final err = validationError;
    if (err != null) {
      triggerValidation();
      throw FormatException(err);
    }
    return PdfReportApproval(
            companyName: company.text,
            signerName: usesSignature ? name.text : '',
            signerRole: usesSignature ? role.text : '',
            stampImage: usesStamp ? stamp : null,
            signatureImage: usesSignature ? signature : null)
        .validate();
  }

  @override
  void dispose() {
    _disposed = true;
    company.dispose();
    name.dispose();
    role.dispose();
    super.dispose();
  }
}

class PdfApprovalEditor extends StatefulWidget {
  const PdfApprovalEditor({super.key, required this.draft, this.imagePicker});
  final PdfApprovalDraft draft;
  final Future<Uint8List?> Function()? imagePicker;
  @override
  State<PdfApprovalEditor> createState() => _PdfApprovalEditorState();
}

class _PdfApprovalEditorState extends State<PdfApprovalEditor> {
  PdfApprovalDraft get draft => widget.draft;
  @override
  void initState() {
    super.initState();
    draft.loadStamps().catchError((Object _) {
      // Library errors are surfaced when opening it; editing stays available.
    });
  }

  Future<void> _action(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error is FormatException
            ? error.message
            : 'Could not update the stamp or signature. Please try again.'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _pick(bool isStamp) => _action(() async {
        Uint8List? bytes;
        if (widget.imagePicker != null) {
          bytes = await widget.imagePicker!();
        } else {
          final picked =
              await ImagePicker().pickImage(source: ImageSource.gallery);
          if (picked == null) return;
          if (await picked.length() > PdfReportApproval.maxImageBytes) {
            throw const FormatException('Choose an image smaller than 8 MB.');
          }
          bytes = await picked.readAsBytes();
        }
        if (bytes != null) {
          await draft.setImage(bytes, isStamp: isStamp);
        }
      });

  Future<void> _library() => _action(() async {
        FocusScope.of(context).unfocus();
        await draft.loadStamps();
        if (!mounted) return;
        await showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
                  title: const Text('Saved company stamps'),
                  content: SizedBox(
                      width: 400,
                      height: 320,
                      child: ListenableBuilder(
                          listenable: draft,
                          builder: (context, _) {
                            if (draft.savedStamps.isEmpty) {
                              return const Center(
                                  child: Text(
                                      'No saved stamps yet. Upload one and save it with a company name.'));
                            }
                            return ListView.builder(
                                itemCount: draft.savedStamps.length,
                                itemBuilder: (context, index) {
                                  final stamp = draft.savedStamps[index];
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Container(
                                        width: 42,
                                        height: 42,
                                        color: Colors.white,
                                        child: Image.file(File(stamp.path),
                                            fit: BoxFit.contain,
                                            cacheWidth: 100,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                                    Icons.broken_image))),
                                    title: Text(stamp.companyName,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis),
                                    onTap: draft.busy
                                        ? null
                                        : () => _action(() async {
                                              await draft.chooseStamp(stamp);
                                              if (context.mounted) {
                                                Navigator.pop(context);
                                              }
                                            }),
                                    trailing: IconButton(
                                        tooltip: 'Delete saved stamp',
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: draft.busy
                                            ? null
                                            : () async {
                                                final confirmed =
                                                    await showDialog<bool>(
                                                        context: context,
                                                        builder: (context) =>
                                                            AlertDialog(
                                                              title: const Text(
                                                                  'Delete saved stamp?'),
                                                              content: const Text(
                                                                  'This removes the saved copy. Existing PDFs and the original gallery image stay unchanged.'),
                                                              actions: [
                                                                TextButton(
                                                                    onPressed: () =>
                                                                        Navigator.pop(
                                                                            context,
                                                                            false),
                                                                    child: const Text(
                                                                        'Cancel')),
                                                                TextButton(
                                                                    onPressed: () =>
                                                                        Navigator.pop(
                                                                            context,
                                                                            true),
                                                                    child: const Text(
                                                                        'Delete')),
                                                              ],
                                                            ));
                                                if (confirmed == true &&
                                                    mounted) {
                                                  await _action(() => draft
                                                      .deleteStamp(stamp.id));
                                                }
                                              }),
                                  );
                                });
                          })),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'))
                  ],
                ));
      });

  Widget _field(
    TextEditingController controller,
    String label,
    int maxLength, {
    required bool isRequired,
  }) {
    final hasError =
        draft.showValidation && isRequired && controller.text.trim().isEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        controller: controller,
        maxLength: maxLength,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: isRequired ? '$label *' : label,
          labelStyle: TextStyle(
            color: hasError ? Colors.redAccent : Colors.white70,
            fontWeight: hasError ? FontWeight.bold : FontWeight.normal,
          ),
          errorText: hasError ? '$label is required' : null,
          errorStyle: const TextStyle(
            color: Colors.redAccent,
            fontWeight: FontWeight.w600,
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(
              color: hasError ? Colors.redAccent : Colors.amberAccent,
              width: 1.5,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(
              color: hasError ? Colors.redAccent : Colors.white24,
              width: hasError ? 1.5 : 1.0,
            ),
          ),
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Widget _mark({required bool isStamp}) {
    final bytes = isStamp ? draft.stamp : draft.signature;
    final isRequired = isStamp ? draft.usesStamp : draft.usesSignature;
    final hasError = draft.showValidation && isRequired && bytes == null;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                isStamp ? 'Company stamp' : 'Signature',
                style: TextStyle(
                  color: hasError ? Colors.redAccent : Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (isRequired)
              const Text(
                ' *',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: Colors.redAccent, size: 16),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  isStamp
                      ? 'Upload or choose a saved company stamp'
                      : 'Draw or upload a signature image',
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (bytes != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            height: 110,
            color: Colors.white,
            padding: const EdgeInsets.all(8),
            child: Image.memory(bytes, fit: BoxFit.contain),
          ),
        ],
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          TextButton.icon(
            onPressed: draft.busy ? null : () => _pick(isStamp),
            icon: Icon(Icons.upload_outlined,
                size: 18, color: hasError ? Colors.redAccent : null),
            label: Text(
              isStamp ? 'Upload stamp' : 'Upload signature',
              style: TextStyle(color: hasError ? Colors.redAccent : null),
            ),
          ),
          if (!isStamp)
            TextButton.icon(
              onPressed: draft.busy
                  ? null
                  : () => _action(() async {
                        final bytes = await showPdfSignaturePad(context);
                        if (bytes != null) {
                          await draft.setImage(bytes, isStamp: false);
                        }
                      }),
              icon: Icon(Icons.draw_outlined,
                  size: 18, color: hasError ? Colors.redAccent : null),
              label: Text(
                'Draw signature',
                style: TextStyle(color: hasError ? Colors.redAccent : null),
              ),
            ),
          if (bytes != null)
            TextButton(
              onPressed:
                  draft.busy ? null : () => draft.removeImage(isStamp: isStamp),
              child: Text(isStamp ? 'Remove stamp' : 'Remove signature'),
            ),
        ]),
        if (bytes != null)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Remove white background',
                style: TextStyle(color: Colors.white70, fontSize: 12)),
            value: isStamp ? draft.cleanStamp : draft.cleanSignature,
            onChanged: draft.busy
                ? null
                : (value) =>
                    _action(() => draft.setCleanup(value, isStamp: isStamp)),
          ),
      ],
    );

    if (hasError) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.red.withValues(alpha: 0.12),
            border: Border.all(color: Colors.redAccent, width: 1.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: content,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: draft,
      builder: (context, _) => Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: draft.expanded,
              onExpansionChanged: (value) => draft.expanded = value,
              maintainState: true,
              tilePadding: EdgeInsets.zero,
              iconColor: Colors.white54,
              collapsedIconColor: Colors.white54,
              title: const Text('Company stamp & signature',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              subtitle: Row(
                children: [
                  Expanded(
                    child: Text(
                      draft.enabled
                          ? 'Authorisation at the end of this PDF'
                          : 'Optional',
                      style: TextStyle(
                          color: draft.showValidation && !draft.isValid
                              ? Colors.redAccent
                              : Colors.white54,
                          fontSize: 12),
                    ),
                  ),
                  if (draft.showValidation && !draft.isValid)
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Icon(Icons.error_outline_rounded,
                          color: Colors.redAccent, size: 16),
                    ),
                ],
              ),
              children: [
                SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Include authorisation',
                        style: TextStyle(color: Colors.white)),
                    value: draft.enabled,
                    onChanged: draft.busy ? null : draft.setEnabled),
                if (draft.enabled) ...[
                  Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(spacing: 6, runSpacing: 4, children: [
                        for (final mode in PdfApprovalMode.values)
                          ChoiceChip(
                              labelStyle: const TextStyle(color: Colors.white),
                              backgroundColor: const Color(0xFF252525),
                              selectedColor:
                                  Colors.amberAccent.withValues(alpha: .2),
                              checkmarkColor: Colors.amberAccent,
                              label: Text(switch (mode) {
                                PdfApprovalMode.stamp => 'Stamp only',
                                PdfApprovalMode.signature => 'Signature only',
                                PdfApprovalMode.both => 'Both',
                              }),
                              selected: draft.mode == mode,
                              onSelected: draft.busy
                                  ? null
                                  : (_) => draft.setMode(mode)),
                      ])),
                  _field(
                      draft.company,
                      draft.usesStamp
                          ? 'Company name'
                          : 'Company name (optional)',
                      PdfReportApproval.maxNameCharacters,
                      isRequired: draft.usesStamp),
                  if (draft.usesStamp) ...[
                    OutlinedButton.icon(
                        onPressed: draft.busy ? null : _library,
                        icon: const Icon(Icons.history, size: 18),
                        label:
                            Text('Saved stamps (${draft.savedStamps.length})')),
                    _mark(isStamp: true),
                    if (draft.stamp != null)
                      TextButton.icon(
                          onPressed: draft.busy
                              ? null
                              : () => _action(draft.saveStamp),
                          icon:
                              const Icon(Icons.bookmark_add_outlined, size: 18),
                          label: const Text('Save stamp for reuse')),
                  ],
                  if (draft.usesSignature) ...[
                    _field(draft.name, 'Authorised signatory',
                        PdfReportApproval.maxNameCharacters,
                        isRequired: true),
                    _field(draft.role, 'Designation (optional)',
                        PdfReportApproval.maxRoleCharacters,
                        isRequired: false),
                    _mark(isStamp: false),
                  ],
                  if (draft.busy) const LinearProgressIndicator(),
                  if ((draft.usesStamp && draft.stamp != null) ||
                      (draft.usesSignature && draft.signature != null))
                    _approvalPreview(),
                  const SizedBox(height: 8),
                  const Text(
                      'Stamps are saved on this device when you generate the report. '
                      'Signatures are used for this report only. These are visible images, '
                      'not certificate-based digital signatures.',
                      style: TextStyle(
                          color: Colors.white54, fontSize: 11, height: 1.4)),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ));

  Widget _approvalPreview() {
    Widget mark(bool stamp) {
      final bytes = stamp ? draft.stamp : draft.signature;
      if (bytes == null) return const SizedBox();
      return Column(children: [
        SizedBox(height: 72, child: Image.memory(bytes, fit: BoxFit.contain)),
        const SizedBox(height: 6),
        Text(stamp ? draft.company.text : draft.name.text,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Colors.black87,
                fontSize: 11,
                fontWeight: FontWeight.w600)),
        if (!stamp && draft.role.text.isNotEmpty)
          Text(draft.role.text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54, fontSize: 10)),
        Text(stamp ? 'Company stamp' : 'Authorised signatory',
            style: const TextStyle(color: Colors.black54, fontSize: 10)),
      ]);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Authorisation preview',
                style: TextStyle(
                    color: Colors.black87,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
            const Divider(),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: draft.usesStamp ? mark(true) : const SizedBox()),
              const SizedBox(width: 12),
              Expanded(
                  child: draft.usesSignature ? mark(false) : const SizedBox()),
            ]),
          ])),
    );
  }
}
