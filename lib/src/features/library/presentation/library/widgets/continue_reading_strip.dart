// Copyright (c) 2026 Contributors to the Suwayomi project
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/.

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../routes/router_config.dart';
import '../../../../../utils/extensions/custom_extensions.dart';
import '../../../../../widgets/desktop/desktop_page_frame.dart';
import '../../../../../widgets/manga_cover/providers/manga_cover_providers.dart';
import '../../../../../widgets/server_image.dart';
import '../../../../history/domain/history_item.dart';
import '../../../../history/presentation/history_controller.dart';
import '../../../../history/presentation/widgets/history_item_tile.dart';

class ContinueReadingStrip extends ConsumerWidget {
  const ContinueReadingStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(showResumeReadingStripProvider) ?? true;
    if (!enabled) return const SizedBox.shrink();

    final historyAsync = ref.watch(readingHistoryProvider);
    final items = historyAsync.asData?.value;
    if (items == null || items.isEmpty) return const SizedBox.shrink();

    final recent = items.take(5).toList(growable: false);
    final horizontalPad = context.usesDesktopShell ? kDesktopPageInset : 12.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(horizontalPad, 8, horizontalPad, 4),
          child: Row(
            children: [
              Text(
                context.l10n.continueReadingHeading,
                style: context.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => const HistoryRoute().push(context),
                icon: const Icon(FluentIcons.history_24_regular, size: 16),
                label: Text(context.l10n.history),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 76,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: horizontalPad),
            itemCount: recent.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) => _ContinueCard(item: recent[index]),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

class _ContinueCard extends ConsumerWidget {
  const _ContinueCard({required this.item});

  final HistoryItemDto item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.theme.colorScheme;
    final completed = isHistoryChapterCompleted(item);
    final pageInfo =
        !completed && item.user.lastPageRead > 0 && item.pageCount > 0
        ? ' · ${item.user.lastPageRead + 1}/${item.pageCount}'
        : '';

    return SizedBox(
      width: 248,
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => navigateHistoryItemToReader(context, ref, item),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: ServerImage(
                    imageUrl: item.manga.displayCoverUrl,
                    fallbackImageUrl: item.manga.thumbnailUrl,
                    coverVersion: item.manga.coverVersion,
                    fallbackCoverVersion: item.manga.thumbnailUrlLastFetched,
                    size: const Size(42, 60),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.manga.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.name}$pageInfo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  FluentIcons.play_24_regular,
                  size: 18,
                  color: scheme.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
