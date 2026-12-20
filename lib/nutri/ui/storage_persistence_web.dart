import 'dart:js_interop';

@JS('nutriStoragePersistence')
external JSPromise<JSBoolean?> _persistence(JSBoolean request);

Future<bool?> storagePersistence(bool request) async {
  final value = await _persistence(request.toJS).toDart;
  return value?.toDart;
}
