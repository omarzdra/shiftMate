import 'dart:convert';

import 'package:hive_ce/hive.dart';

import '../models/domain.dart';

abstract class LocalCache {
  Workspace? read(String userId);
  Json pending(String userId);
  Future<void> savePending(String userId, Json edits);
  Json? draft(String userId);
  Future<void> saveDraft(String userId, Json? value);
  Future<void> write(String userId, Workspace data);
  Future<void> clearSnapshot(String userId);
  Future<void> clear(String userId);
  bool get compact;
  Future<void> setCompact(bool value);
}

class HiveCache implements LocalCache {
  HiveCache(this.box);
  final Box<String> box;
  @override
  Workspace? read(String userId) {
    final raw = box.get('workspace:$userId');
    if (raw == null) return null;
    return Workspace.fromJson(jsonDecode(raw));
  }

  @override
  Future<void> write(String userId, Workspace data) =>
      box.put('workspace:$userId', jsonEncode(data.toJson()));
  @override
  Future<void> clearSnapshot(String userId) => box.delete('workspace:$userId');
  @override
  Future<void> clear(String userId) =>
      box.deleteAll(['workspace:$userId', 'draft:$userId', 'pending:$userId']);
  @override
  Json pending(String userId) =>
      jsonDecode(box.get('pending:$userId') ?? '{}') as Json;
  @override
  Future<void> savePending(String userId, Json edits) =>
      box.put('pending:$userId', jsonEncode(edits));
  @override
  Json? draft(String userId) {
    final raw = box.get('draft:$userId');
    return raw == null ? null : jsonDecode(raw) as Json;
  }

  @override
  Future<void> saveDraft(String userId, Json? value) => value == null
      ? box.delete('draft:$userId')
      : box.put('draft:$userId', jsonEncode(value));
  @override
  bool get compact => box.get('compact') == 'true';
  @override
  Future<void> setCompact(bool value) => box.put('compact', '$value');
}
