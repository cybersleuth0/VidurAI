import 'json_helpers.dart';

class Issue {
  Issue.fromJson(Map<String, dynamic> j)
    : type = (j['type'] ?? 'missing').toString(),
      severity = (j['severity'] ?? 'medium').toString(),
      title = (j['title'] ?? '').toString(),
      detail = (j['detail'] ?? '').toString(),
      citation = j['citation']?.toString(),
      sources = jsonStrings(j['sources']);
  final String type; // missing | conflict | inconsistent
  final String severity;
  final String title;
  final String detail;
  final String? citation;
  final List<String> sources;
}
