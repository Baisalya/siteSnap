import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'pdf_report_approval.dart';

class SavedCompanyStamp {
  const SavedCompanyStamp(
      {required this.id,
      required this.companyName,
      required this.path,
      required this.contentHash});
  final String id;
  final String companyName;
  final String path;
  final String contentHash;
}

/// Saves app-owned copies only. Original gallery images are never modified.
class CompanyStampStorage {
  CompanyStampStorage({Directory? directory}) : _directory = directory;
  static const preferenceKey = 'pdf_company_stamps_v1';
  final Directory? _directory;
  Future<void> _pending = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final operation = _pending.then((_) => action());
    _pending =
        operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  Future<Directory> _folder() async {
    final folder = _directory ??
        Directory(p.join((await getApplicationDocumentsDirectory()).path,
            'pdf_company_stamps'));
    await folder.create(recursive: true);
    return folder;
  }

  Future<List<SavedCompanyStamp>> load() => _serial(_load);

  Future<List<SavedCompanyStamp>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final folder = await _folder();
    final result = <SavedCompanyStamp>[];
    for (final value in prefs.getStringList(preferenceKey) ?? <String>[]) {
      try {
        final map = jsonDecode(value) as Map<String, dynamic>;
        final id = map['id'] as String;
        // Never accept a path from preferences or delete a user-selected file.
        if (!RegExp(r'^[a-f0-9-]{36}$').hasMatch(id)) continue;
        final file = File(p.join(folder.path, '$id.png'));
        if (!await file.exists()) continue;
        result.add(SavedCompanyStamp(
            id: id,
            companyName: map['company'] as String,
            path: file.path,
            contentHash: map['hash'] as String));
      } catch (_) {
        // A damaged entry must not hide the other saved stamps.
      }
    }
    return result;
  }

  Future<void> _write(List<SavedCompanyStamp> stamps) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setStringList(preferenceKey, [
      for (final stamp in stamps)
        jsonEncode({
          'id': stamp.id,
          'company': stamp.companyName,
          'hash': stamp.contentHash,
        }),
    ]);
    if (!saved) {
      throw const FileSystemException('Could not save the stamp library.');
    }
  }

  Future<SavedCompanyStamp> save(String companyName, Uint8List bytes) =>
      _serial(() async {
        final company = companyName.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (company.isEmpty ||
            company.runes.length > PdfReportApproval.maxNameCharacters) {
          throw const FormatException(
              'Enter a company name up to 80 characters.');
        }
        final image = await compute(prepareApprovalImage,
            ApprovalImageRequest(bytes, removeWhiteBackground: false));
        final hash = sha256.convert(image).toString();
        final stamps = await _load();
        for (final stamp in stamps) {
          if (stamp.contentHash == hash &&
              stamp.companyName.toLowerCase() == company.toLowerCase()) {
            return stamp;
          }
        }
        final id = const Uuid().v4();
        final file = File(p.join((await _folder()).path, '$id.png'));
        final stamp = SavedCompanyStamp(
            id: id, companyName: company, path: file.path, contentHash: hash);
        await file.writeAsBytes(image, flush: true);
        try {
          await _write([stamp, ...stamps]);
        } catch (_) {
          await file.delete();
          rethrow;
        }
        return stamp;
      });

  Future<Uint8List> read(String id) => _serial(() async {
        final stamps = await _load();
        final stamp = stamps.where((item) => item.id == id).firstOrNull;
        if (stamp == null) {
          throw const FileSystemException('Saved stamp is unavailable.');
        }
        final file = File(stamp.path);
        if (await file.length() > PdfReportApproval.maxImageBytes) {
          throw const FormatException('Saved stamp is too large.');
        }
        return file.readAsBytes();
      });

  Future<void> delete(String id) => _serial(() async {
        final stamps = await _load();
        final selected = stamps.where((stamp) => stamp.id == id).firstOrNull;
        if (selected == null) return;
        await _write(stamps.where((stamp) => stamp.id != id).toList());
        // selected.path was constructed from our own directory and UUID above.
        try {
          await File(selected.path).delete();
        } catch (_) {/* orphan copy only */}
      });
}
