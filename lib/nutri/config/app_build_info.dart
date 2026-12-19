class NutriBuildInfo {
  NutriBuildInfo._();

  static const version = '1.0.0';
  static const stage = 'RC';
  // Do not remove this gate until active clinical storage encryption is verified.
  static const clinicalStorageEncrypted = false;
  static const isProduction = clinicalStorageEncrypted &&
      bool.fromEnvironment('NUTRI_PRODUCTION', defaultValue: false);

  static const displayLabel = isProduction ? version : '$stage · $version';
}
