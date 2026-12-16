import 'dart:async';

/// Émet une valeur dès que les 3 flux ont émis au moins une fois, puis à
/// chaque nouvelle valeur de l'un d'eux.
///
/// Remplace les jointures Drift : Firestore n'a pas de `JOIN`, on combine donc
/// les flux des collections côté application.
Stream<R> combineLatest3<A, B, C, R>(
  Stream<A> a,
  Stream<B> b,
  Stream<C> c,
  R Function(A a, B b, C c) combiner,
) {
  late final StreamController<R> controller;
  final subscriptions = <StreamSubscription<Object?>>[];

  A? lastA;
  B? lastB;
  C? lastC;
  var hasA = false;
  var hasB = false;
  var hasC = false;

  void emit() {
    if (!(hasA && hasB && hasC)) return;
    try {
      controller.add(combiner(lastA as A, lastB as B, lastC as C));
    } catch (e, st) {
      controller.addError(e, st);
    }
  }

  controller = StreamController<R>(
    onListen: () {
      subscriptions
        ..add(a.listen((v) {
          lastA = v;
          hasA = true;
          emit();
        }, onError: controller.addError))
        ..add(b.listen((v) {
          lastB = v;
          hasB = true;
          emit();
        }, onError: controller.addError))
        ..add(c.listen((v) {
          lastC = v;
          hasC = true;
          emit();
        }, onError: controller.addError));
    },
    onCancel: () async {
      for (final s in subscriptions) {
        await s.cancel();
      }
      subscriptions.clear();
    },
  );
  return controller.stream;
}
