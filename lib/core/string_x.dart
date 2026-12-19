/// Display guard for API/Gemini text: null, "null" and "" are all "no value".
extension StringX on String? {
  bool get isUsable => this != null && this!.isNotEmpty && this != 'null';

  String orPlaceholder([String placeholder = '-']) =>
      isUsable ? this! : placeholder;
}
