import 'package:shared_preferences/shared_preferences.dart';

/// Hasta qué aviso leyó el comprador de cada vendedor. Solo en el teléfono:
/// el aviso sigue en la nube para poder volver a verlo.
class NoticeReadStore {
  NoticeReadStore(this._preferences) : _memory = null;

  NoticeReadStore.memory() : _preferences = null, _memory = <String, int>{};

  final SharedPreferences? _preferences;
  final Map<String, int>? _memory;

  static String _key(String buyerUid, String vendorUid) =>
      'notice.read.$buyerUid.$vendorUid';

  /// Momento del último aviso leído, en milisegundos. 0 si ninguno.
  int lastRead({required String buyerUid, required String vendorUid}) {
    final key = _key(buyerUid, vendorUid);
    final memory = _memory;
    if (memory != null) return memory[key] ?? 0;
    return _preferences?.getInt(key) ?? 0;
  }

  Future<void> save({
    required String buyerUid,
    required String vendorUid,
    required int millis,
  }) async {
    final key = _key(buyerUid, vendorUid);
    final memory = _memory;
    if (memory != null) {
      memory[key] = millis;
      return;
    }
    await _preferences?.setInt(key, millis);
  }
}
