class Medicine {
  int? id; // nullable, will be assigned by Supabase
  final String name;
  final String dose;
  final String frequency;
  final int days;
  final String phone;

  Medicine({
    this.id,
    required this.name,
    required this.dose,
    required this.frequency,
    required this.days,
    required this.phone,
  });

  // Convert Medicine object to Map for Supabase
  Map<String, dynamic> toMap() {
    final Map<String, dynamic> map = {
      'name': name,
      'dose': dose,
      'frequency': frequency,
      'days': days,
      'phone': phone,
    };

    if (id != null) {
      map['id'] = id; // works correctly now
    }

    return map;
  }

  // Convert Map from Supabase to Medicine object
  factory Medicine.fromMap(Map<String, dynamic> map) {
    return Medicine(
      id: map['id'] is int
          ? map['id']
          : int.tryParse(map['id'].toString()), // ensures int for web
      name: map['name'] ?? '',
      dose: map['dose'] ?? '',
      frequency: map['frequency'] ?? '',
      days: map['days'] is int
          ? map['days']
          : int.tryParse(map['days'].toString()) ?? 0,
      phone: map['phone'] ?? '',
    );
  }

  // Create a temporary Medicine with a local ID for immediate display
  factory Medicine.temp({
    required String name,
    required String dose,
    required String frequency,
    required int days,
    required String phone,
  }) {
    return Medicine(
      id: DateTime.now().millisecondsSinceEpoch, // temp local ID
      name: name,
      dose: dose,
      frequency: frequency,
      days: days,
      phone: phone,
    );
  }
}