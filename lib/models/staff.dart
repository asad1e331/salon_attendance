class Staff {
  const Staff({required this.id, required this.name, required this.role});

  factory Staff.fromJson(Map<String, dynamic> json) => Staff(
        id: json['id'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'role': role};

  final String id;
  final String name;
  final String role;
}
