import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'messages.dart';
import 'theme.dart';

/// THE BACKEND CONNECTION
///
/// Every call in the `modules/<module>/<module>_api.dart` files goes through
/// this class. It works in two modes, chosen when the app is built:
///
///  * demo (default): no server. [request] returns the sample value, so every
///    screen shows the sample data the screens were designed with.
///  * live (`--dart-define=LIVE=true`): real HTTP calls to the FastAPI backend
///    at [base] (`--dart-define=API_BASE_URL=…`, default the local machine).
///
/// Paths follow docs/contracts (base path /api/v1).
class Backend {
  /// true = talk to the real server.
  static const bool live = bool.fromEnvironment('LIVE');

  /// Development password of the seeded accounts; when set, the log-in screen
  /// offers them as one-tap accounts (never set in a production build).
  static const String seedPassword = String.fromEnvironment('SEED_PASSWORD');

  static const String _defaultBase =
      String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000/api/v1');

  /// The server address. Can be changed on the log-in screen ("Server").
  static String base = _defaultBase;

  /// Kept only for the old placeholder log line.
  static const String baseUrl = '/api/v1';

  static String? token;

  /// The logged-in account (GET /me), or null.
  static Map<String, dynamic>? me;

  /// Goes up after every successful change, so open screens load again.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  /// Called when the server says the session ended (401 / suspended).
  static void Function()? onSessionEnded;

  static http.Client client = http.Client();

  static final _rnd = Random.secure();

  /// A new id for "create" calls (GR-08: a repeat returns the same record).
  static String newId() {
    String hex(int n) => List.generate(n, (_) => _rnd.nextInt(16).toRadixString(16)).join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-a${hex(3)}-${hex(12)}';
  }

  // ----- session -----------------------------------------------------------

  static const _secure = FlutterSecureStorage();
  static bool _remembersLanguage = false;

  static Future<void> restore() async {
    if (!live) return;
    try {
      final p = await SharedPreferences.getInstance();
      base = p.getString('api_base') ?? _defaultBase;
      // FR-BIA-03: the language is remembered on the device.
      final lang = p.getString('lang');
      if (lang == 'ar' || lang == 'en') appLocale.value = Locale(lang!);
      if (!_remembersLanguage) {
        _remembersLanguage = true;
        appLocale.addListener(() async {
          try {
            (await SharedPreferences.getInstance()).setString('lang', appLocale.value.languageCode);
          } catch (_) {}
        });
      }
      token = await _secure.read(key: 'token');
      final old = p.getString('token'); // versions before the audit kept it in plain settings
      if (old != null) {
        token ??= old;
        await _secure.write(key: 'token', value: token);
        await p.remove('token');
      }
      if (token != null) {
        try {
          me = (await call('GET', '/me'))['account'] as Map<String, dynamic>;
        } on ApiError {
          token = null;
          me = null;
        }
      }
    } catch (_) {/* no storage: start logged out */}
  }

  static Future<void> setBase(String v) async {
    base = v.trim().replaceAll(RegExp(r'/+$'), '');
    try {
      (await SharedPreferences.getInstance()).setString('api_base', base);
    } catch (_) {}
  }

  static Future<void> setSession(String? t, Map<String, dynamic>? account) async {
    token = t;
    me = account;
    try {
      // NFR-SEC-07: the token lives in the device's secure storage (Keystore / Keychain)
      t == null ? await _secure.delete(key: 'token') : await _secure.write(key: 'token', value: t);
    } catch (_) {}
  }

  static Future<void> refreshMe() async {
    me = (await call('GET', '/me'))['account'] as Map<String, dynamic>;
  }

  static String get myName => (me?['name'] ?? '') as String;
  static bool get independent => me?['kind'] == 'INDEPENDENT';

  // ----- calls --------------------------------------------------------------

