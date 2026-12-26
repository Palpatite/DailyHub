import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/core/utils/app_dirs.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/focus/data/focus_session.dart';
import 'package:streak/features/habits/data/category.dart';
import 'package:streak/features/habits/data/habit.dart';
import 'package:streak/features/items/data/tracked_item.dart';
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

  final S3ObjectStore Function(S3Config config) _storeFactory;
  final Future<Directory> Function() _dataDirProvider;

  Future<bool> testConnection(S3Config config) =>
      _storeFactory(config).testConnection();

  Future<SyncReport> sync(S3Config config) async {
    final store = _storeFactory(config);
    final dataDir = await _dataDirProvider();
    final mealsDir = Directory('${dataDir.path}/meals');

    // 1. Download remote state (if any)
    final remoteBytes = await store.getObjectBytes(_stateKey);
    Map<String, dynamic> remote = const {};
    if (remoteBytes != null && remoteBytes.isNotEmpty) {
      final decoded = jsonDecode(
        const Utf8Decoder(allowMalformed: true).convert(remoteBytes),
      );
      if (decoded is Map) {
        remote = Map<String, dynamic>.from(decoded);
      }
    }

    // 2. Parse remote collections safely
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

    final remoteHabits = parseList(remote['habits'], Habit.fromMap);
    final remoteCategories = parseList(remote['categories'], Category.fromMap);
    final remoteFocus = parseList(remote['focus'], FocusSession.fromMap);
    final remoteWeights = parseList(remote['weights'], WeightEntry.fromMap);
    final remoteMeals = parseList(remote['meals'], MealEntry.fromMap);
    final remoteItems = parseList(remote['items'], TrackedItem.fromMap);
    final remoteDeleted = <String, int>{
      if (remote['deleted'] is Map)
        for (final e in (remote['deleted'] as Map).entries)
          if (e.value is int) '${e.key}': e.value as int,
    };

    // 3. Read local collections & ensure local meal photos have SHA-256 hashes
    final localHabits = LocalStore.readHabits().values.toList();
    final localCategories = LocalStore.readCategories();
    final localFocus = LocalStore.readFocusSessions();
    final localWeights = LocalStore.readWeights();
    final localMeals = await _ensureLocalMealHashes(LocalStore.readMeals());
    final localItems = LocalStore.readItems();

    // 4. Merge all collections
    final mergedHabits = SyncMerger.mergeHabits(
      localHabits,
      remoteHabits,
      localDeleted: LocalStore.deleted,
      remoteDeleted: remoteDeleted,
    );
    final mergedCategories =
        SyncMerger.mergeCategories(localCategories, remoteCategories);
    final mergedFocus = SyncMerger.mergeFocus(localFocus, remoteFocus);
    final mergedWeights = SyncMerger.mergeById<WeightEntry>(
      localWeights,
      remoteWeights,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    );
    var mergedMeals = SyncMerger.mergeById<MealEntry>(
      localMeals,
      remoteMeals,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    );
    final mergedItems = SyncMerger.mergeById<TrackedItem>(
      localItems,
      remoteItems,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    );

    // 5. Sync meal photos (content-addressed deduplication)
    var photosUploaded = 0;
    var photosDownloaded = 0;
    final hydratedMeals = <MealEntry>[];
    final localMealById = {for (final m in localMeals) m.id: m};

    for (final meal in mergedMeals) {
      if (meal.isDeleted || meal.photoHash.isEmpty) {
        hydratedMeals.add(meal);
        continue;
      }
      final hash = meal.photoHash;
      final remotePhotoKey = 'media/meals/$hash.jpg';

      // Preserve local path if this device already holds the file
      var localPath = meal.photoPath;
      if (localPath.isEmpty || !File(localPath).existsSync()) {
        final existingLocal = localMealById[meal.id]?.photoPath ?? '';
        if (existingLocal.isNotEmpty && File(existingLocal).existsSync()) {
          localPath = existingLocal;
        }
      }
      final canonicalLocalPath =
          '${mealsDir.path}/meal_${hash.substring(0, hash.length >= 16 ? 16 : hash.length)}.jpg';
      if ((localPath.isEmpty || !File(localPath).existsSync()) &&
          File(canonicalLocalPath).existsSync()) {
        localPath = canonicalLocalPath;
      }

      if (localPath.isNotEmpty && File(localPath).existsSync()) {
        final existsRemote = await store.headObject(remotePhotoKey);
        if (!existsRemote) {
          final bytes = await File(localPath).readAsBytes();
          await store.putObjectBytes(
            remotePhotoKey,
            bytes,
            contentType: 'image/jpeg',
          );
          photosUploaded++;
        }
        hydratedMeals.add(meal.copyWith(photoPath: localPath));
      } else {
        final bytes = await store.getObjectBytes(remotePhotoKey);
        if (bytes != null && bytes.isNotEmpty) {
          if (!mealsDir.existsSync()) mealsDir.createSync(recursive: true);
          await File(canonicalLocalPath).writeAsBytes(bytes, flush: true);
          photosDownloaded++;
          hydratedMeals.add(meal.copyWith(photoPath: canonicalLocalPath));
        } else {
          hydratedMeals.add(meal);
        }
      }
    }
    mergedMeals = hydratedMeals;

    // 6. Apply merged data locally QUIETLY (no LocalStore.onChanged loop!)
    final remoteCalGoal = (remote['dailyCalorieGoal'] as num?)?.toInt();
    final localCalGoal =
        LocalStore.setting(MealsController.dailyCalorieGoalKey, 0);
    final mergedCalGoal = localCalGoal > 0
        ? localCalGoal
        : (remoteCalGoal != null && remoteCalGoal > 0 ? remoteCalGoal : 0);

    final mergedDeleted = <String, int>{
      ...remoteDeleted,
      ...LocalStore.deleted,
    };
    final mergedHabitIds = {for (final h in mergedHabits) h.id};

    await LocalStore.quietly(() async {
      for (final local in localHabits) {
        if (!mergedHabitIds.contains(local.id) &&
            mergedDeleted.containsKey(local.id)) {
          await LocalStore.removeHabit(local.id);
        }
      }
      for (final entry in remoteDeleted.entries) {
        final prev = LocalStore.deleted[entry.key];
        if (prev == null || entry.value > prev) {
          await LocalStore.stampDeleted(entry.key, entry.value);
        }
      }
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
      for (final m in mergedMeals) {
        await LocalStore.writeMeal(m);
      }
      for (final i in mergedItems) {
        await LocalStore.writeItem(i);
      }
      if (mergedCalGoal != localCalGoal) {
        await LocalStore.writeSetting(
          MealsController.dailyCalorieGoalKey,
          mergedCalGoal,
        );
      }
    });

    // 7. Build sanitized remote payload (NO local paths, NO mdTodoUri, NO S3 secrets)
    final payload = <String, Object?>{
      'app': 'dailyhub',
      'schema': 2,
      'syncedAt': DateTime.now().toUtc().toIso8601String(),
      'device': LocalStore.deviceId,
      'deleted': mergedDeleted,
      'dailyCalorieGoal': mergedCalGoal,
      'habits': [for (final h in mergedHabits) h.toMap()],
      'categories': [for (final c in mergedCategories) c.toMap()],
      'focus': [for (final f in mergedFocus) f.toMap()],
      'weights': [for (final w in mergedWeights) w.toMap()],
      'meals': [
        for (final m in mergedMeals) m.copyWith(photoPath: '').toMap(),
      ],
      'items': [for (final i in mergedItems) i.toMap()],
    };

    final encoded = Uint8List.fromList(utf8.encode(jsonEncode(payload)));
    await store.putObjectBytes(
      _stateKey,
      encoded,
      contentType: 'application/json; charset=utf-8',
    );

    final totalPulled = remoteHabits.length +
        remoteWeights.length +
        remoteMeals.length +
        remoteItems.length;
    final totalPushed = mergedHabits.length +
        mergedWeights.length +
        mergedMeals.length +
        mergedItems.length;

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
}
