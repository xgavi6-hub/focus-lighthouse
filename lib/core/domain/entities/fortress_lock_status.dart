/// Lock status for fortress cross-device session protection.
///
/// Lives in core/ so both the fortress feature and the Firebase
/// sync service (also in core/) can reference it without a
/// core→features import violation.
enum FortressLockStatus { idle, locked, emergencyUnlocked }
