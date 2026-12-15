// Copyright (c) 2026 Contributors to the Suwayomi project
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tsumiru/src/features/offline/data/offline_database.dart';
import 'package:tsumiru/src/features/offline/data/offline_read_fallback.dart';

import '../../../../helpers/offline_test_db.dart';

void main() {
  late OfflineDatabase db;
  setUp(() => db = testOfflineDatabase());
  tearDown(() => db.close());

  Future<void> seedSeriesAndChapters() async {
    await db.upsertMangaMetadata(
      id: 1,
      title: 'In Library Older',
      inLibraryAt: '1700000000',
      updatedAt: DateTime(2026),
    );
    await db.upsertMangaMetadata(
      id: 2,
      title: 'In Library Newer',
      inLibraryAt: '1700000000',
      updatedAt: DateTime(2026),
    );
    await db.upsertMangaMetadata(
      id: 3,
      title: 'Removed From Library',
      inLibraryAt: kLibraryRemovedSentinel,
      updatedAt: DateTime(2026),
    );

    // Manga 1 has two read chapters; only the newest should remain after dedup.
    await db.upsertChapterMetadata(
      id: 101,
      mangaId: 1,
      name: 'Ch 1',
      chapterIndex: 1,
      isRead: true,
      lastPageRead: 10,
      isBookmarked: false,
      serverIsDownloaded: true,
      pageCount: 11,
      updatedAt: DateTime(2026),
      lastReadAt: '1700000100',
    );
    await db.upsertChapterMetadata(
      id: 102,
      mangaId: 1,
      name: 'Ch 2',
      chapterIndex: 2,
      isRead: false,
      lastPageRead: 3,
      isBookmarked: false,
      serverIsDownloaded: true,
      pageCount: 11,
      updatedAt: DateTime(2026),
      lastReadAt: '1700000200',
    );
    await db.upsertChapterMetadata(
      id: 201,
      mangaId: 2,
      name: 'Ch 5',
      chapterIndex: 5,
      isRead: true,
      lastPageRead: 9,
      isBookmarked: false,
      serverIsDownloaded: true,
      pageCount: 10,
      updatedAt: DateTime(2026),
      lastReadAt: '1700000500',
    );
    await db.upsertChapterMetadata(
      id: 301,
      mangaId: 3,
      name: 'Ch 1',
      chapterIndex: 1,
      isRead: true,
      lastPageRead: 5,
      isBookmarked: false,
      serverIsDownloaded: false,
      pageCount: 6,
      updatedAt: DateTime(2026),
      lastReadAt: '1700000900',
    );
  }

  test(
    'recentReadingHistory deduplicates per manga, sorts newest first, and filters inLibrary',
    () async {
      await seedSeriesAndChapters();

      final all = await db.recentReadingHistory();
      expect(all.map((e) => (e.manga.id, e.chapter.id)).toList(), [
        (3, 301),
        (2, 201),
        (1, 102),
      ]);

      final libraryOnly = await db.recentReadingHistory(inLibrary: true);
      expect(libraryOnly.map((e) => (e.manga.id, e.chapter.id)).toList(), [
        (2, 201),
        (1, 102),
      ]);
    },
  );

  test(
    'historyWithOfflineFallback serves offline catalog in offlineFirst mode and on connection errors',
    () async {
      await seedSeriesAndChapters();
      var fetchCalled = false;
      bool? lastReachable;

      final offlineFirstResult = await historyWithOfflineFallback(
        fetch: () async {
          fetchCalled = true;
          return const [];
        },
        db: db,
        offlineEnabled: true,
        offlineFirst: true,
        onReachability: (reachable) => lastReachable = reachable,
      );
      expect(fetchCalled, isFalse);
      expect(lastReachable, isFalse);
      expect(offlineFirstResult.map((e) => e.id).toList(), [301, 201, 102]);

      final fallbackResult = await historyWithOfflineFallback(
        fetch: () async => throw const SocketException('offline'),
        db: db,
        offlineEnabled: true,
        inLibrary: true,
        onReachability: (reachable) => lastReachable = reachable,
      );
      expect(lastReachable, isFalse);
      expect(fallbackResult.map((e) => e.id).toList(), [201, 102]);
    },
  );
}
