class AppSpacing {
  AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;
  static const double xxxl = 32.0;
  static const double huge = 48.0;
}

class AppRadius {
  AppRadius._();

  static const double none = 0.0; // full-bleed photos
  static const double micro = 6.0; // micro-pills, checkboxes, progress tracks
  static const double control = 12.0; // inputs, chips, outlined/secondary buttons
  static const double card = 16.0; // photo frames, tiles, summary cards
  static const double sheet = 24.0; // bottom sheets, dialogs, floating docks
  static const double capsule = 32.0; // floating navbar, primary pill CTAs, search pill
  static const double circular = 999.0;

  static const double sm = control;
  static const double md = card;
  static const double xl = sheet;

  // Older aliases retained for compatibility.
  static const double xs = micro;
  static const double lg = card;
  static const double pill = capsule;
}
