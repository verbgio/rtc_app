import 'package:shared_preferences/shared_preferences.dart';

class PreferitiStore {
  static const _key = 'podcast_preferiti';

  Future<Set<String>> leggiPreferiti() async {
    final prefs = await SharedPreferences.getInstance();
    final lista = prefs.getStringList(_key) ?? [];
    return lista.toSet();
  }

  Future<bool> isPreferito(String feedUrl) async {
    final prefs = await SharedPreferences.getInstance();
    final lista = prefs.getStringList(_key) ?? [];
    return lista.contains(feedUrl);
  }

  /// Restituisce true se il podcast ora è tra i preferiti, false se è stato rimosso.
  Future<bool> togglePreferito(String feedUrl) async {
    final prefs = await SharedPreferences.getInstance();
    final lista = prefs.getStringList(_key) ?? [];
    bool isNow;
    if (lista.contains(feedUrl)) {
      lista.remove(feedUrl);
      isNow = false;
    } else {
      lista.add(feedUrl);
      isNow = true;
    }
    await prefs.setStringList(_key, lista);
    return isNow;
  }
}