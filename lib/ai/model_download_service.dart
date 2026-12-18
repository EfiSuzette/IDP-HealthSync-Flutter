import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

enum ModelDownloadPhase { checking, downloading, installing, complete, failed }

class ModelDownloadSnapshot {
  const ModelDownloadSnapshot({
    required this.phase,
    this.progress = 0,
    this.error,
  });

  final ModelDownloadPhase phase;
  final double progress;
  final String? error;
}

/// Downloads and installs the catalog-pinned Gemma 4 E2B model.
class ModelDownloadService {
  ModelDownloadService._();

  static final ModelDownloadService instance = ModelDownloadService._();

  static const _downloadDirectory = 'model-downloads';
  static const _maxRetries = 5;
  static const _retryDelay = Duration(seconds: 1);

  final ValueNotifier<ModelDownloadSnapshot> status = ValueNotifier(
    const ModelDownloadSnapshot(phase: ModelDownloadPhase.checking),
  );

  Future<void>? _activeOperation;
  Future<void>? _installFuture;

  InferenceVariant get _variant => LiteRtLmModels.gemma4E2bIt.generic;

  Future<void> ensureModelDownloaded() => _runOperation();

  Future<void> _runOperation() {
    final active = _activeOperation;
    if (active != null) return active;

    late final Future<void> operation;
    operation = _checkAndDownload().whenComplete(() {
      if (identical(_activeOperation, operation)) _activeOperation = null;
    });
    _activeOperation = operation;
    return operation;
  }

  Future<void> _checkAndDownload() async {
    _setStatus(ModelDownloadPhase.checking);
    try {
      final artifact = _variant.file!;
      if (await FlutterEdgeAi.isModelInstalled(artifact.installFilename)) {
        _setStatus(ModelDownloadPhase.complete, progress: 1);
        return;
      }

      final modelFile = await _stagedModelFile();
      if (await _isCompleteModelFile(modelFile)) {
        await _installDownloadedModel(modelFile.path);
        return;
      }

      await _downloadWithRetries(modelFile);
      await _installDownloadedModel(modelFile.path);
    } catch (error) {
      _setStatus(
        ModelDownloadPhase.failed,
        error: 'Could not prepare the Gemma model: $error',
      );
    }
  }

  Future<void> _downloadWithRetries(File modelFile) async {
    Object? lastError;

    for (var attempt = 0; attempt <= _maxRetries; attempt++) {
      try {
        await _downloadOnce(modelFile);
        return;
      } catch (error) {
        lastError = error;
        if (!_isRetryable(error) || attempt == _maxRetries) rethrow;

        // Exponential backoff reduces repeated load during transient network failures.
        final delay = _retryDelay * (1 << attempt);
        await Future<void>.delayed(delay);
      }
    }

    throw StateError('The Gemma model download failed: $lastError');
  }

