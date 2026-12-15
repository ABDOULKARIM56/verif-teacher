import 'dart:async';

/// Flux partagé qui rejoue la dernière valeur connue à chaque nouvel auditeur.
///
/// [sourceFactory] est appelée une seule fois tant qu'au moins un auditeur
/// écoute le flux. La source est annulée quand le dernier auditeur part, puis
/// recréée au prochain abonnement.
Stream<T> cachedBroadcastStream<T>(Stream<T> Function() sourceFactory) {
  final listeners = <MultiStreamController<T>>{};
  StreamSubscription<T>? subscription;
  T? lastValue;
  var hasValue = false;

  void startSource() {
    subscription = sourceFactory().listen(
      (event) {
        lastValue = event;
        hasValue = true;
        for (final listener in List.of(listeners)) {
          listener.add(event);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        for (final listener in List.of(listeners)) {
          listener.addError(error, stackTrace);
        }
      },
      onDone: () => subscription = null,
    );
  }

  return Stream<T>.multi((controller) {
    if (hasValue) controller.add(lastValue as T);
    listeners.add(controller);
    if (subscription == null) startSource();
    controller.onCancel = () {
      listeners.remove(controller);
      if (listeners.isEmpty) {
        final current = subscription;
        subscription = null;
        unawaited(current?.cancel());
      }
    };
  }, isBroadcast: true);
}
