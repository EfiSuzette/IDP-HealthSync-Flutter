import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart';

/// Captures 16 kHz mono audio and transcribes it locally with Moonshine Tiny.
class MoonshineVoiceService {
  static const _assetRoot = 'assets/models/moonshine';
  static const _modelFiles = [
    'encoder_model.ort',
    'decoder_model_merged.ort',
    'tokens.txt',
  ];

  final AudioRecorder _recorder = AudioRecorder();
  final BytesBuilder _audioBytes = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _audioSubscription;
  Future<void>? _initializing;
  OfflineRecognizer? _recognizer;
  bool _recording = false;

  bool get isRecording => _recording;

  Future<void> startRecording() async {
    final initialization = _initializing ??= _initialize();
    try {
      await initialization;
    } catch (_) {
      // Let a later mic tap retry if initialization was interrupted.
      _initializing = null;
      rethrow;
    }
    if (!await _recorder.hasPermission()) {
      throw StateError('Microphone permission was not granted.');
    }

    _audioBytes.clear();
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );
    _audioSubscription = stream.listen(_audioBytes.add);
    _recording = true;
  }

  Future<String> stopRecordingAndTranscribe() async {
    if (!_recording) return '';

    await _recorder.stop();
    await _audioSubscription?.cancel();
    _audioSubscription = null;
    _recording = false;

    final bytes = _audioBytes.takeBytes();
    if (bytes.length < 2) return '';

    final sampleCount = bytes.length ~/ 2;
    final samples = Float32List(sampleCount);
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i < sampleCount; i++) {
      // Convert signed little-endian PCM16 samples to sherpa's normalized floats.
      samples[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
    }

    final recognizer = _recognizer!;
    final stream = recognizer.createStream();
    try {
      stream.acceptWaveform(samples: samples, sampleRate: 16000);
      recognizer.decode(stream);
      return recognizer.getResult(stream).text.trim();
    } finally {
      stream.free();
    }
  }

  Future<void> _initialize() async {
    await initBindingsAsync();
    final supportDirectory = await getApplicationSupportDirectory();
    final modelDirectory = Directory(
      '${supportDirectory.path}/moonshine-tiny-en',
    );
    await modelDirectory.create(recursive: true);

    // Keep copied model files across launches; no model download is needed.
    final paths = <String, String>{};
    for (final name in _modelFiles) {
      final destination = File('${modelDirectory.path}/$name');
      if (!await destination.exists() || await destination.length() == 0) {
        final data = await rootBundle.load('$_assetRoot/$name');
        final temporary = File('${destination.path}.tmp');
        await temporary.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
        if (await destination.exists()) await destination.delete();
        await temporary.rename(destination.path);
      }
      paths[name] = destination.path;
    }

    final model = OfflineModelConfig(
      moonshine: OfflineMoonshineModelConfig(
        encoder: paths['encoder_model.ort']!,
        mergedDecoder: paths['decoder_model_merged.ort']!,
      ),
      tokens: paths['tokens.txt']!,
      modelType: 'moonshine',
      numThreads: 2,
      debug: false,
    );
    _recognizer = await OfflineRecognizer.createAsync(
      OfflineRecognizerConfig(model: model),
    );
  }

  Future<void> dispose() async {
    if (_recording) await _recorder.stop();
    await _audioSubscription?.cancel();
    await _recorder.dispose();
    _recognizer?.free();
    _recognizer = null;
  }
}
