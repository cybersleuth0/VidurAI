// Tolerant JSON readers shared by the report models.

List<Map<String, dynamic>> jsonMaps(Object? v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : const [];

List<String> jsonStrings(Object? v) => v is List
    ? v.whereType<Object>().map((e) => e.toString()).toList()
    : const [];