  Future<void> _downloadOnce(File modelFile) async {
    final expectedBytes = _variant.file!.sizeBytes;
    await modelFile.parent.create(recursive: true);

    final partFile = File('${modelFile.path}.part');
    var existingBytes = await partFile.exists() ? await partFile.length() : 0;
    if (existingBytes > expectedBytes) {
      // Discard an oversized or corrupt partial before starting a fresh transfer.
      await partFile.delete();
      existingBytes = 0;
    }
    if (existingBytes == expectedBytes) {
      await _promotePartialFile(partFile, modelFile, expectedBytes);
      return;
    }

    final request = http.Request('GET', Uri.parse(_variant.file!.url));
    if (existingBytes > 0) {
      request.headers[HttpHeaders.rangeHeader] = 'bytes=$existingBytes-';
    }

    final client = http.Client();
    try {
      final response = await client.send(request);
      final appendResponse = _validateResponse(response, existingBytes);
      if (!appendResponse) {
        // A server that ignores Range returns the full file; clear stale bytes first.
        if (await partFile.exists()) await partFile.delete();
        existingBytes = 0;
      }

      var receivedBytes = existingBytes;
      _setStatus(
        ModelDownloadPhase.downloading,
        progress: receivedBytes / expectedBytes,
      );

      // Append is safe for both new files and validated 206 resume responses.
      final sink = partFile.openWrite(mode: FileMode.append);
      try {
        await for (final chunk in response.stream) {
          receivedBytes += chunk.length;
          if (receivedBytes > expectedBytes) {
            throw const _DownloadException(
              'The server sent more bytes than the model file size.',
              retryable: false,
            );
          }
          sink.add(chunk);
          _setStatus(
            ModelDownloadPhase.downloading,
            progress: receivedBytes / expectedBytes,
          );
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      await _promotePartialFile(partFile, modelFile, expectedBytes);
    } finally {
      client.close();
    }
  }

  /// Returns true for a valid 206 response that can be appended to the partial file.
  bool _validateResponse(http.StreamedResponse response, int existingBytes) {
    if (response.statusCode == HttpStatus.ok) return false;

    if (response.statusCode == HttpStatus.partialContent) {
      final range = response.headers['content-range'];
      final match = range == null
          ? null
          : RegExp(r'^bytes (\d+)-(\d+)/(\d+|\*)$').firstMatch(range);
      final start = int.tryParse(match?.group(1) ?? '');
      if (start != existingBytes) {
        throw const _DownloadException(
          'The server returned an invalid byte range for the partial model.',
          retryable: false,
        );
      }
      return true;
    }

    final retryable =
        response.statusCode == HttpStatus.requestTimeout ||
        response.statusCode == HttpStatus.tooManyRequests ||
        response.statusCode >= HttpStatus.internalServerError;
    throw _DownloadException(
      'The model server returned HTTP ${response.statusCode}.',
      retryable: retryable,
    );
  }

  Future<void> _promotePartialFile(
    File partFile,
    File modelFile,
    int expectedBytes,
  ) async {
    final actualBytes = await partFile.length();
    if (actualBytes != expectedBytes) {
      throw const _DownloadException(
        'The model download ended before all bytes arrived.',
        retryable: true,
      );
    }

    if (await modelFile.exists()) await modelFile.delete();
    // Rename only after the size check so the installer never sees a partial file.
    await partFile.rename(modelFile.path);
  }

  bool _isRetryable(Object error) {
    if (error is _DownloadException) return error.retryable;
    return error is SocketException ||
        error is HttpException ||
        error is http.ClientException ||
        error is TimeoutException;
  }

  Future<void> retry() async {
    if (status.value.phase != ModelDownloadPhase.failed) return;
    await _runOperation();
  }

  Future<void> _installDownloadedModel(String path) {
    return _installFuture ??= _doInstallDownloadedModel(path).whenComplete(() {
      _installFuture = null;
    });
  }

  Future<void> _doInstallDownloadedModel(String path) async {
    _setStatus(ModelDownloadPhase.installing, progress: 1);
    try {
      final file = File(path);
      final expectedBytes = _variant.file!.sizeBytes;
      if (!await file.exists() || await file.length() != expectedBytes) {
        throw StateError('The downloaded model file is incomplete.');
      }

      // Install the verified file into Flutter Edge AI's model store.
      await FlutterEdgeAi.installModel(
        modelType: _variant.modelType,
        fileType: _variant.fileType,
      ).fromFile(file.path).install();

      // FileSource is kept as the active model path, so retain this staged file.
      _setStatus(ModelDownloadPhase.complete, progress: 1);
    } catch (error) {
      _setStatus(
        ModelDownloadPhase.failed,
        progress: 1,
        error: 'Could not install the downloaded Gemma model: $error',
      );
    }
  }

  Future<File> _stagedModelFile() async {
    final directory = await getApplicationSupportDirectory();
    return File(
      '${directory.path}/$_downloadDirectory/${_variant.file!.installFilename}',
    );
  }

  Future<bool> _isCompleteModelFile(File file) async {
    return await file.exists() &&
        await file.length() == _variant.file!.sizeBytes;
  }

  void _setStatus(
    ModelDownloadPhase phase, {
    double progress = 0,
    String? error,
  }) {
    status.value = ModelDownloadSnapshot(
      phase: phase,
      progress: progress.isFinite ? progress.clamp(0, 1).toDouble() : 0,
      error: error,
    );
  }
}

class _DownloadException implements Exception {
  const _DownloadException(this.message, {required this.retryable});

  final String message;
  final bool retryable;

  @override
  String toString() => message;
}
