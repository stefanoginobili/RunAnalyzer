enum AppLocale {
  en,
  it;

  String get code => name;

  String get displayName {
    switch (this) {
      case AppLocale.en:
        return 'EN';
      case AppLocale.it:
        return 'IT';
    }
  }

  bool get isItalian => this == AppLocale.it;
  bool get isEnglish => this == AppLocale.en;

  static AppLocale fromCode(String? code) {
    if (code == null) return AppLocale.en;
    final lower = code.trim().toLowerCase();
    if (lower.startsWith('it')) return AppLocale.it;
    return AppLocale.en;
  }
}
