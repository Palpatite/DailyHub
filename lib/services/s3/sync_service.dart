import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/core/utils/app_dirs.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/focus/data/focus_session.dart';
import 'package:streak/features/habits/data/category.dart';
import 'package:streak/features/habits/data/habit.dart';
import 'package:streak/features/items/data/item_group_category.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/packing/data/packing_list.dart';
import 'package:streak/features/personal_info/data/personal_info_entry.dart';
import 'package:streak/services/s3/s3_client.dart';
import 'package:streak/services/s3/s3_config.dart';
import 'package:streak/services/s3/sync_merger.dart';

class SyncReport {
  const SyncReport({
    required this.pulled,
    required this.pushed,
    this.photosUploaded = 0,
    this.photosDownloaded = 0,
  });

  final int pulled;
  final int pushed;
  final int photosUploaded;
  final int photosDownloaded;
}

class SyncService {
  SyncService({
    S3ObjectStore Function(S3Config config)? storeFactory,
    Future<Directory> Function()? dataDirProvider,
  })  : _storeFactory = storeFactory ?? ((c) => S3Client(c)),
        _dataDirProvider = dataDirProvider ?? appDataDir;

  static const _stateKey = 'state.json';
  static final _sha256Hex = RegExp(r'^[a-fA-F0-9]{64}$');

  final S3ObjectStore Function(S3Config config) _storeFactory;
  final Future<Directory> Function() _dataDirProvider;

  Future<bool> testConnection(S3Config config) async {
    final store = _storeFactory(config);
    try {
      return await store.testConnection();
    } finally {
      store.close();
    }
  }

  Future<SyncReport> sync(S3Config config) async {
    final store = _storeFactory(config);
    try {
      try {
        return await _syncOnce(store);
      } on S3PreconditionFailedException {
        // Remote state changed concurrently between GET and PUT; re-fetch, re-merge, retry once.
        return await _syncOnce(store);
      }
    } finally {
      store.close();
    }
  }

