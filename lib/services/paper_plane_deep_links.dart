import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

/// Receives verified HTTPS invite links and exposes the target handle to the app shell.
class PaperPlaneDeepLinks {
  PaperPlaneDeepLinks._();

  static final PaperPlaneDeepLinks instance = PaperPlaneDeepLinks._();
  static final ValueNotifier<String?> pendingFriendHandle = ValueNotifier<String?>(null);

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _subscription;

  Future<void> initialize() async {
    if (_subscription != null) return;
    _subscription = _appLinks.uriLinkStream.listen(
      _handleUri,
      onError: (Object error, StackTrace stack) {
        debugPrint('Paper Plane: invite-link listener failed: $error');
      },
    );
  }

  void _handleUri(Uri uri) {
    final isVerifiedWebInvite = uri.scheme == 'https' &&
        uri.host == 'paper-plane.nexaurenstore.workers.dev' &&
        uri.path == '/invite';
    final isCustomSchemeInvite = uri.scheme == 'paperplane' &&
        uri.host == 'invite';
    final isPaperPlaneInvite = isVerifiedWebInvite || isCustomSchemeInvite;
    if (!isPaperPlaneInvite) return;

    final handle = (uri.queryParameters['handle'] ?? '')
        .trim()
        .replaceFirst(RegExp(r'^@'), '')
        .toLowerCase();
    if (!RegExp(r'^[a-z0-9]+(?:[._-][a-z0-9]+)*$').hasMatch(handle) ||
        handle.length < 3 || handle.length > 28) {
      return;
    }
    pendingFriendHandle.value = handle;
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
