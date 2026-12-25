import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/core/models/syncable.dart';
import 'package:daily_hub/features/items/data/tracked_item.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ItemsController extends ChangeNotifier {
  ItemsController({Future<void> Function(TrackedItem item)? onItemChanged})
      : _onItemChanged = onItemChanged {
    _load();
  }

  final _uuid = const Uuid();
  final Future<void> Function(TrackedItem item)? _onItemChanged;
  List<TrackedItem> _all = [];

  void _load() {
    _all = LocalStore.readBoxMaps(LocalStore.itemsBox)
        .map(TrackedItem.fromMap)
        .toList();
  }

  void reload() {
    _load();
    notifyListeners();
  }

  List<TrackedItem> get activeItems {
    final list = _all.where((i) => !i.isDeleted && !i.archived).toList()
      ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
    return list;
  }

  List<TrackedItem> byCategory(ItemCategory? category) {
    if (category == null) return activeItems;
    return activeItems.where((i) => i.category == category).toList();
  }

  List<TrackedItem> urgentItems({DateTime? today}) {
    return activeItems
        .where((i) => i.status(today: today) != ExpiryStatus.safe)
        .toList();
  }

  Future<TrackedItem> add({
    required String name,
    required ItemCategory category,
    DateTime? startDate,
    required DateTime expiryDate,
    int remindDaysBefore = 30,
    String? note,
  }) async {
    final ts = nowUtcMs();
    final item = TrackedItem(
      id: _uuid.v4(),
      name: name.trim(),
      category: category,
      startDate: startDate,
      expiryDate: expiryDate,
      remindDaysBefore: remindDaysBefore,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
      updatedAt: ts,
    );
    _all.add(item);
    notifyListeners();
    await LocalStore.putBoxMap(LocalStore.itemsBox, item.id, item.toMap());
    await _onItemChanged?.call(item);
    return item;
  }

  Future<void> update(TrackedItem item) async {
    final index = _all.indexWhere((i) => i.id == item.id);
    if (index == -1) return;
    final updated = item.copyWith(updatedAt: nowUtcMs());
    _all[index] = updated;
    notifyListeners();
    await LocalStore.putBoxMap(LocalStore.itemsBox, updated.id, updated.toMap());
    await _onItemChanged?.call(updated);
  }

  Future<void> archive(String id) async {
    final index = _all.indexWhere((i) => i.id == id);
    if (index == -1) return;
    final archived = _all[index].copyWith(archived: true, updatedAt: nowUtcMs());
    _all[index] = archived;
    notifyListeners();
    await LocalStore.putBoxMap(
      LocalStore.itemsBox,
      archived.id,
      archived.toMap(),
    );
    await _onItemChanged?.call(archived);
  }

  Future<void> softDelete(String id) async {
    final index = _all.indexWhere((i) => i.id == id);
    if (index == -1) return;
    final ts = nowUtcMs();
    final tombstone = _all[index].copyWith(updatedAt: ts, deletedAt: ts);
    _all[index] = tombstone;
    notifyListeners();
    await LocalStore.putBoxMap(
      LocalStore.itemsBox,
      tombstone.id,
      tombstone.toMap(),
    );
    await _onItemChanged?.call(tombstone);
  }
}
