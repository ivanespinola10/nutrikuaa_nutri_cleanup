enum CommercialTier { free, premium }

class CommercialAccess {
  final CommercialTier tier;

  const CommercialAccess.free() : tier = CommercialTier.free;
  const CommercialAccess.premium() : tier = CommercialTier.premium;

  bool get isPremium => tier == CommercialTier.premium;

  int? get maxActivePatients => isPremium ? null : 3;

  bool get canCustomizeDocuments => isPremium;

  bool canActivateAdditionalPatient(int currentActivePatients) {
    final limit = maxActivePatients;
    return limit == null || currentActivePatients < limit;
  }
}