  /// The one entry point of the `*_api.dart` files.
  /// Demo: returns [sample]. Live: sends the call; [parse] turns the answer
  /// into the result (without it the answer is ignored and [sample] returned).
  static Future<T> request<T>(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, String?>? query,
    required T sample,
    T Function(dynamic json)? parse,
  }) async {
    if (!live) {
      debugPrint('[backend demo] $method $baseUrl$path ${body ?? ''}');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return sample;
    }
    final json = await call(method, path, body: body, query: query);
    return parse == null ? sample : parse(json);
  }

  static Uri _uri(String path, [Map<String, String?>? query]) {
    final q = <String, String>{
      for (final e in (query ?? {}).entries)
        if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
    };
    final u = Uri.parse('$base$path');
    return q.isEmpty ? u : u.replace(queryParameters: q);
  }

  static Map<String, String> get _auth => {if (token != null) 'Authorization': 'Bearer $token'};

  /// A live JSON call. Throws [ApiError].
  static Future<dynamic> call(String method, String path, {Object? body, Map<String, String?>? query}) async {
    final req = http.Request(method, _uri(path, query));
    req.headers.addAll(_auth);
    if (body != null) {
      req.headers['Content-Type'] = 'application/json; charset=utf-8';
      req.body = jsonEncode(body);
    }
    return _send(req, method);
  }

  /// A live multipart call (registration, documents, logos, photos).
  static Future<dynamic> upload(String method, String path,
      {Map<String, String> fields = const {}, String? fileField, List<int>? bytes, String? filename}) async {
    final req = http.MultipartRequest(method, _uri(path));
    req.headers.addAll(_auth);
    req.fields.addAll(fields);
    if (fileField != null && bytes != null) {
      req.files.add(http.MultipartFile.fromBytes(fileField, bytes, filename: filename ?? 'file'));
    }
    return _send(req, method);
  }

  /// A file from the server (logo, photo, document, report).
  static Future<List<int>> download(String path) async {
    final url = path.startsWith('/api/v1') ? '${base.replaceAll(RegExp(r'/api/v1$'), '')}$path' : '$base$path';
    try {
      final r = await client.get(Uri.parse(url), headers: _auth).timeout(const Duration(seconds: 30));
      if (r.statusCode >= 400) throw _error(r.statusCode, r.body);
      return r.bodyBytes;
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(0, 'NETWORK_ERROR');
    }
  }

  static Future<dynamic> _send(http.BaseRequest req, String method) async {
    http.Response r;
    try {
      r = await http.Response.fromStream(await client.send(req).timeout(const Duration(seconds: 30)));
    } catch (_) {
      throw ApiError(0, 'NETWORK_ERROR');
    }
    if (r.statusCode >= 400) {
      final e = _error(r.statusCode, r.body);
      if (token != null && (r.statusCode == 401 || e.code == 'ACCOUNT_SUSPENDED' || e.code == 'ACCOUNT_DEACTIVATED')) {
        await setSession(null, null);
        onSessionEnded?.call();
      }
      throw e;
    }
    if (method != 'GET') changes.value++;
    if (r.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  static ApiError _error(int status, String body) {
    try {
      final e = (jsonDecode(body) as Map)['error'] as Map;
      return ApiError(status, '${e['code']}', json: e.cast<String, dynamic>());
    } catch (_) {
      return ApiError(status, status >= 500 ? 'SERVER_ERROR' : 'UNKNOWN');
    }
  }
}

/// An error answer of the backend: {"error": {"code", "fields": [{"field","code"}] …}}.
class ApiError implements Exception {
  final int status;
  final String code;
  final Map<String, dynamic> json;
  ApiError(this.status, this.code, {this.json = const {}});

  List<(String, String)> get fields => [
        for (final f in (json['fields'] as List? ?? const [])) ('${(f as Map)['field']}', '${f['code']}'),
      ];

  /// The field code for [field], or null.
  String? fieldCode(String field) {
    for (final f in fields) {
      if (f.$1 == field) return f.$2;
    }
    return null;
  }

  @override
  String toString() => 'ApiError($status $code ${fields.isEmpty ? '' : fields})';
}

/// The message for an error, in the app language.
String errorText(BuildContext c, Object e) {
  if (e is! ApiError) return tr(c, 'Something went wrong. Please try again.', 'حدث خطأ. حاول مرة أخرى.');
  final t = errorTexts[e.code] ?? errorTexts['SERVER_ERROR']!;
  var s = tr(c, t.$1, t.$2);
  if (e.code == 'VALIDATION_ERROR' && e.fields.isNotEmpty) {
    final parts = [
      for (final f in e.fields.take(3))
        '${f.$1.replaceAll('_', ' ')}: ${fieldText(c, f.$2)}',
    ];
    s = parts.join('\n');
  }
  return s;
}

String fieldText(BuildContext c, String code) {
  final t = fieldTexts[code] ?? errorTexts[code] ?? fieldTexts['INVALID_FORMAT']!;
  return tr(c, t.$1, t.$2);
}

/// Runs an action that calls the backend. Shows the error as a message and
/// returns false when it fails.
Future<bool> attempt(BuildContext c, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } on ApiError catch (e) {
    if (c.mounted) snack(c, errorText(c, e));
    return false;
  }
}

