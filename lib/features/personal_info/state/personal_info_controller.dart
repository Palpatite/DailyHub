import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/personal_info/data/personal_info_entry.dart';
import 'package:uuid/uuid.dart';

class PersonalInfoController extends ChangeNotifier {
  PersonalInfoController({
    List<PersonalInfoEntry>? initialEntries,
    bool persist = true,
  }) : _persist = persist {
    if (initialEntries != null) {
      _entries = List<PersonalInfoEntry>.of(initialEntries);
      _sort();
    } else if (_persist) {
      reload(notify: false);
    }
  }

  static const _uuid = Uuid();
  final bool _persist;
  List<PersonalInfoEntry> _entries = [];

  List<PersonalInfoEntry> get entries =>
      _entries.where((e) => !e.isDeleted).toList(growable: false);

  List<PersonalInfoEntry> entriesByGroup(PersonalInfoGroup group) =>
      entries.where((e) => e.group == group).toList(growable: false);

  Future<PersonalInfoEntry> addEntry({
    required PersonalInfoGroup group,
    required String title,
    String subTag = '',
    String recipient = '',
    String phone = '',
    String detail = '',
    List<InfoSpecField> specs = const [],
    String note = '',
    bool sensitive = false,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw ArgumentError('Title cannot be empty');
    }
    final cleanSpecs = [
      for (final s in specs)
        if (s.label.trim().isNotEmpty || s.value.trim().isNotEmpty)
          InfoSpecField(label: s.label.trim(), value: s.value.trim()),
    ];
    final entry = PersonalInfoEntry(
      id: _uuid.v4(),
      group: group,
      title: trimmedTitle,
      subTag: subTag.trim(),
      recipient: recipient.trim(),
      phone: phone.trim(),
      detail: detail.trim(),
      specs: cleanSpecs,
      note: note.trim(),
      sensitive: sensitive,
      updatedAt: DateTime.now(),
    );
    _entries.add(entry);
    _sort();
    if (_persist) await LocalStore.writePersonalInfo(entry);
    notifyListeners();
    return entry;
  }

  Future<void> updateEntry(PersonalInfoEntry updated) async {
    final idx = _entries.indexWhere((e) => e.id == updated.id);
    if (idx < 0) return;
    final cleanSpecs = [
      for (final s in updated.specs)
        if (s.label.trim().isNotEmpty || s.value.trim().isNotEmpty)
          InfoSpecField(label: s.label.trim(), value: s.value.trim()),
    ];
    final stamped = updated.copyWith(
      title: updated.title.trim(),
      subTag: updated.subTag.trim(),
      recipient: updated.recipient.trim(),
      phone: updated.phone.trim(),
      detail: updated.detail.trim(),
      specs: cleanSpecs,
      note: updated.note.trim(),
      updatedAt: DateTime.now(),
    );
    _entries[idx] = stamped;
    _sort();
    if (_persist) await LocalStore.writePersonalInfo(stamped);
    notifyListeners();
  }

  Future<void> deleteEntry(String id) async {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final now = DateTime.now();
    final tombstone = _entries[idx].copyWith(deletedAt: now, updatedAt: now);
    _entries[idx] = tombstone;
    if (_persist) await LocalStore.writePersonalInfo(tombstone);
    notifyListeners();
  }

  void reload({bool notify = true}) {
    if (!_persist) return;
    _entries = LocalStore.readPersonalInfos();
    _sort();
    if (notify) notifyListeners();
  }

  void _sort() {
    _entries.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }
}
