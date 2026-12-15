// Copyright (c) 2026 Contributors to the Suwayomi project
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:tsumiru/src/features/offline/data/offline_database.dart';
import 'package:tsumiru/src/features/offline/data/offline_reconciler.dart';
import 'package:tsumiru/src/features/offline/data/reconcile_types.dart';

import '../../../../helpers/offline_test_db.dart';

void main() {
  late OfflineDatabase db;
  setUp(() => db = testOfflineDatabase());
  tearDown(() => db.close());

  Future<void> seedChapters({
    required int mangaId,
    required int count,
    bool serverDownloaded = false,
  }) async {
    for (var i = 1; i <= count; i++) {
      await db.upsertChapterMetadata(
        id: mangaId * 1000 + i,
        mangaId: mangaId,
        name: 'Chapter $i',
        chapterIndex: i,
        chapterNumber: i.toDouble(),
        isRead: false,
        lastPageRead: 0,
        isBookmarked: false,
        serverIsDownloaded: serverDownloaded,
        pageCount: 1,
        updatedAt: DateTime(2026),
      );
    }
  }

  test(
    'local source (sourceId=0) queues directly to device without server download and respects keepN=25',
    () async {
      await db.upsertMangaMetadata(
        id: 1,
        title: 'Local Comic',
        sourceId: '0',
        updatedAt: DateTime(2026),
      );
      await db.setKeepRule(1, OfflineKeepRule.nUnread, 25);
      await seedChapters(mangaId: 1, count: 40, serverDownloaded: false);

      final downloaded = <int>[];
      final serverQueued = <int>[];
      final plan = await OfflineReconciler(
        db: db,
        nets: SafetyNetConfig.off,
        onDownload: (id) async => downloaded.add(id),
        onEvict: (_) async {},
        onServerDownload: (ids) async => serverQueued.addAll(ids),
        now: DateTime(2026, 3, 1),
      ).reconcileManga(1);

      expect(serverQueued, isEmpty);
      expect(downloaded.length, 25);
      expect(plan.toDownload.length, 25);
      expect(plan.toDownload, {for (var i = 1; i <= 25; i++) 1000 + i});
    },
  );

  test(
    'remote source (sourceId=123) still requests server download when serverIsDownloaded is false',
    () async {
      await db.upsertMangaMetadata(
        id: 2,
        title: 'Remote Manga',
        sourceId: '123',
        updatedAt: DateTime(2026),
      );
      await db.setKeepRule(2, OfflineKeepRule.nUnread, 5);
      await seedChapters(mangaId: 2, count: 10, serverDownloaded: false);

      final downloaded = <int>[];
      final serverQueued = <int>[];
      final plan = await OfflineReconciler(
        db: db,
        nets: SafetyNetConfig.off,
        onDownload: (id) async => downloaded.add(id),
        onEvict: (_) async {},
        onServerDownload: (ids) async => serverQueued.addAll(ids),
        now: DateTime(2026, 3, 1),
      ).reconcileManga(2);

      expect(downloaded, isEmpty);
      expect(plan.toDownload, isEmpty);
      expect(serverQueued.length, 5);
      expect(serverQueued.toSet(), {for (var i = 1; i <= 5; i++) 2000 + i});
    },
  );
}
