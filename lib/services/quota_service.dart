import 'package:shared_preferences/shared_preferences.dart';

/// Free tier: 3 successful location settings per local calendar day.
/// Mirrors LocationLab's model. Pro = unlimited (via store subscription,
/// wired in StoreService when the store accounts are ready).
class QuotaService {
  static const _dateKey = 'pinlab_quota_date';
  static const _countKey = 'pinlab_quota_count';
  static const freeDailyLimit = 3;

  static String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  Future<int> usedToday() async {
    final p = await SharedPreferences.getInstance();
    if (p.getString(_dateKey) != _today()) return 0;
    return p.getInt(_countKey) ?? 0;
  }

  Future<int> remainingToday({required bool isPro}) async {
    if (isPro) return 999;
    return freeDailyLimit - await usedToday();
  }

  /// Returns false when the free quota is exhausted (and not Pro).
  Future<bool> consume({required bool isPro}) async {
    if (isPro) return true;
    final p = await SharedPreferences.getInstance();
    final today = _today();
    if (p.getString(_dateKey) != today) {
      await p.setString(_dateKey, today);
      await p.setInt(_countKey, 0);
    }
    final used = p.getInt(_countKey) ?? 0;
    if (used >= freeDailyLimit) return false;
    await p.setInt(_countKey, used + 1);
    return true;
  }
}
