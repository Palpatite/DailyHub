import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/packing/data/packing_list.dart';
import 'package:uuid/uuid.dart';

class PackingListsController extends ChangeNotifier {
  PackingListsController({
    List<PackingList>? initialLists,
    bool persist = true,
  }) : _persist = persist {
    if (initialLists != null) {
      _lists = List<PackingList>.of(initialLists);
    } else if (_persist) {
      reload(notify: false);
    }
  }

  static const _uuid = Uuid();
  final bool _persist;
  List<PackingList> _lists = [];
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  List<PackingList> get lists {
    final active = _lists.where((l) => !l.isDeleted).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return active;
  }

  PackingList? byId(String id) {
    for (final l in _lists) {
      if (l.id == id && !l.isDeleted) return l;
    }
    return null;
  }

  Future<PackingList> createList(
    String title, {
    List<PackingItem> items = const [],
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('Packing list title cannot be empty');
    }
    final list = PackingList(
      id: _uuid.v4(),
      title: cleanTitle,
      items: List<PackingItem>.of(items),
      updatedAt: DateTime.now(),
    );
    _lists.add(list);
    if (_persist) {
      await LocalStore.writePackingList(list);
    }
    _safeNotify();
    return list;
  }

  Future<void> renameList(String listId, String title) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return;
    final idx = _lists.indexWhere((l) => l.id == listId && !l.isDeleted);
    if (idx < 0) return;
    final updated = _lists[idx].copyWith(
      title: cleanTitle,
      updatedAt: DateTime.now(),
    );
    _lists[idx] = updated;
    if (_persist) {
      await LocalStore.writePackingList(updated);
    }
    _safeNotify();
  }

  Future<PackingList?> duplicateList(String listId, {String? newTitle}) async {
    final src = byId(listId);
    if (src == null) return null;
    final title = (newTitle ?? '${src.title} 副本').trim();
    final clonedItems = [
      for (final item in src.items)
        PackingItem(
          id: _uuid.v4(),
          name: item.name,
          group: item.group,
          quantity: item.quantity,
          packed: false,
          note: item.note,
        ),
    ];
    return createList(title.isEmpty ? src.title : title, items: clonedItems);
  }

  Future<void> resetChecks(String listId) async {
    final idx = _lists.indexWhere((l) => l.id == listId && !l.isDeleted);
    if (idx < 0) return;
    final current = _lists[idx];
    final updated = current.copyWith(
      items: [for (final i in current.items) i.copyWith(packed: false)],
      updatedAt: DateTime.now(),
    );
    _lists[idx] = updated;
    if (_persist) {
      await LocalStore.writePackingList(updated);
    }
    _safeNotify();
  }

  Future<void> deleteList(String listId) async {
    final idx = _lists.indexWhere((l) => l.id == listId && !l.isDeleted);
    if (idx < 0) return;
    final now = DateTime.now();
    final tombstone = _lists[idx].copyWith(deletedAt: now, updatedAt: now);
    _lists[idx] = tombstone;
    if (_persist) {
      await LocalStore.writePackingList(tombstone);
    }
    _safeNotify();
  }

  Future<PackingItem?> addItem(
    String listId, {
    required String name,
    String group = '',
    int quantity = 1,
    String note = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return null;
    final idx = _lists.indexWhere((l) => l.id == listId && !l.isDeleted);
    if (idx < 0) return null;
    final item = PackingItem(
      id: _uuid.v4(),
      name: cleanName,
      group: group.trim(),
      quantity: quantity.clamp(1, 999),
      packed: false,
      note: note.trim(),
    );
    final current = _lists[idx];
    final updated = current.copyWith(
      items: [...current.items, item],
      updatedAt: DateTime.now(),
    );
    _lists[idx] = updated;
    if (_persist) {
      await LocalStore.writePackingList(updated);
    }
    _safeNotify();
    return item;
  }

  Future<void> updateItem(String listId, PackingItem item) async {
    final cleanName = item.name.trim();
    if (cleanName.isEmpty) return;
    final idx = _lists.indexWhere((l) => l.id == listId && !l.isDeleted);
    if (idx < 0) return;
    final current = _lists[idx];
    final nextItems = [
      for (final existing in current.items)
        if (existing.id == item.id)
          item.copyWith(
            name: cleanName,
            group: item.group.trim(),
            quantity: item.quantity.clamp(1, 999),
            note: item.note.trim(),
          )
        else
          existing,
    ];
    final updated = current.copyWith(
      items: nextItems,
      updatedAt: DateTime.now(),
    );
    _lists[idx] = updated;
    if (_persist) {
      await LocalStore.writePackingList(updated);
    }
    _safeNotify();
  }

  Future<void> toggleItem(String listId, String itemId) async {
    final idx = _lists.indexWhere((l) => l.id == listId && !l.isDeleted);
    if (idx < 0) return;
    final current = _lists[idx];
    final nextItems = [
      for (final i in current.items)
        if (i.id == itemId) i.copyWith(packed: !i.packed) else i,
    ];
    final updated = current.copyWith(
      items: nextItems,
      updatedAt: DateTime.now(),
    );
    _lists[idx] = updated;
    if (_persist) {
      await LocalStore.writePackingList(updated);
    }
    _safeNotify();
  }

  Future<void> removeItem(String listId, String itemId) async {
    final idx = _lists.indexWhere((l) => l.id == listId && !l.isDeleted);
    if (idx < 0) return;
    final current = _lists[idx];
    final updated = current.copyWith(
      items: current.items.where((i) => i.id != itemId).toList(),
      updatedAt: DateTime.now(),
    );
    _lists[idx] = updated;
    if (_persist) {
      await LocalStore.writePackingList(updated);
    }
    _safeNotify();
  }

  void reload({bool notify = true}) {
    if (!_persist) return;
    _lists = LocalStore.readPackingLists();
    if (notify) _safeNotify();
  }
}
