/// Maps sport names to their corresponding local asset image paths and
/// centralizes shared sport, skill level, and environment options.
class SportAssets {
  static const List<String> sports = [
    'Futsal',
    'Football',
    'Badminton',
    'Basketball',
    'Ping Pong',
    'Rugby',
    'Chess',
    'Hockey',
    'Tennis',
    'Others',
  ];

  static const List<String> skillLevels = [
    'Casual',
    'Beginner',
    'Competitive',
  ];

  static const List<String> environments = [
    'Outdoor',
    'Indoor',
    'Online',
  ];

  static const List<String> userGenders = [
    'Male',
    'Female',
  ];

  static const List<String> matchGenderOptions = [
    'Any',
    'Male Only',
    'Female Only',
  ];

  static String getAsset(String sport) {
    switch (sport.toLowerCase()) {
      case 'futsal':
      case 'football':
      case 'soccer':
        return 'assets/images/football.png';
      case 'badminton':
        return 'assets/images/badminton.png';
      case 'basketball':
        return 'assets/images/basketball.png';
      case 'chess':
        return 'assets/images/chess.png';
      case 'hockey':
        return 'assets/images/hockey.png';
      case 'rugby':
        return 'assets/images/rugby.png';
      case 'ping pong':
      case 'table tennis':
        return 'assets/images/pingpong.png';
      case 'tennis':
        return 'assets/images/tennis.png';
      default:
        return 'assets/images/others.png';
    }
  }
}
