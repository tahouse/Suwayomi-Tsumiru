// Copyright (c) 2026 Contributors to the Suwayomi project
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/.

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../constants/db_keys.dart';
import '../../../utils/crash/diagnostics.dart';
import '../../../utils/crash/redact_tokens.dart';
import '../../../utils/mixin/shared_preferences_client_mixin.dart';

part 'server_reachability.g.dart';

/// Persists explicit user-selected offline mode across app launches.
@Riverpod(keepAlive: true)
class OfflineMode extends _$OfflineMode
    with SharedPreferenceClientMixin<bool> {
  @override
  bool? build() => initialize(DBKeys.offlineMode);

  void toggle() => update(!(state ?? false));
}

/// True on connection failure even when cache is served; server error responses do not imply offline.
@Riverpod(keepAlive: true)
class ServerUnreachable extends _$ServerUnreachable {
  @override
  bool build() => false;

  void set(bool value, {String? reason}) {
    if (state == value) return;
    state = value;
    recordDiagnostic(
      redactTokens(
        '[${DateTime.now().toIso8601String()}] reachability: '
        '${value ? 'unreachable' : 'reachable'}'
        '${reason == null ? '' : ' $reason'}\n',
      ),
    );
  }
}

/// Session-only network bypass or persistent offline mode, cleared on manual online retry.
@Riverpod(keepAlive: true)
class ViewOfflineNow extends _$ViewOfflineNow {
  @override
  bool build() {
    try {
      return ref.watch(offlineModeProvider) ?? false;
    } catch (_) {
      return false;
    }
  }

  void set(bool value) {
    if (state != value) state = value;
  }
}

/// Applies explicit offline mode persistently and updates active reachability flags.
void setOfflineMode(WidgetRef ref, bool enabled) {
  try {
    ref.read(offlineModeProvider.notifier).update(enabled);
  } catch (_) {}
  ref.read(viewOfflineNowProvider.notifier).set(enabled);
  if (!enabled) {
    ref.read(serverUnreachableProvider.notifier).set(false);
  }
}
