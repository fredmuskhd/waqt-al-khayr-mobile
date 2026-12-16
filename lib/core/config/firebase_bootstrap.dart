import 'package:flutter_riverpod/flutter_riverpod.dart';

final firebaseBootstrapProvider = Provider<FirebaseBootstrapState>(
  (ref) => const FirebaseBootstrapState.failed('firebase-not-initialized'),
);

class FirebaseBootstrapState {
  const FirebaseBootstrapState.ready() : isReady = true, errorCode = null;

  const FirebaseBootstrapState.failed(this.errorCode) : isReady = false;

  final bool isReady;
  final String? errorCode;
}
