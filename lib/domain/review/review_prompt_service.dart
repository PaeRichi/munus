import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Decide CUÁNDO pedir la valoración de la app.
///
/// Reglas (todas deben cumplirse):
/// - El sacerdote abrió al menos [minOpenings] rituales.
/// - Pasaron al menos [minDaysSinceFirstOpen] días desde la primera apertura.
/// - Pasaron al menos [minDaysBetweenAsks] días desde el último pedido.
/// - No se pidió más de [maxAsks] veces en total.
///
/// Además, la tienda (Apple/Google) tiene su propio cupo y decide por su
/// cuenta si muestra o no la ventana: pedirla no garantiza que aparezca.
/// Por eso nunca se dispara desde un botón.
class ReviewPromptService {
  static const _openCountKey = 'review_open_count';
  static const _firstOpenKey = 'review_first_open_ms';
  static const _lastAskKey = 'review_last_ask_ms';
  static const _askCountKey = 'review_ask_count';

  static const minOpenings = 5;
  static const minDaysSinceFirstOpen = 3;
  static const minDaysBetweenAsks = 120;
  static const maxAsks = 3;

  /// Se llama cada vez que se abre un ritual.
  Future<void> registerCelebrationOpened() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!prefs.containsKey(_firstOpenKey)) {
      await prefs.setInt(_firstOpenKey, now);
    }
    final count = prefs.getInt(_openCountKey) ?? 0;
    await prefs.setInt(_openCountKey, count + 1);
  }

  /// Se llama al volver a la Home. Pide la valoración solo si corresponde.
  Future<void> maybeRequestReview() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;

    final askCount = prefs.getInt(_askCountKey) ?? 0;
    if (askCount >= maxAsks) return;

    final openCount = prefs.getInt(_openCountKey) ?? 0;
    if (openCount < minOpenings) return;

    final firstOpen = prefs.getInt(_firstOpenKey);
    if (firstOpen == null) return;
    final daysSinceFirst =
        Duration(milliseconds: now - firstOpen).inDays;
    if (daysSinceFirst < minDaysSinceFirstOpen) return;

    final lastAsk = prefs.getInt(_lastAskKey);
    if (lastAsk != null) {
      final daysSinceAsk = Duration(milliseconds: now - lastAsk).inDays;
      if (daysSinceAsk < minDaysBetweenAsks) return;
    }

    final review = InAppReview.instance;
    if (!await review.isAvailable()) return;

    // Se registra ANTES de pedir: así, aunque algo falle a mitad de
    // camino, no se insiste en el siguiente arranque.
    await prefs.setInt(_lastAskKey, now);
    await prefs.setInt(_askCountKey, askCount + 1);
    await review.requestReview();
  }
}
