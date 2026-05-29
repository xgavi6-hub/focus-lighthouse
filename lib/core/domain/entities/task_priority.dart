/// Priority level for tasks.
///
/// Lives in core/ so both the task feature and the Isar collection
/// schema (also in core/) can reference it without a core→features
/// import violation.
enum TaskPriority { low, medium, high }
