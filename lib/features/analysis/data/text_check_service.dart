import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Thrown when an image has too little text to be a product label.
class NoLabelTextException implements Exception {
  const NoLabelTextException();
  @override
  String toString() => 'No label text found in the image.';
}

/// On-device (ML Kit, Latin) text check, run before any image goes to Gemini.
class TextCheckService {
  const TextCheckService();

  /// Number of non-space characters recognised in [bytes].
  Future<int> countTextChars(Uint8List bytes) async {
    // ML Kit's InputImage needs a file path, so round-trip through a temp file.
    final file = File(
      '${Directory.systemTemp.path}/textcheck_${DateTime.now().microsecondsSinceEpoch}',
    );
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      await file.writeAsBytes(bytes);
      final result = await recognizer.processImage(
        InputImage.fromFilePath(file.path),
      );
      return result.text.replaceAll(RegExp(r'\s'), '').length;
    } finally {
      await recognizer.close();
      if (file.existsSync()) await file.delete();
    }
  }
}