/// Loading for a screen's State. Demo: nothing happens, the screen shows its
/// sample data. Live: [fetch] runs at the start and again after every change.
mixin LiveLoad<T extends StatefulWidget> on State<T> {
  bool loading = Backend.live;
  Object? loadError;
  int _seq = 0;

  /// Read from the server and keep the result in fields. Only called when live.
  Future<void> fetch();

  @override
  void initState() {
    super.initState();
    if (Backend.live) {
      Backend.changes.addListener(reload);
      reload();
    }
  }

  @override
  void dispose() {
    if (Backend.live) Backend.changes.removeListener(reload);
    super.dispose();
  }

  Future<void> reload() async {
    final seq = ++_seq;
    try {
      await fetch();
      if (!mounted || seq != _seq) return;
      setState(() {
        loading = false;
        loadError = null;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        loading = false;
        loadError = e;
      });
    }
  }

  /// What to show instead of the content while loading or after a failure;
  /// null once the data is there.
  List<Widget>? busy(BuildContext c) {
    if (!Backend.live) return null;
    if (loading) {
      return [
        const SizedBox(height: 60),
        const Center(child: CircularProgressIndicator(color: C.gold)),
      ];
    }
    if (loadError != null) {
      return [
        const SizedBox(height: 30),
        Icon(Icons.cloud_off_rounded, size: 40, color: C.muted),
        Text(errorText(c, loadError!), textAlign: TextAlign.center, style: F.body(c, color: C.muted)),
        Center(
          child: TextButton(
            onPressed: () {
              setState(() => loading = true);
              reload();
            },
            child: Text(tr(c, 'Try again', 'أعد المحاولة'), style: F.body(c, w: FontWeight.w600, color: C.goldInk)),
          ),
        ),
      ];
    }
    return null;
  }
}

// ----- small helpers for turning server values into screen text --------------

const catCodes = [
  'COOKED_FOOD', 'PACKAGED_FOOD', 'FRESH_PRODUCE', 'CLOTHING', 'CLEANING_SUPPLIES',
  'FURNITURE', 'SCHOOL_SUPPLIES', 'HYGIENE_PRODUCTS', 'OTHER',
];
const unitCodes = ['KG', 'PIECES', 'BOXES', 'LITRES'];
const urgencyCodes = ['LOW', 'MEDIUM', 'HIGH'];

int catIndex(Object? code) => max(0, catCodes.indexOf('$code'));
int unitIndex(Object? code) => max(0, unitCodes.indexOf('$code'));

/// "12.50" -> "12.5", "40.00" -> "40".
String qty(Object? v) {
  if (v == null) return '–';
  final d = double.tryParse('$v');
  if (d == null) return '$v';
  if (d == d.roundToDouble()) return d.toInt().toString();
  return d.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
}

double num0(Object? v) => double.tryParse('${v ?? ''}') ?? 0;

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

DateTime? parseDate(Object? v) => v == null ? null : DateTime.tryParse('$v');

TimeOfDay? parseTime(Object? v) {
  final p = '${v ?? ''}'.split(':');
  if (p.length < 2) return null;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  return h == null || m == null ? null : TimeOfDay(hour: h, minute: m);
}

const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsAr = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

/// "2026-12-02" -> "2 Dec" / "2 ديسمبر".
String dayText(BuildContext c, Object? v, {bool year = false}) {
  final d = parseDate(v);
  if (d == null) return '–';
  final m = isAr(c) ? _monthsAr[d.month - 1] : _monthsEn[d.month - 1];
  return '${d.day} $m${year ? ' ${d.year}' : ''}';
}

/// "18:30" -> "6:30 PM" / "6:30 م".
String clockText(BuildContext c, Object? v) {
  final t = parseTime(v);
  if (t == null) return '';
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final suffix = t.hour < 12 ? tr(c, 'AM', 'ص') : tr(c, 'PM', 'م');
  return '$h:${t.minute.toString().padLeft(2, '0')} $suffix';
}

/// An ISO timestamp (UTC) -> "2 Dec · 6:30 PM" in the device's time.
String whenText(BuildContext c, Object? v) {
  final d = parseDate(v)?.toLocal();
  if (d == null) return '';
  return '${dayText(c, d.toIso8601String())} · ${clockText(c, '${d.hour}:${d.minute}')}';
}

/// Collection windows -> "2 Dec · 6:00 PM–8:00 PM; …".
String windowsText(BuildContext c, Object? windows) => [
      for (final w in (windows as List? ?? const []))
        '${dayText(c, (w as Map)['date'])} · ${clockText(c, w['start_time'])}–${clockText(c, w['end_time'])}',
    ].join('\n');

/// First letters of the first two words, for the coloured logo square.
String initialsOf(String name) =>
    name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w.substring(0, 1)).join().toUpperCase();

/// All pages of a list endpoint (20 per page), up to [maxPages].
Future<List<Map<String, dynamic>>> allPages(String path, {Map<String, String?>? query, int maxPages = 5}) async {
  final out = <Map<String, dynamic>>[];
  for (var page = 1; page <= maxPages; page++) {
    final r = await Backend.call('GET', path, query: {...?query, 'page': '$page'}) as Map;
    final items = (r['items'] as List).cast<Map<String, dynamic>>();
    out.addAll(items);
    if (out.length >= ((r['total'] ?? 0) as num) || items.isEmpty) break;
  }
  return out;
}
