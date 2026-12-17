import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

class RouterOsException implements Exception {
  final String message;
  RouterOsException(this.message);
  @override
  String toString() => message;
}

/// Pure-Dart MikroTik RouterOS Binary API Client (Port 8728 TCP / 8729 TLS).
/// Supports BOTH:
/// - RouterOS v6.43+ and RouterOS v7 (plain login)
/// - Legacy RouterOS v6 < 6.43 (MD5 challenge-response login)
class RouterOsApiClient {
  Socket? _socket;
  StreamSubscription<Uint8List>? _sub;
  final List<int> _buffer = [];
  Completer<void>? _dataAvailable;
  Future<void> _lock = Future.value();
  bool _connected = false;

  bool get isConnected => _connected && _socket != null;

  Future<void> connect({
    required String host,
    int port = 8728,
    required String username,
    String password = '',
    bool useTls = false,
    bool forceLegacyLogin = false,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    await disconnect();

    try {
      if (useTls) {
        _socket = await SecureSocket.connect(
          host,
          port,
          timeout: timeout,
          onBadCertificate: (_) => true, // Allow router self-signed API-SSL certs
        );
      } else {
        _socket = await Socket.connect(host, port, timeout: timeout);
      }
      _socket!.setOption(SocketOption.tcpNoDelay, true);
    } on SocketException catch (e) {
      throw RouterOsException('تعذر الاتصال بـ $host:$port — ${e.message}');
    } on TimeoutException {
      throw RouterOsException('انتهت مهلة الاتصال بـ $host:$port');
    }

    _connected = true;
    _buffer.clear();
    _sub = _socket!.listen(
      (chunk) {
        _buffer.addAll(chunk);
        if (_dataAvailable != null && !_dataAvailable!.isCompleted) {
          _dataAvailable!.complete();
        }
      },
      onError: (err) {
        _connected = false;
        if (_dataAvailable != null && !_dataAvailable!.isCompleted) {
          _dataAvailable!.completeError(RouterOsException('خطأ في الاتصال: $err'));
        }
      },
      onDone: () {
        _connected = false;
        if (_dataAvailable != null && !_dataAvailable!.isCompleted) {
          _dataAvailable!.completeError(RouterOsException('تم قطع الاتصال من قِبل الراوتر'));
        }
      },
      cancelOnError: false,
    );

    if (forceLegacyLogin) {
      await _loginLegacy(username, password);
      return;
    }

    // Modern login (RouterOS v6.43+ and v7)
    try {
      final res = await sendCommand([
        '/login',
        '=name=$username',
        '=password=$password',
      ]);
      // If router returns a challenge token (=ret=...), complete legacy MD5 login automatically
      if (res.isNotEmpty && res.first.containsKey('ret') && (res.first['ret'] ?? '').length == 32) {
        await _loginWithChallenge(username, password, res.first['ret']!);
      }
    } on RouterOsException {
      // Fallback for older v6 (< 6.43)
      await _loginLegacy(username, password);
    }
  }

  Future<void> _loginLegacy(String username, String password) async {
    final initRes = await sendCommand(['/login']);
    if (initRes.isEmpty || !initRes.first.containsKey('ret')) {
      throw RouterOsException('فشل الحصول على رمز التحدي (Challenge) للنسخة القديمة من RouterOS');
    }
    await _loginWithChallenge(username, password, initRes.first['ret']!);
  }

  Future<void> _loginWithChallenge(String username, String password, String hexChallenge) async {
    final challengeBytes = _hexToBytes(hexChallenge);
    final payload = <int>[0, ...utf8.encode(password), ...challengeBytes];
    final digest = md5.convert(payload).toString();
    await sendCommand([
      '/login',
      '=name=$username',
      '=response=00$digest',
    ]);
  }

  Future<void> disconnect() async {
    _connected = false;
    try {
      await _sub?.cancel();
    } catch (_) {}
    _sub = null;
    try {
      await _socket?.close();
      _socket?.destroy();
    } catch (_) {}
    _socket = null;
    _buffer.clear();
  }

  /// Sends a single RouterOS API sentence and returns all `!re` maps.
  /// Throws [RouterOsException] on `!trap` or `!fatal`.
  Future<List<Map<String, String>>> sendCommand(
    List<String> words, {
    Duration timeout = const Duration(seconds: 12),
  }) {
    // Serialize commands on the single TCP stream
    final completer = Completer<List<Map<String, String>>>();
    _lock = _lock.then((_) async {
      try {
        final result = await _sendCommandInternal(words, timeout);
        completer.complete(result);
      } catch (e) {
        completer.completeError(e);
      }
    });
    return completer.future;
  }

  Future<List<Map<String, String>>> _sendCommandInternal(
    List<String> words,
    Duration timeout,
  ) async {
    if (!isConnected) {
      throw RouterOsException('غير متصل بالراوتر');
    }

    final bytes = BytesBuilder();
    for (final w in words) {
      final encoded = utf8.encode(w);
      bytes.add(_encodeLength(encoded.length));
      bytes.add(encoded);
    }
    bytes.addByte(0); // End of sentence
    _socket!.add(bytes.toBytes());
    await _socket!.flush();

    final results = <Map<String, String>>[];
    String? lastTrap;

    while (true) {
      final sentence = await _readSentence(timeout);
      if (sentence.isEmpty) continue;

      final type = sentence.first;
      final attrs = <String, String>{};
      for (var i = 1; i < sentence.length; i++) {
        final w = sentence[i];
        if (w.startsWith('=')) {
          final eqIdx = w.indexOf('=', 1);
          if (eqIdx > 0) {
            final key = w.substring(1, eqIdx);
            final val = w.substring(eqIdx + 1);
            attrs[key] = val;
          }
        }
      }

      if (type == '!re') {
        results.add(attrs);
      } else if (type == '!trap') {
        lastTrap = attrs['message'] ?? 'خطأ من الراوتر (!trap)';
      } else if (type == '!fatal') {
        await disconnect();
        throw RouterOsException(attrs['message'] ?? 'خطأ حرج من الراوتر (!fatal)');
      } else if (type == '!done') {
        if (attrs.isNotEmpty) {
          results.add(attrs);
        }
        if (lastTrap != null) {
          throw RouterOsException(lastTrap);
        }
        return results;
      }
    }
  }

  Future<void> _ensureBytes(int count, Duration timeout) async {
    final deadline = DateTime.now().add(timeout);
    while (_buffer.length < count) {
      if (!_connected) {
        throw RouterOsException('تم قطع الاتصال بالراوتر');
      }
      final remaining = deadline.difference(DateTime.now());
      if (remaining.isNegative) {
        throw RouterOsException('انتهت مهلة انتظار رد الراوتر');
      }
      _dataAvailable = Completer<void>();
      await _dataAvailable!.future.timeout(remaining, onTimeout: () {
        throw RouterOsException('انتهت مهلة انتظار رد الراوتر');
      });
    }
  }

  Future<int> _readByte(Duration timeout) async {
    await _ensureBytes(1, timeout);
    return _buffer.removeAt(0);
  }

  Future<int> _readLength(Duration timeout) async {
    final b1 = await _readByte(timeout);
    if ((b1 & 0x80) == 0) {
      return b1;
    } else if ((b1 & 0xC0) == 0x80) {
      final b2 = await _readByte(timeout);
      return ((b1 & ~0xC0) << 8) | b2;
    } else if ((b1 & 0xE0) == 0xC0) {
      final b2 = await _readByte(timeout);
      final b3 = await _readByte(timeout);
      return ((b1 & ~0xE0) << 16) | (b2 << 8) | b3;
    } else if ((b1 & 0xF0) == 0xE0) {
      final b2 = await _readByte(timeout);
      final b3 = await _readByte(timeout);
      final b4 = await _readByte(timeout);
      return ((b1 & ~0xF0) << 24) | (b2 << 16) | (b3 << 8) | b4;
    } else if (b1 == 0xF0) {
      final b2 = await _readByte(timeout);
      final b3 = await _readByte(timeout);
      final b4 = await _readByte(timeout);
      final b5 = await _readByte(timeout);
      return (b2 << 24) | (b3 << 16) | (b4 << 8) | b5;
    }
    throw RouterOsException('تنسيق طول غير صالح من بروتوكول RouterOS');
  }

  Future<List<String>> _readSentence(Duration timeout) async {
    final words = <String>[];
    while (true) {
      final len = await _readLength(timeout);
      if (len == 0) return words;
      await _ensureBytes(len, timeout);
      final wordBytes = _buffer.sublist(0, len);
      _buffer.removeRange(0, len);
      words.add(utf8.decode(wordBytes, allowMalformed: true));
    }
  }

  static List<int> _encodeLength(int len) {
    if (len < 0x80) {
      return [len];
    } else if (len < 0x4000) {
      final v = len | 0x8000;
      return [(v >> 8) & 0xFF, v & 0xFF];
    } else if (len < 0x200000) {
      final v = len | 0xC00000;
      return [(v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];
    } else if (len < 0x10000000) {
      final v = len | 0xE0000000;
      return [(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];
    } else {
      return [0xF0, (len >> 24) & 0xFF, (len >> 16) & 0xFF, (len >> 8) & 0xFF, len & 0xFF];
    }
  }

  static List<int> _hexToBytes(String hex) {
    final result = <int>[];
    for (var i = 0; i < hex.length; i += 2) {
      result.add(int.parse(hex.substring(i, i + 2), radix: 16));
    }
    return result;
  }
}
