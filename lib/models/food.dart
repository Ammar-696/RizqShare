typedef Data = Map<String, dynamic>;
const categories = ['Meals', 'Bakery', 'Produce', 'Packaged'];
const tags = [
  'Halal',
  'Vegetarian',
  'Contains nuts',
  'Contains dairy',
  'Contains gluten',
];
int get now => DateTime.now().millisecondsSinceEpoch;

class Food {
  final Data data;
  Food(this.data);
  String get id => data['id'];
  String get name => data['name'];
  String get owner => data['owner'];
  String? get recipient => data['recipient'];
  int get end => data['end'];
  int get count => data['count'];
  double get lat => data['lat'].toDouble();
  double get lng => data['lng'].toDouble();
  String get status => data['status'] == 'Completed'
      ? 'Completed'
      : end <= now
      ? 'Expired'
      : data['status'];
  String get remaining {
    if (status == 'Completed' || status == 'Expired') return status;
    final m = ((end - now) / 60000).ceil();
    return m >= 60 ? '${m ~/ 60}h ${m % 60}m left' : '${m}m left';
  }

  bool matches(
    String query,
    String category,
    String tag,
    int hours,
    double distance,
    int radius,
  ) {
    return status == 'Available' &&
        name.toLowerCase().contains(query.trim().toLowerCase()) &&
        (category == 'All' || category == data['category']) &&
        (tag == 'All' || data['tags'].contains(tag)) &&
        (hours == 0 || end - now <= hours * 3600000) &&
        (radius == 0 || distance <= radius);
  }
}
