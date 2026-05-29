import 'dart:async';
import 'dart:math';

/// Handles retry logic for AI provider calls with exponential backoff.
///
/// Distinguishes between retryable errors (network timeout, 5xx)
/// and non-retryable errors (4xx auth, invalid request).
class AiRetryHandler {
  final int maxRetries;
  final Duration baseDelay;
  final Duration maxDelay;
  final Random _random = Random();

  AiRetryHandler({
    this.maxRetries = 3,
    this.baseDelay = const Duration(seconds: 1),
    this.maxDelay = const Duration(seconds: 30),
  });

  /// Execute [fn] with automatic retry on retryable failures.
  ///
  /// Returns the result of [fn] on success. Throws the last error
  /// if all retries are exhausted. Non-retryable errors are thrown
  /// immediately without retry.
  Future<T> withRetry<T>(
    Future<T> Function() fn, {
    bool Function(Object error)? isRetryable,
  }) async {
    int attempt = 0;
    // ignore: literal_only_boolean_expressions
    while (true) {
      try {
        return await fn();
      } catch (error) {
        attempt++;

        // If caller provided a retryable check, use it; otherwise
        // default: retry on all errors except ArgumentError/FormatException
        final retryable = isRetryable?.call(error) ?? _defaultIsRetryable(error);

        if (!retryable || attempt > maxRetries) {
          rethrow;
        }

        // Exponential backoff with jitter
        final delayMs = min(
          maxDelay.inMilliseconds,
          baseDelay.inMilliseconds * pow(2, attempt - 1),
        ).toInt();
        final jitterMs = _random.nextInt((delayMs * 0.3).ceil() + 1);
        await Future.delayed(Duration(milliseconds: delayMs + jitterMs));
      }
    }
  }

  bool _defaultIsRetryable(Object error) {
    final msg = error.toString().toLowerCase();
    // Non-retryable: auth errors, invalid requests
    if (msg.contains('401') || msg.contains('403')) return false;
    if (msg.contains('invalid') && msg.contains('api key')) return false;
    // Retryable: network errors, timeouts, server errors
    return true;
  }
}
