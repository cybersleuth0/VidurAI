// ProductReport contract (CONTEXT.md 8.1). Every value may be null; the UI shows "Not given" for a null fact value.
import 'json_helpers.dart';
import 'claim.dart';
import 'fact.dart';
import 'issue.dart';
import 'safety.dart';

class ProductReport {
  ProductReport.fromJson(Map<String, dynamic> j)
    : id = j['id']?.toString(),
      name = (j['name'] ?? 'This product').toString(),
      category = j['category']?.toString(),
      sourceLabels = jsonMaps(
        j['sources'],
      ).map((s) => (s['label'] ?? '').toString()).toList(),
      verdict = ['ok', 'careful', 'problem'].contains(j['verdict'])
          ? j['verdict'] as String
          : 'careful',
      score = ((j['score'] as num?) ?? 0).round().clamp(0, 100),
      summary = jsonStrings(j['summary']),
      facts = jsonMaps(j['facts']).map(Fact.fromJson).toList(),
      issues = jsonMaps(j['issues']).map(Issue.fromJson).toList(),
      claims = jsonMaps(j['claims']).map(Claim.fromJson).toList(),
      safety = jsonMaps(j['safety']).map(Safety.fromJson).toList(),
      webSources = jsonMaps(j['web_sources']),
      searchQueries = jsonStrings(j['search_queries']);
  final String? id;
  final String name;
  final String? category;
  final List<String> sourceLabels;
  final String verdict; // ok | careful | problem
  final int score;
  final List<String> summary;
  final List<Fact> facts;
  final List<Issue> issues;
  final List<Claim> claims;
  final List<Safety> safety;
  final List<Map<String, dynamic>>
  webSources; // {title, uri} from Google Search grounding
  final List<String> searchQueries;
}
