// Copyright (c) 2022 Contributors to the Suwayomi project
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/.

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../constants/db_keys.dart';
import '../../../utils/extensions/custom_extensions.dart';
import '../../../utils/mixin/shared_preferences_client_mixin.dart';
import '../../offline/data/offline_dto_mappers.dart';
import '../../offline/data/offline_read_fallback.dart';
import '../../offline/data/offline_repository.dart';
import '../../offline/data/server_reachability.dart';
import '../data/history_repository.dart';
import '../domain/history_group.dart';
import '../domain/history_item.dart';

part 'history_controller.g.dart';

@riverpod
class ReadingHistory extends _$ReadingHistory {
  @override
  Future<List<HistoryItemDto>?> build() async {
    final inLibrary = ref.watch(historyFilterInLibraryProvider);
    final offlineDb = ref.watch(offlineReadDatabaseProvider);
    final offlineFirst =
        ref.watch(viewOfflineNowProvider) ||
        ref.watch(serverUnreachableProvider);
    final reachability = ref.read(serverUnreachableProvider.notifier);
    final repo = ref.watch(historyRepositoryProvider);
    final items = await historyWithOfflineFallback(
      fetch: () => repo.getReadingHistory(inLibrary: inLibrary),
      db: offlineDb,
      offlineEnabled: offlineDb != null,
      inLibrary: inLibrary,
      offlineFirst: offlineFirst,
      onReachability: (reachable) {
        Future.microtask(() {
          try {
            if (ref.mounted) {
              reachability.set(!reachable, reason: 'history-fetch');
            }
          } catch (_) {}
        });
      },
    );
    // The provider may be disposed during fetch; keepAlive requires a mounted ref.
    if (ref.mounted) ref.keepAlive();
    return items;
  }

  Future<void> refresh() async {
    // Retain current items while the pull-to-refresh indicator shows progress.
    final inLibrary = ref.read(historyFilterInLibraryProvider);
    final offlineDb = ref.read(offlineReadDatabaseProvider);
    final offlineFirst =
        ref.read(viewOfflineNowProvider) ||
        ref.read(serverUnreachableProvider);
    final reachability = ref.read(serverUnreachableProvider.notifier);
    final repo = ref.read(historyRepositoryProvider);
    final result = await AsyncValue.guard(
      () => historyWithOfflineFallback(
        fetch: () => repo.getReadingHistory(inLibrary: inLibrary),
        db: offlineDb,
        offlineEnabled: offlineDb != null,
        inLibrary: inLibrary,
        offlineFirst: offlineFirst,
        onReachability: (reachable) {
          Future.microtask(() {
            try {
              if (ref.mounted) {
                reachability.set(!reachable, reason: 'history-refresh');
              }
            } catch (_) {}
          });
        },
      ),
    );
    if (!ref.mounted) return;
    final items = result.asData?.value;
    if (items != null) state = AsyncData(items);
  }
}

@riverpod
class MangaReadingHistory extends _$MangaReadingHistory {
  @override
  Future<List<HistoryItemDto>?> build({required int mangaId}) async {
    final offlineDb = ref.watch(offlineReadDatabaseProvider);
    final offlineFirst =
        ref.watch(viewOfflineNowProvider) ||
        ref.watch(serverUnreachableProvider);
    final repo = ref.watch(historyRepositoryProvider);
    if (offlineDb != null && offlineFirst) {
      final entries = await offlineDb.mangaReadingHistory(mangaId);
      return [
        for (final e in entries)
          offlineHistoryItemToDto(
            e.chapter,
            e.manga,
            unsyncedReadDelta: e.unsyncedReadDelta,
          ),
      ];
    }
    try {
      return await repo.getMangaReadingHistory(mangaId: mangaId);
    } catch (_) {
      if (offlineDb == null) rethrow;
      final entries = await offlineDb.mangaReadingHistory(mangaId);
      return [
        for (final e in entries)
          offlineHistoryItemToDto(
            e.chapter,
            e.manga,
            unsyncedReadDelta: e.unsyncedReadDelta,
          ),
      ];
    }
  }

  Future<void> refresh() async {
    final offlineDb = ref.read(offlineReadDatabaseProvider);
    final offlineFirst =
        ref.read(viewOfflineNowProvider) ||
        ref.read(serverUnreachableProvider);
    final repo = ref.read(historyRepositoryProvider);
    final result = await AsyncValue.guard(() async {
      if (offlineDb != null && offlineFirst) {
        final entries = await offlineDb.mangaReadingHistory(mangaId);
        return [
          for (final e in entries)
            offlineHistoryItemToDto(
              e.chapter,
              e.manga,
              unsyncedReadDelta: e.unsyncedReadDelta,
            ),
        ];
      }
      try {
        return await repo.getMangaReadingHistory(mangaId: mangaId);
      } catch (_) {
        if (offlineDb == null) rethrow;
        final entries = await offlineDb.mangaReadingHistory(mangaId);
        return [
          for (final e in entries)
            offlineHistoryItemToDto(
              e.chapter,
              e.manga,
              unsyncedReadDelta: e.unsyncedReadDelta,
            ),
        ];
      }
    });
    if (ref.mounted) state = result;
  }
}

