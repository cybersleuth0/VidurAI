class Claim {
  Claim.fromJson(Map<String, dynamic> j)
    : text = (j['text'] ?? '').toString(),
      tag = (j['tag'] ?? 'unproven').toString(),
      reason = j['reason']?.toString(),
      citation = j['citation']?.toString();
  final String text;
  final String tag; // proven | contradicted | unproven | missing
  final String? reason;
  final String? citation;
}
