import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final onboardingStoreProvider = Provider<OnboardingStore>(
  (ref) => OnboardingStore(null),
);

class OnboardingStore extends ChangeNotifier {
  OnboardingStore(this._preferences)
    : _completed = _preferences?.getBool(_completedKey) ?? false;

  static const _completedKey = 'onboarding_completed';

  final SharedPreferences? _preferences;
  bool _completed;

  bool get isCompleted => _completed;

  Future<void> complete() async {
    if (_preferences != null) {
      final saved = await _preferences.setBool(_completedKey, true);
      if (!saved) {
        throw StateError('Impossible d’enregistrer la fin de la présentation.');
      }
    }
    _completed = true;
    notifyListeners();
  }
}
