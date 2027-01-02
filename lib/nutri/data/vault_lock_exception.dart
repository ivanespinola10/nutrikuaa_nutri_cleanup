/// A different document holds the lock for this local workspace.
class VaultInUseException implements Exception {
  const VaultInUseException();
}
