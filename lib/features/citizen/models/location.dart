class Location {
  const Location({
    required this.formattedAddress,
    required this.latitude,
    required this.longitude,
    required this.locality,
    required this.administrativeArea,
    required this.country,
    this.landmark,
    this.assembly,
  });

  final String formattedAddress;
  final double latitude;
  final double longitude;
  final String locality;
  final String administrativeArea;
  final String country;
  final String? landmark;

  /// The assembly this place belongs to, as the server answered: a name, ''
  /// when no assembly covers it, or null while it isn't known.
  final String? assembly;

  Location withAssembly(String assembly) => Location(
    formattedAddress: formattedAddress,
    latitude: latitude,
    longitude: longitude,
    locality: locality,
    administrativeArea: administrativeArea,
    country: country,
    landmark: landmark,
    assembly: assembly,
  );

  bool get hasReadableAddress => formattedAddress.trim().isNotEmpty;
}