  Future<SyncReport> _syncOnce(S3ObjectStore store) async {
    final dataDir = await _dataDirProvider();
    final mealsDir = Directory('${dataDir.path}/meals');
    final itemsDir = Directory('${dataDir.path}/items');

    // 1. Download remote state + ETag (if any)
    final remoteObj = await store.getObject(_stateKey);
    final remoteEtag = remoteObj?.etag;
    Map<String, dynamic> remote = const {};
    if (remoteObj != null && remoteObj.bytes.isNotEmpty) {
      final decoded = jsonDecode(
        const Utf8Decoder(allowMalformed: true).convert(remoteObj.bytes),
      );
      if (decoded is Map) {
        remote = Map<String, dynamic>.from(decoded);
      }
    }

    // 2. Parse remote collections & timestamp maps safely
    List<T> parseList<T>(
      Object? raw,
      T Function(Map<String, dynamic>) builder,
    ) {
      if (raw is! List) return <T>[];
      final out = <T>[];
      for (final item in raw) {
        if (item is! Map) continue;
        try {
          out.add(builder(Map<String, dynamic>.from(item)));
        } catch (_) {}
      }
      return out;
    }

    Map<String, int> parseStamps(Object? raw) => {
          if (raw is Map)
            for (final e in raw.entries)
              if (e.value is num) '${e.key}': (e.value as num).toInt(),
        };

    final remoteHabits = parseList(remote['habits'], Habit.fromMap);
    final remoteCategories = parseList(remote['categories'], Category.fromMap);
    final remoteFocus = parseList(remote['focus'], FocusSession.fromMap);
    final remoteWeights = parseList(remote['weights'], WeightEntry.fromMap);
    final remoteBodyFats = parseList(remote['bodyFats'], BodyFatEntry.fromMap);
    final remoteMeals = parseList(remote['meals'], MealEntry.fromMap)
        .map((m) => m.copyWith(photoPath: ''))
        .toList();
    final remoteItems = parseList(remote['items'], TrackedItem.fromMap)
        .map((i) => i.copyWith(photoPath: ''))
        .toList();
    final remoteItemCategories =
        parseList(remote['itemCategories'], ItemGroupCategory.fromMap);
    final remotePersonalInfo =
        parseList(remote['personalInfo'], PersonalInfoEntry.fromMap);
    final remotePackingLists =
        parseList(remote['packingLists'], PackingList.fromMap);
    final remoteDeleted = parseStamps(remote['deleted']);
    final remoteChanges = parseStamps(remote['changes']);
    final remoteDays = parseStamps(remote['days']);

    // 3. Read local collections & ensure local meal photos have SHA-256 hashes
    final localHabits = LocalStore.readHabits().values.toList();
    final localCategories = LocalStore.readCategories();
    final localFocus = LocalStore.readFocusSessions();
    final localWeights = LocalStore.readWeights();
    final localBodyFats = LocalStore.readBodyFats();
    final localMeals = await _ensureLocalMealHashes(LocalStore.readMeals());
    final localItems = await _ensureLocalItemHashes(LocalStore.readItems());
    final localItemCategories = LocalStore.readItemCategories();
    final localPersonalInfo = LocalStore.readPersonalInfos();
    final localPackingLists = LocalStore.readPackingLists();

    // 4. Merge all collections with change/day/tombstone stamps
    final mergedHabits = SyncMerger.mergeHabits(
      localHabits,
      remoteHabits,
      localChanges: LocalStore.changes,
      remoteChanges: remoteChanges,
      localDays: LocalStore.days,
      remoteDays: remoteDays,
      localDeleted: LocalStore.deleted,
      remoteDeleted: remoteDeleted,
    );
    final mergedCategories = SyncMerger.mergeCategories(
      localCategories,
      remoteCategories,
      localChanges: LocalStore.changes,
      remoteChanges: remoteChanges,
      localDeleted: LocalStore.deleted,
      remoteDeleted: remoteDeleted,
    );
    final mergedFocus = SyncMerger.mergeFocus(
      localFocus,
      remoteFocus,
      localDeleted: LocalStore.deleted,
      remoteDeleted: remoteDeleted,
    );
    final mergedWeights = SyncMerger.mergeById<WeightEntry>(
      localWeights,
      remoteWeights,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    );
    final mergedBodyFats = SyncMerger.mergeById<BodyFatEntry>(
      localBodyFats,
      remoteBodyFats,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    );
    var mergedMeals = SyncMerger.mergeById<MealEntry>(
      localMeals,
      remoteMeals,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    );
    var mergedItems = SyncMerger.mergeById<TrackedItem>(
      localItems,
      remoteItems,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    );
    final mergedItemCategories = SyncMerger.mergeById<ItemGroupCategory>(
      localItemCategories,
      remoteItemCategories,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    );
    final mergedPersonalInfo = SyncMerger.mergeById<PersonalInfoEntry>(
      localPersonalInfo,
      remotePersonalInfo,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    );
    final mergedPackingLists = SyncMerger.mergeById<PackingList>(
      localPackingLists,
      remotePackingLists,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    );

    // 5. Sync meal photos (content-addressed SHA-256 deduplication with hash validation)
    var photosUploaded = 0;
    var photosDownloaded = 0;
    final hydratedMeals = <MealEntry>[];
    final localMealById = {for (final m in localMeals) m.id: m};

    for (final meal in mergedMeals) {
      final hash = meal.photoHash.trim().toLowerCase();
      if (meal.isDeleted || !_sha256Hex.hasMatch(hash)) {
        hydratedMeals.add(meal);
        continue;
      }
      final remotePhotoKey = 'media/meals/$hash.jpg';

      // Only reuse local path if it belongs to the SAME content hash!
      var localPath = '';
      if (meal.photoPath.isNotEmpty && File(meal.photoPath).existsSync()) {
        final existing = localMealById[meal.id];
        if (existing == null || existing.photoHash.toLowerCase() == hash) {
          localPath = meal.photoPath;
        }
      }
      if (localPath.isEmpty) {
        final existingLocal = localMealById[meal.id];
        if (existingLocal != null &&
            existingLocal.photoHash.toLowerCase() == hash &&
            existingLocal.photoPath.isNotEmpty &&
            File(existingLocal.photoPath).existsSync()) {
          localPath = existingLocal.photoPath;
        }
      }
      final canonicalLocalPath =
          '${mealsDir.path}/meal_${hash.substring(0, 16)}.jpg';
      if (localPath.isEmpty && File(canonicalLocalPath).existsSync()) {
        final diskHash =
            sha256.convert(await File(canonicalLocalPath).readAsBytes()).toString();
        if (diskHash == hash) {
          localPath = canonicalLocalPath;
        }
      }

      if (localPath.isNotEmpty && File(localPath).existsSync()) {
        final existsRemote = await store.headObject(remotePhotoKey);
        if (!existsRemote) {
          final bytes = await File(localPath).readAsBytes();
          final verifiedHash = sha256.convert(bytes).toString();
          if (verifiedHash == hash) {
            await store.putObjectBytes(
              remotePhotoKey,
              bytes,
              contentType: 'image/jpeg',
            );
            photosUploaded++;
          }
        }
        hydratedMeals.add(meal.copyWith(photoPath: localPath, photoHash: hash));
      } else {
        final bytes = await store.getObjectBytes(remotePhotoKey);
        if (bytes != null &&
            bytes.isNotEmpty &&
            sha256.convert(bytes).toString() == hash) {
          if (!mealsDir.existsSync()) mealsDir.createSync(recursive: true);
          await File(canonicalLocalPath).writeAsBytes(bytes, flush: true);
          photosDownloaded++;
          hydratedMeals.add(
            meal.copyWith(photoPath: canonicalLocalPath, photoHash: hash),
          );
        } else {
          hydratedMeals.add(meal.copyWith(photoPath: '', photoHash: hash));
        }
      }
    }
    mergedMeals = hydratedMeals;

    // 5b. Sync item photos (content-addressed SHA-256 deduplication)
    final hydratedItems = <TrackedItem>[];
    final localItemById = {for (final i in localItems) i.id: i};
    for (final item in mergedItems) {
      final hash = item.photoHash.trim().toLowerCase();
      if (item.isDeleted || !_sha256Hex.hasMatch(hash)) {
        final existingLocal = localItemById[item.id];
        final safePath = existingLocal != null &&
                existingLocal.photoPath.isNotEmpty &&
                File(existingLocal.photoPath).existsSync() &&
                !item.isDeleted
            ? existingLocal.photoPath
            : '';
        hydratedItems.add(item.copyWith(photoPath: safePath));
        continue;
      }
      final remotePhotoKey = 'media/items/$hash.jpg';

      var localPath = '';
      final existingLocal = localItemById[item.id];
      if (existingLocal != null &&
          existingLocal.photoHash.toLowerCase() == hash &&
          existingLocal.photoPath.isNotEmpty &&
          File(existingLocal.photoPath).existsSync()) {
        localPath = existingLocal.photoPath;
      }
      final canonicalLocalPath =
          '${itemsDir.path}/item_${hash.substring(0, 16)}.jpg';
      if (localPath.isEmpty && File(canonicalLocalPath).existsSync()) {
        final diskHash =
            sha256.convert(await File(canonicalLocalPath).readAsBytes()).toString();
        if (diskHash == hash) {
          localPath = canonicalLocalPath;
        }
      }

      if (localPath.isNotEmpty && File(localPath).existsSync()) {
        final existsRemote = await store.headObject(remotePhotoKey);
        if (!existsRemote) {
          final bytes = await File(localPath).readAsBytes();
          final verifiedHash = sha256.convert(bytes).toString();
          if (verifiedHash == hash) {
            await store.putObjectBytes(
              remotePhotoKey,
              bytes,
              contentType: 'image/jpeg',
            );
            photosUploaded++;
          }
        }
        hydratedItems.add(item.copyWith(photoPath: localPath, photoHash: hash));
      } else {
        final bytes = await store.getObjectBytes(remotePhotoKey);
        if (bytes != null &&
            bytes.isNotEmpty &&
            sha256.convert(bytes).toString() == hash) {
          if (!itemsDir.existsSync()) itemsDir.createSync(recursive: true);
          await File(canonicalLocalPath).writeAsBytes(bytes, flush: true);
          photosDownloaded++;
          hydratedItems.add(
            item.copyWith(photoPath: canonicalLocalPath, photoHash: hash),
          );
        } else {
          hydratedItems.add(item.copyWith(photoPath: '', photoHash: hash));
        }
      }
    }
    mergedItems = hydratedItems;

    // 6. Merge dailyCalorieGoal by updatedAt timestamp (so edits & clears propagate)
    final remoteCalGoal = (remote['dailyCalorieGoal'] as num?)?.toInt();
    final remoteCalTs = (remote['dailyCalorieGoalUpdatedAt'] as num?)?.toInt() ?? 0;
    final localCalGoal =
        LocalStore.setting(MealsController.dailyCalorieGoalKey, 0);
    final localCalTs =
        LocalStore.setting(MealsController.dailyCalorieGoalUpdatedAtKey, 0);

    int mergedCalGoal;
    int mergedCalTs;
    if (remoteCalGoal != null && remoteCalTs > localCalTs) {
      mergedCalGoal = remoteCalGoal;
      mergedCalTs = remoteCalTs;
    } else if (localCalTs > remoteCalTs) {
      mergedCalGoal = localCalGoal;
      mergedCalTs = localCalTs;
    } else {
      mergedCalGoal = localCalGoal > 0
          ? localCalGoal
          : (remoteCalGoal != null && remoteCalGoal > 0 ? remoteCalGoal : 0);
      mergedCalTs = localCalTs > remoteCalTs ? localCalTs : remoteCalTs;
    }

    // 7. Apply merged data locally QUIETLY (no LocalStore.onChanged loop!)
    final mergedDeleted = SyncMerger.mergeStamps(LocalStore.deleted, remoteDeleted);
    final mergedChanges = SyncMerger.mergeStamps(LocalStore.changes, remoteChanges);
    final mergedDays = SyncMerger.mergeStamps(LocalStore.days, remoteDays);

    final mergedHabitIds = {for (final h in mergedHabits) h.id};
    final mergedCatIds = {for (final c in mergedCategories) c.id};
    final mergedFocusIds = {for (final f in mergedFocus) f.id};

    await LocalStore.quietly(() async {
      for (final local in localHabits) {
        if (!mergedHabitIds.contains(local.id) &&
            mergedDeleted.containsKey(local.id)) {
          await LocalStore.removeHabit(local.id);
        }
      }
      for (final local in localCategories) {
        if (!mergedCatIds.contains(local.id) &&
            mergedDeleted.containsKey(local.id)) {
          await LocalStore.removeCategory(local.id);
        }
      }
      final removedFocus = [
        for (final f in localFocus)
          if (!mergedFocusIds.contains(f.id) && mergedDeleted.containsKey(f.id))
            f.id,
      ];
      if (removedFocus.isNotEmpty) {
        await LocalStore.removeFocusSessions(removedFocus);
      }

      for (final entry in remoteDeleted.entries) {
        final prev = LocalStore.deleted[entry.key];
        if (prev == null || entry.value > prev) {
          await LocalStore.stampDeleted(entry.key, entry.value);
        }
      }
      for (final entry in remoteChanges.entries) {
        final prev = LocalStore.changes[entry.key];
        if (prev == null || entry.value > prev) {
          await LocalStore.stampChange(entry.key, entry.value);
        }
      }
      final newerDays = <String, int>{};
      for (final entry in remoteDays.entries) {
        final prev = LocalStore.days[entry.key];
        if (prev == null || entry.value > prev) {
          newerDays[entry.key] = entry.value;
        }
      }
      if (newerDays.isNotEmpty) await LocalStore.stampDays(newerDays);

      for (final h in mergedHabits) {
        await LocalStore.writeHabit(h);
      }
      for (final c in mergedCategories) {
        await LocalStore.writeCategory(c);
      }
      for (final f in mergedFocus) {
        await LocalStore.writeFocusSession(f);
      }
      for (final w in mergedWeights) {
        await LocalStore.writeWeight(w);
      }
      for (final bf in mergedBodyFats) {
        await LocalStore.writeBodyFat(bf);
      }
      for (final m in mergedMeals) {
        await LocalStore.writeMeal(m);
      }
      for (final i in mergedItems) {
        await LocalStore.writeItem(i);
      }
      for (final ic in mergedItemCategories) {
        await LocalStore.writeItemCategory(ic);
      }
      for (final p in mergedPersonalInfo) {
        await LocalStore.writePersonalInfo(p);
      }
      for (final pl in mergedPackingLists) {
        await LocalStore.writePackingList(pl);
      }
      if (mergedCalGoal != localCalGoal || mergedCalTs != localCalTs) {
        await LocalStore.writeSetting(
          MealsController.dailyCalorieGoalKey,
          mergedCalGoal,
        );
        await LocalStore.writeSetting(
          MealsController.dailyCalorieGoalUpdatedAtKey,
          mergedCalTs,
        );
      }
    });

    // 8. Build sanitized remote payload (NO local paths, NO mdTodoUri, NO S3 secrets)
    final payload = <String, Object?>{
      'app': 'dailyhub',
      'schema': 2,
      'syncedAt': DateTime.now().toUtc().toIso8601String(),
      'device': LocalStore.deviceId,
      'deleted': mergedDeleted,
      'changes': mergedChanges,
      'days': mergedDays,
      'dailyCalorieGoal': mergedCalGoal,
      'dailyCalorieGoalUpdatedAt': mergedCalTs,
      'habits': [for (final h in mergedHabits) h.toMap()],
      'categories': [for (final c in mergedCategories) c.toMap()],
      'focus': [for (final f in mergedFocus) f.toMap()],
      'weights': [for (final w in mergedWeights) w.toMap()],
      'bodyFats': [for (final bf in mergedBodyFats) bf.toMap()],
      'meals': [
        for (final m in mergedMeals) m.copyWith(photoPath: '').toMap(),
      ],
      'items': [
        for (final i in mergedItems) i.copyWith(photoPath: '').toMap(),
      ],
      'itemCategories': [for (final ic in mergedItemCategories) ic.toMap()],
      'personalInfo': [for (final p in mergedPersonalInfo) p.toMap()],
      'packingLists': [for (final pl in mergedPackingLists) pl.toMap()],
    };

    final encoded = Uint8List.fromList(utf8.encode(jsonEncode(payload)));
    await store.putObjectBytes(
      _stateKey,
      encoded,
      contentType: 'application/json; charset=utf-8',
      ifMatch: remoteEtag,
    );

    final totalPulled = remoteHabits.length +
        remoteWeights.length +
        remoteBodyFats.length +
        remoteMeals.length +
        remoteItems.length +
        remotePersonalInfo.length +
        remotePackingLists.length;
    final totalPushed = mergedHabits.length +
        mergedWeights.length +
        mergedBodyFats.length +
        mergedMeals.length +
        mergedItems.length +
        mergedPersonalInfo.length +
        mergedPackingLists.length;

    return SyncReport(
      pulled: totalPulled,
      pushed: totalPushed,
      photosUploaded: photosUploaded,
      photosDownloaded: photosDownloaded,
    );
  }

