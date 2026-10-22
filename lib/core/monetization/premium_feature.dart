enum PremiumFeature {
  projectFolders,
  pdfReports,
  customBranding,
  overlayColors,
  savedTemplates,
  proofVerification,
}

extension PremiumFeatureLabel on PremiumFeature {
  String get accessLabel => switch (this) {
        PremiumFeature.projectFolders => 'project folders',
        PremiumFeature.pdfReports => 'PDF proof reports',
        PremiumFeature.customBranding => 'custom branding',
        PremiumFeature.overlayColors => 'premium overlay colors',
        PremiumFeature.savedTemplates =>
          'full note history, search and favourites',
        PremiumFeature.proofVerification => 'proof verification',
      };
}
