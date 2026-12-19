class Safety {
  Safety.fromJson(Map<String, dynamic> j)
    : title = (j['title'] ?? '').toString(),
      detail = (j['detail'] ?? '').toString(),
      isIssue = j['issue'] == true || j['severity'] == 'high';
  final String title;
  final String detail;
  final bool isIssue;
}