  Future<List<MealEntry>> _ensureLocalMealHashes(List<MealEntry> meals) async {
    final out = <MealEntry>[];
    for (final meal in meals) {
      if (!meal.isDeleted &&
          meal.photoPath.isNotEmpty &&
          meal.photoHash.isEmpty &&
          File(meal.photoPath).existsSync()) {
        try {
          final bytes = await File(meal.photoPath).readAsBytes();
          final hash = sha256.convert(bytes).toString();
          final updated = meal.copyWith(photoHash: hash);
          await LocalStore.quietly(() => LocalStore.writeMeal(updated));
          out.add(updated);
          continue;
        } catch (_) {}
      }
      out.add(meal);
    }
    return out;
  }

  Future<List<TrackedItem>> _ensureLocalItemHashes(List<TrackedItem> items) async {
    final out = <TrackedItem>[];
    for (final item in items) {
      if (!item.isDeleted &&
          item.photoPath.isNotEmpty &&
          !_sha256Hex.hasMatch(item.photoHash.trim()) &&
          File(item.photoPath).existsSync()) {
        try {
          final bytes = await File(item.photoPath).readAsBytes();
          final hash = sha256.convert(bytes).toString();
          final updated = item.copyWith(photoHash: hash);
          await LocalStore.quietly(() => LocalStore.writeItem(updated));
          out.add(updated);
          continue;
        } catch (_) {}
      }
      out.add(item);
    }
    return out;
  }
}
