/// @docImport 'package:scroll_infinity/src/widget/scroll_infinity.dart';
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Interface implemented by [ScrollInfinity]'s state so a
/// [ScrollInfinityController] can drive it without depending on the
/// widget's generic type parameter.
abstract class ScrollInfinityControllerState {
  /// Whether a fetch is currently in progress.
  bool get isLoading;

  /// Whether the last fetch attempt resulted in an error.
  bool get hasError;

  /// Whether the last page has already been loaded.
  bool get hasReachedEnd;

  /// Clears all items and restarts pagination from the initial page index.
  void refresh();

  /// Retries fetching the current page after an error.
  ///
  /// A no-op when the last fetch did not fail.
  void retry();
}

/// Controls a [ScrollInfinity] widget from outside its build method.
///
/// Pass an instance to [ScrollInfinity.controller] to trigger [refresh] or
/// [retry] programmatically (e.g. from a pull-to-refresh button or an
/// external event) and to read [isLoading]/[hasError].
///
/// Listeners are notified whenever [isLoading], [hasError] or
/// [hasReachedEnd] changes, so a [ListenableBuilder] can, for instance,
/// disable a refresh button during a fetch. Notifications arrive right after
/// the change rather than during it, which makes it safe to call
/// [State.setState] from a listener.
///
/// Like [ScrollController] or [TextEditingController], a single controller
/// must not be attached to more than one [ScrollInfinity] at a time, and it
/// is the caller's responsibility to [dispose] it when it created the
/// instance itself. It can move to another [ScrollInfinity], including one
/// remounted with a new [Key], which it then drives instead.
class ScrollInfinityController extends ChangeNotifier {
  /// The attached states, oldest first.
  ///
  /// Holds more than one only while a frame moves this controller between
  /// lists: with a new [Key], for instance, the new list is mounted before
  /// the old one is disposed.
  final _states = <ScrollInfinityControllerState>[];

  /// The state this controller drives.
  ScrollInfinityControllerState? get _state => _states.lastOrNull;

  /// The values listeners were last notified of.
  (bool, bool, bool) _notifiedStatus = (false, false, false);

  bool _isNotificationPending = false;
  bool _isDisposed = false;

  /// Notifies listeners if [isLoading], [hasError] or [hasReachedEnd]
  /// changed.
  ///
  /// Called by [ScrollInfinity] itself; not meant to be called directly.
  ///
  /// The check waits for a microtask because lists change state while being
  /// built or disposed, when listeners could not rebuild.
  @internal
  void handleStateChange() {
    if (_isNotificationPending || _isDisposed) return;

    _isNotificationPending = true;

    scheduleMicrotask(() {
      _isNotificationPending = false;

      final status = (isLoading, hasError, hasReachedEnd);
      if (_isDisposed || status == _notifiedStatus) return;

      _notifiedStatus = status;
      notifyListeners();
    });
  }

  /// Attaches this controller to a [ScrollInfinity] state.
  ///
  /// Called by [ScrollInfinity] itself; not meant to be called directly.
  @internal
  void attach(ScrollInfinityControllerState state) {
    _states.add(state);
    handleStateChange();

    if (kDebugMode && _states.length == 2) {
      // By the end of the frame, a list being replaced has detached.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        assert(
          _states.length <= 1,
          'This ScrollInfinityController is attached to more than one '
          'ScrollInfinity widget.',
        );
      });
    }
  }

  /// Detaches this controller from a [ScrollInfinity] state.
  ///
  /// Called by [ScrollInfinity] itself; not meant to be called directly.
  @internal
  void detach(ScrollInfinityControllerState state) {
    _states.remove(state);
    handleStateChange();
  }

  /// Whether a fetch is currently in progress.
  bool get isLoading => _state?.isLoading ?? false;

  /// Whether the last fetch attempt resulted in an error.
  bool get hasError => _state?.hasError ?? false;

  /// Whether the last page has already been loaded, meaning no further
  /// fetch will be attempted until the list is reset.
  ///
  /// Mirrors `ScrollInfinity.onEndOfList` for code that reads the state
  /// instead of reacting to the callback. `false` while no [ScrollInfinity]
  /// is attached.
  bool get hasReachedEnd => _state?.hasReachedEnd ?? false;

  /// Clears all items and restarts pagination from
  /// `ScrollInfinity.initialPageIndex`.
  void refresh() => _state?.refresh();

  /// Retries fetching the current page after an error.
  ///
  /// A no-op when the last fetch did not fail, or once the
  /// `ScrollInfinity.maxRetries` limit has been reached.
  void retry() => _state?.retry();

  /// Releases this controller. Call this only when the controller was
  /// created by the caller and is not managed by an ancestor widget.
  @override
  void dispose() {
    _isDisposed = true;
    _states.clear();

    super.dispose();
  }
}
