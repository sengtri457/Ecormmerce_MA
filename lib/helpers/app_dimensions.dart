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
  static const double control = 4.0; // buttons, inputs, chips, badges
  static const double card = 8.0; // photo frames, tiles, cards
  static const double sheet = 16.0; // bottom sheets and dialogs
  static const double circular = 999.0;

  static const double sm = control;
  static const double md = card;
  static const double xl = sheet;

  // Older sizes. Do not use these in new widgets.
  static const double xs = 2.0;
  static const double lg = 12.0;
  static const double pill = 24.0;
}
