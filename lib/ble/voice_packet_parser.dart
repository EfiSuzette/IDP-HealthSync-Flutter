import 'dart:convert';

class VoiceMessage {
  final String text;
  const VoiceMessage(this.text);

  /// "Done" marks the end of a voice session.
  bool get isDone => text == 'Done';
}

/// One notification = one complete UTF-8 text value (never combined).
/// Returns null for empty text.
VoiceMessage? parseVoiceMessage(List<int> data) {
  final text = utf8.decode(data).trim(); // throws FormatException if invalid UTF-8
  if (text.isEmpty) return null;
  return VoiceMessage(text);
}