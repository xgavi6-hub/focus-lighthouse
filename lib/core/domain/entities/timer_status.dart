/// Status of a focus countdown timer.
///
/// Lives in core/ so both the focus feature and the Isar collection
/// schema (also in core/) can reference it without a core→features
/// import violation.
enum TimerStatus { idle, running, paused, completed }
