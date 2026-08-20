class OfficeLocation {
  final int id;
  final String namaLokasi;
  final double latitude;
  final double longitude;
  final double radius;
  final bool isPrimary;

  OfficeLocation({
    required this.id,
    required this.namaLokasi,
    required this.latitude,
    required this.longitude,
    required this.radius,
    required this.isPrimary,
  });

  factory OfficeLocation.fromJson(Map<String, dynamic> json) {
    return OfficeLocation(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      namaLokasi: json['nama_lokasi'] ?? '',
      latitude: json['latitude'] is double
          ? json['latitude']
          : double.parse(json['latitude'].toString()),
      longitude: json['longitude'] is double
          ? json['longitude']
          : double.parse(json['longitude'].toString()),
      radius: json['radius'] is double
          ? json['radius']
          : double.parse(json['radius'].toString()),
      isPrimary: json['is_primary'] ?? false,
    );
  }
}
