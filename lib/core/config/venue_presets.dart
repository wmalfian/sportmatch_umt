/// Preset popular sports venues across Malaysia for quick match hosting.
class VenuePreset {
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  const VenuePreset({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });
}

class VenuePresets {
  static const List<VenuePreset> presets = [
    VenuePreset(
      name: 'Axiata / Bukit Jalil',
      address: 'National Sports Complex, Bukit Jalil, Kuala Lumpur',
      latitude: 3.0547,
      longitude: 101.6912,
    ),
    VenuePreset(
      name: 'PJ Sports Arena',
      address: 'Jalan Utara, Petaling Jaya, Selangor',
      latitude: 3.1073,
      longitude: 101.6442,
    ),
    VenuePreset(
      name: 'Larkin Sports Complex',
      address: 'Jalan Datin Halimah, Larkin, Johor Bahru, Johor',
      latitude: 1.4945,
      longitude: 103.7518,
    ),
    VenuePreset(
      name: 'Setia Badminton Academy',
      address: 'Setia Alam, Shah Alam, Selangor',
      latitude: 3.1058,
      longitude: 101.4547,
    ),
    VenuePreset(
      name: 'Penang Spice Arena',
      address: 'Bayan Lepas, Pulau Pinang',
      latitude: 5.3278,
      longitude: 100.2797,
    ),
  ];
}