typedef HistoryFilter = ({
  bool? unfinishedSeries,
  bool? unread,
  bool? inLibrary,
});

const HistoryFilter kNoHistoryFilter = (
  unfinishedSeries: null,
  unread: null,
  inLibrary: null,
);

@riverpod
class HistoryFilterUnfinishedSeries extends _$HistoryFilterUnfinishedSeries
    with SharedPreferenceClientMixin<bool> {
  @override
  bool? build() => initialize(DBKeys.historyFilterUnfinishedSeries);
}

@riverpod
class HistoryFilterUnread extends _$HistoryFilterUnread
    with SharedPreferenceClientMixin<bool> {
  @override
  bool? build() => initialize(DBKeys.historyFilterUnread);
}

@riverpod
class HistoryFilterInLibrary extends _$HistoryFilterInLibrary
    with SharedPreferenceClientMixin<bool> {
  @override
  bool? build() => initialize(DBKeys.historyFilterInLibrary);
}

@riverpod
HistoryFilter historyFilter(Ref ref) => (
  unfinishedSeries: ref.watch(historyFilterUnfinishedSeriesProvider),
  unread: ref.watch(historyFilterUnreadProvider),
  inLibrary: ref.watch(historyFilterInLibraryProvider),
);

@riverpod
bool historyHasActiveFilters(Ref ref) =>
    ref.watch(historyFilterProvider) != kNoHistoryFilter;

/// null passes all rows, true keeps matches, false keeps non-matches.
bool historyItemMatchesFilter(HistoryItemDto item, HistoryFilter filter) {
  final unfinishedSeries = filter.unfinishedSeries;
  if (unfinishedSeries != null &&
      unfinishedSeries != (item.manga.user.unreadCount > 0)) {
    return false;
  }
  final unread = filter.unread;
  if (unread != null && unread != !item.user.isRead) return false;
  final inLibrary = filter.inLibrary;
  if (inLibrary != null && inLibrary != item.manga.user.inLibrary) return false;
  return true;
}

@riverpod
List<HistoryGroup> historyGroupedByDate(Ref ref) {
  final allItems = ref.watch(readingHistoryProvider).value ?? [];
  final filter = ref.watch(historyFilterProvider);
  final historyItems = filter == kNoHistoryFilter
      ? allItems
      : allItems
            .where((item) => historyItemMatchesFilter(item, filter))
            .toList();

  if (historyItems.isEmpty) return [];

  final Map<String, List<HistoryItemDto>> groupedItems = {};

  for (final item in historyItems) {
    final groupKey = item.readDateGroupKey;
    groupedItems.putIfAbsent(groupKey, () => []).add(item);
  }

  final groups = groupedItems.entries.map((entry) {
    return HistoryGroup(title: entry.key, items: entry.value);
  }).toList();

  groups.sort((a, b) {
    final aDate = a.mostRecentReadDate;
    final bDate = b.mostRecentReadDate;

    if (aDate == null && bDate == null) return 0;
    if (aDate == null) return 1;
    if (bDate == null) return -1;

    return bDate.compareTo(aDate); // Most recent first
  });

  return groups;
}

@riverpod
List<HistoryGroup> filteredHistoryGroups(Ref ref) {
  final groups = ref.watch(historyGroupedByDateProvider);
  final searchQuery = ref.watch(historySearchQueryProvider);

  if (searchQuery.isBlank) return groups;

  final filteredGroups = groups
      .map((group) => group.filterByQuery(searchQuery))
      .where((group) => group.isNotEmpty)
      .toList();

  return filteredGroups;
}

@Riverpod(keepAlive: true)
class HistorySearchQuery extends _$HistorySearchQuery {
  @override
  String build() => '';

  void updateQuery(String query) {
    state = query;
  }

  void clearQuery() {
    state = '';
  }
}

@riverpod
class HistoryRetentionDays extends _$HistoryRetentionDays
    with SharedPreferenceClientMixin<int> {
  @override
  int? build() => initialize(DBKeys.historyRetentionDays);

  void updateRetentionDays(int days) {
    update(days);
  }
}

@riverpod
class HistoryEnabled extends _$HistoryEnabled
    with SharedPreferenceClientMixin<bool> {
  @override
  bool? build() => initialize(DBKeys.historyEnabled);

  void toggleHistory() {
    update(!(state ?? true));
  }
}
