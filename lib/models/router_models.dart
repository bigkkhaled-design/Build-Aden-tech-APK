class SavedRouter {
  final String id;
  final String host;
  final int port;
  final String username;
  final String password;
  final String note;
  final bool useTls;
  final bool legacyLogin;

  const SavedRouter({
    required this.id,
    required this.host,
    this.port = 8728,
    required this.username,
    this.password = '',
    this.note = '',
    this.useTls = false,
    this.legacyLogin = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'host': host,
        'port': port,
        'username': username,
        'password': password,
        'note': note,
        'useTls': useTls,
        'legacyLogin': legacyLogin,
      };

  factory SavedRouter.fromJson(Map<String, dynamic> json) => SavedRouter(
        id: json['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
        host: json['host'] as String? ?? '',
        port: (json['port'] as num?)?.toInt() ?? 8728,
        username: json['username'] as String? ?? 'admin',
        password: json['password'] as String? ?? '',
        note: json['note'] as String? ?? '',
        useTls: json['useTls'] as bool? ?? false,
        legacyLogin: json['legacyLogin'] as bool? ?? false,
      );
}

class RouterSessionInfo {
  final String host;
  final int port;
  final String username;
  final bool useTls;
  String identity;
  String version;
  String boardName;
  String architecture;
  int majorVersion;

  RouterSessionInfo({
    required this.host,
    required this.port,
    required this.username,
    required this.useTls,
    this.identity = 'MikroTik',
    this.version = '',
    this.boardName = '',
    this.architecture = '',
    this.majorVersion = 7,
  });

  bool get isV7 => majorVersion >= 7;
}
