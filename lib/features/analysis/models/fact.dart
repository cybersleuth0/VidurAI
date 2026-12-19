import 'json_helpers.dart';

class Fact {
  Fact.fromJson(Map<String, dynamic> j)
    : label = (j['label'] ?? j['key'] ?? '').toString(),
      value = j['value']?.toString(),
      sources = jsonStrings(j['sources']),
      status = (j['status'] ?? 'ok').toString();
  final String label;
  final String? value;
  final List<String> sources;
  final String status; // ok | missing | conflict | inconsistent
}
