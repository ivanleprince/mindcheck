// lib/models/user.dart
class AppUser {
  final int? id;
  final String? username;
  final String? email;
  final String? token;
  final int? streak;

  AppUser({
    this.id,
    this.username,
    this.email,
    this.token,
    this.streak,
  });

  // This "factory" constructor turns the Django JSON into a Flutter Object
  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['user_id'], // Matches 'user_id' from our Django login view
      username: json['username'],
      email: json['email'],
      token: json['token'], // Crucial for future API calls
      streak: json['streak'] ?? 0, // Matches the streak we added to the backend
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'email': email,
        'token': token,
        'streak': streak,
      };
}