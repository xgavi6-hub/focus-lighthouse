import 'dart:async';

import 'package:focus_lighthouse/core/services/diagnostics.dart';

/// A single chunk emitted during streaming.
///
/// Pure data — no UI callbacks. The presentation layer
/// subscribes to the stream and renders chunks as they arrive.
class AiStreamingChunk {
  /// The incremental text delta from this chunk.
  final String text;

  /// Zero-based index of this chunk in the stream.
  final int index;

  /// Whether this is the final chunk (stream complete).
  final bool isFinal;

  /// Accumulated raw text so far (all chunks concatenated).
  final String accumulatedText;

  /// Tokens used so far (available only when isFinal).
  final int? totalTokens;

  const AiStreamingChunk({
    required this.text,
    required this.index,
    required this.isFinal,
    required this.accumulatedText,
    this.totalTokens,
  });
}

/// Streaming response from an AI provider.
///
/// Wraps a [Stream<AiStreamingChunk>] with cancellation support.
/// The stream emits chunks as they arrive from the API. When the
/// stream is done, the final chunk has [isFinal] = true and
/// includes [totalTokens].
///
/// The presentation layer reads [chunks] to render typewriter text.
/// After the stream completes, it parses [accumulatedText] into
/// the typed output entity (e.g. [AiPlanningOutput]).
class AiStreamingResponse<T> {
  /// Unique ID for this streaming request.
  final String requestId;

  /// The provider that generated this response.
  final String provider;

  /// The raw stream of chunks.
  final Stream<AiStreamingChunk> chunks;

  /// Accumulator for the full raw response text.
  String _rawBuffer = '';

  /// Whether the stream has been cancelled.
  bool _isCancelled = false;

  /// Completes when the stream finishes (success or error).
  final Completer<void> _doneCompleter = Completer<void>();

  /// Future that completes when the stream is done.
  Future<void> get done => _doneCompleter.future;

  /// Whether the stream has been cancelled.
  bool get isCancelled => _isCancelled;

  AiStreamingResponse({
    required this.requestId,
    required this.provider,
    required Stream<AiStreamingChunk> chunks,
  }) : chunks = chunks.asBroadcastStream() {
    // Attach an error handler immediately; consumers may await done after
    // observing a stream error. Their await still receives the same error.
    _doneCompleter.future.ignore();
    // Auto-complete when the stream controller closes.
    // Uses broadcast stream so callers can also listen independently.
    this.chunks.listen(
      (_) {},
      onDone: () {
        if (!_doneCompleter.isCompleted) {
          _doneCompleter.complete();
        }
      },
      onError: (error, stack) {
        if (!_doneCompleter.isCompleted) {
          _doneCompleter.completeError(error, stack);
        }
      },
      cancelOnError: false,
    );
  }

  /// Callback invoked when [cancel] is called.
  /// Providers can set this to abort the underlying HTTP request.
  void Function()? onCancel;

  /// Cancel the stream. After calling this, no more chunks
  /// will be emitted and [done] will complete.
  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    try {
      onCancel?.call();
    } finally {
      if (!_doneCompleter.isCompleted) _doneCompleter.complete();
    }
  }

  /// Create an [AiStreamingResponse] from a raw text stream
  /// (e.g. SSE lines from an HTTP response).
  ///
  /// [rawStream] emits lines of text. This factory parses them
  /// into [AiStreamingChunk]s with incremental deltas.
  factory AiStreamingResponse.fromRawStream({
    required String requestId,
    required String provider,
    required Stream<String> rawStream,
  }) {
    final controller = StreamController<AiStreamingChunk>();
    final response = AiStreamingResponse<T>(
      requestId: requestId,
      provider: provider,
      chunks: controller.stream,
    );

    int chunkIndex = 0;
    String previousBuffer = '';

    try {
      final source = rawStream.listen(
        (text) {
          if (controller.isClosed) return;
          if (response._isCancelled) {
            controller.close();
            return;
          }
          if (!text.startsWith(previousBuffer)) {
            controller.addError(
              const FormatException('Invalid cumulative AI stream'),
            );
            controller.close();
            return;
          }
          final delta = text.substring(previousBuffer.length);
          previousBuffer = text;
          response._rawBuffer = text;

          controller.add(
            AiStreamingChunk(
              text: delta,
              index: chunkIndex,
              isFinal: false,
              accumulatedText: text,
            ),
          );
          chunkIndex++;
        },
        onDone: () {
          if (!controller.isClosed) {
            controller.add(
              AiStreamingChunk(
                text: '',
                index: chunkIndex,
                isFinal: true,
                accumulatedText: response._rawBuffer,
              ),
            );
            controller.close();
          }
        },
        onError: (error, stack) {
          if (!controller.isClosed) {
            controller.addError(error, stack);
            controller.close();
          }
        },
        cancelOnError: true,
      );
      controller.onCancel = () =>
          bestEffort('Cancel upstream AI stream', source.cancel);
      response.onCancel = controller.close;
    } catch (error, stack) {
      controller.addError(error, stack);
      controller.close();
    }

    return response;
  }

  /// Create a completed response from a pre-existing result
  /// (used when cache hit or mock service).
  factory AiStreamingResponse.completed({
    required String requestId,
    required String provider,
    required String fullText,
  }) {
    final controller = StreamController<AiStreamingChunk>();

    final response = AiStreamingResponse<T>(
      requestId: requestId,
      provider: provider,
      chunks: controller.stream,
    );
    response._rawBuffer = fullText;

    // Emit a single final chunk
    controller.add(
      AiStreamingChunk(
        text: fullText,
        index: 0,
        isFinal: true,
        accumulatedText: fullText,
      ),
    );
    controller.close();

    return response;
  }
}
