/// The vibration patterns a contact's calls can have. The timings live on
/// the Android side (VibrationPatterns.kt), which rings while the vault is
/// locked; only the [id] is saved and synced.
enum VibrationPattern {
  short('short'),
  long('long'),
  heartbeat('heartbeat'),
  rapid('rapid'),

  /// No vibration at all for this contact.
  none('none');

  const VibrationPattern(this.id);

  final String id;

  /// Null for null and for an id this version doesn't know (saved by a
  /// newer one): the phone's own vibration then.
  static VibrationPattern? of(String? id) {
    for (final VibrationPattern p in values) {
      if (p.id == id) return p;
    }
    return null;
  }
}
