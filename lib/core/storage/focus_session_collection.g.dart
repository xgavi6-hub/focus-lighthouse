// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'focus_session_collection.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetFocusSessionCollectionCollection on Isar {
  IsarCollection<FocusSessionCollection> get focusSessionCollections =>
      this.collection();
}

const FocusSessionCollectionSchema = CollectionSchema(
  name: r'FocusSessionCollection',
  id: -7570357414837630458,
  properties: {
    r'checkpointAt': PropertySchema(
      id: 0,
      name: r'checkpointAt',
      type: IsarType.dateTime,
    ),
    r'completedAt': PropertySchema(
      id: 1,
      name: r'completedAt',
      type: IsarType.dateTime,
    ),
    r'durationMinutes': PropertySchema(
      id: 2,
      name: r'durationMinutes',
      type: IsarType.long,
    ),
    r'isFocusSession': PropertySchema(
      id: 3,
      name: r'isFocusSession',
      type: IsarType.bool,
    ),
    r'keepTaskOpen': PropertySchema(
      id: 4,
      name: r'keepTaskOpen',
      type: IsarType.bool,
    ),
    r'pausedAt': PropertySchema(
      id: 5,
      name: r'pausedAt',
      type: IsarType.dateTime,
    ),
    r'pendingSync': PropertySchema(
      id: 6,
      name: r'pendingSync',
      type: IsarType.bool,
    ),
    r'remainingSeconds': PropertySchema(
      id: 7,
      name: r'remainingSeconds',
      type: IsarType.long,
    ),
    r'sessionId': PropertySchema(
      id: 8,
      name: r'sessionId',
      type: IsarType.string,
    ),
    r'startedAt': PropertySchema(
      id: 9,
      name: r'startedAt',
      type: IsarType.dateTime,
    ),
    r'taskId': PropertySchema(id: 10, name: r'taskId', type: IsarType.string),
    r'timerStatus': PropertySchema(
      id: 11,
      name: r'timerStatus',
      type: IsarType.byte,
      enumMap: _FocusSessionCollectiontimerStatusEnumValueMap,
    ),
    r'userId': PropertySchema(id: 12, name: r'userId', type: IsarType.string),
  },

  estimateSize: _focusSessionCollectionEstimateSize,
  serialize: _focusSessionCollectionSerialize,
  deserialize: _focusSessionCollectionDeserialize,
  deserializeProp: _focusSessionCollectionDeserializeProp,
  idName: r'id',
  indexes: {
    r'sessionId': IndexSchema(
      id: 6949518585047923839,
      name: r'sessionId',
      unique: true,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'sessionId',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
    r'userId': IndexSchema(
      id: -2005826577402374815,
      name: r'userId',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'userId',
          type: IndexType.hash,
          caseSensitive: true,
        ),
      ],
    ),
  },
  links: {},
  embeddedSchemas: {},

  getId: _focusSessionCollectionGetId,
  getLinks: _focusSessionCollectionGetLinks,
  attach: _focusSessionCollectionAttach,
  version: '3.3.2',
);

int _focusSessionCollectionEstimateSize(
  FocusSessionCollection object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.sessionId.length * 3;
  {
    final value = object.taskId;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.userId.length * 3;
  return bytesCount;
}

void _focusSessionCollectionSerialize(
  FocusSessionCollection object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeDateTime(offsets[0], object.checkpointAt);
  writer.writeDateTime(offsets[1], object.completedAt);
  writer.writeLong(offsets[2], object.durationMinutes);
  writer.writeBool(offsets[3], object.isFocusSession);
  writer.writeBool(offsets[4], object.keepTaskOpen);
  writer.writeDateTime(offsets[5], object.pausedAt);
  writer.writeBool(offsets[6], object.pendingSync);
  writer.writeLong(offsets[7], object.remainingSeconds);
  writer.writeString(offsets[8], object.sessionId);
  writer.writeDateTime(offsets[9], object.startedAt);
  writer.writeString(offsets[10], object.taskId);
  writer.writeByte(offsets[11], object.timerStatus.index);
  writer.writeString(offsets[12], object.userId);
}

FocusSessionCollection _focusSessionCollectionDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = FocusSessionCollection(
    checkpointAt: reader.readDateTimeOrNull(offsets[0]),
    completedAt: reader.readDateTimeOrNull(offsets[1]),
    durationMinutes: reader.readLongOrNull(offsets[2]) ?? 25,
    id: id,
    isFocusSession: reader.readBoolOrNull(offsets[3]),
    keepTaskOpen: reader.readBoolOrNull(offsets[4]),
    pausedAt: reader.readDateTimeOrNull(offsets[5]),
    pendingSync: reader.readBoolOrNull(offsets[6]) ?? false,
    remainingSeconds: reader.readLongOrNull(offsets[7]) ?? 25 * 60,
    sessionId: reader.readString(offsets[8]),
    startedAt: reader.readDateTimeOrNull(offsets[9]),
    taskId: reader.readStringOrNull(offsets[10]),
    timerStatus:
        _FocusSessionCollectiontimerStatusValueEnumMap[reader.readByteOrNull(
          offsets[11],
        )] ??
        TimerStatus.idle,
    userId: reader.readString(offsets[12]),
  );
  return object;
}

P _focusSessionCollectionDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 1:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 2:
      return (reader.readLongOrNull(offset) ?? 25) as P;
    case 3:
      return (reader.readBoolOrNull(offset)) as P;
    case 4:
      return (reader.readBoolOrNull(offset)) as P;
    case 5:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 6:
      return (reader.readBoolOrNull(offset) ?? false) as P;
    case 7:
      return (reader.readLongOrNull(offset) ?? 25 * 60) as P;
    case 8:
      return (reader.readString(offset)) as P;
    case 9:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 10:
      return (reader.readStringOrNull(offset)) as P;
    case 11:
      return (_FocusSessionCollectiontimerStatusValueEnumMap[reader
                  .readByteOrNull(offset)] ??
              TimerStatus.idle)
          as P;
    case 12:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

const _FocusSessionCollectiontimerStatusEnumValueMap = {
  'idle': 0,
  'running': 1,
  'paused': 2,
  'completed': 3,
};
const _FocusSessionCollectiontimerStatusValueEnumMap = {
  0: TimerStatus.idle,
  1: TimerStatus.running,
  2: TimerStatus.paused,
  3: TimerStatus.completed,
};

Id _focusSessionCollectionGetId(FocusSessionCollection object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _focusSessionCollectionGetLinks(
  FocusSessionCollection object,
) {
  return [];
}

void _focusSessionCollectionAttach(
  IsarCollection<dynamic> col,
  Id id,
  FocusSessionCollection object,
) {
  object.id = id;
}

extension FocusSessionCollectionByIndex
    on IsarCollection<FocusSessionCollection> {
  Future<FocusSessionCollection?> getBySessionId(String sessionId) {
    return getByIndex(r'sessionId', [sessionId]);
  }

  FocusSessionCollection? getBySessionIdSync(String sessionId) {
    return getByIndexSync(r'sessionId', [sessionId]);
  }

  Future<bool> deleteBySessionId(String sessionId) {
    return deleteByIndex(r'sessionId', [sessionId]);
  }

  bool deleteBySessionIdSync(String sessionId) {
    return deleteByIndexSync(r'sessionId', [sessionId]);
  }

  Future<List<FocusSessionCollection?>> getAllBySessionId(
    List<String> sessionIdValues,
  ) {
    final values = sessionIdValues.map((e) => [e]).toList();
    return getAllByIndex(r'sessionId', values);
  }

  List<FocusSessionCollection?> getAllBySessionIdSync(
    List<String> sessionIdValues,
  ) {
    final values = sessionIdValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'sessionId', values);
  }

  Future<int> deleteAllBySessionId(List<String> sessionIdValues) {
    final values = sessionIdValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'sessionId', values);
  }

  int deleteAllBySessionIdSync(List<String> sessionIdValues) {
    final values = sessionIdValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'sessionId', values);
  }

  Future<Id> putBySessionId(FocusSessionCollection object) {
    return putByIndex(r'sessionId', object);
  }

  Id putBySessionIdSync(
    FocusSessionCollection object, {
    bool saveLinks = true,
  }) {
    return putByIndexSync(r'sessionId', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllBySessionId(List<FocusSessionCollection> objects) {
    return putAllByIndex(r'sessionId', objects);
  }

  List<Id> putAllBySessionIdSync(
    List<FocusSessionCollection> objects, {
    bool saveLinks = true,
  }) {
    return putAllByIndexSync(r'sessionId', objects, saveLinks: saveLinks);
  }
}

extension FocusSessionCollectionQueryWhereSort
    on QueryBuilder<FocusSessionCollection, FocusSessionCollection, QWhere> {
  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterWhere>
  anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension FocusSessionCollectionQueryWhere
    on
        QueryBuilder<
          FocusSessionCollection,
          FocusSessionCollection,
          QWhereClause
        > {
  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterWhereClause
  >
  idEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(lower: id, upper: id));
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterWhereClause
  >
  idNotEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterWhereClause
  >
  idGreaterThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterWhereClause
  >
  idLessThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterWhereClause
  >
  idBetween(
    Id lowerId,
    Id upperId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.between(
          lower: lowerId,
          includeLower: includeLower,
          upper: upperId,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterWhereClause
  >
  sessionIdEqualTo(String sessionId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'sessionId', value: [sessionId]),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterWhereClause
  >
  sessionIdNotEqualTo(String sessionId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'sessionId',
                lower: [],
                upper: [sessionId],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'sessionId',
                lower: [sessionId],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'sessionId',
                lower: [sessionId],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'sessionId',
                lower: [],
                upper: [sessionId],
                includeUpper: false,
              ),
            );
      }
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterWhereClause
  >
  userIdEqualTo(String userId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'userId', value: [userId]),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterWhereClause
  >
  userIdNotEqualTo(String userId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'userId',
                lower: [],
                upper: [userId],
                includeUpper: false,
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'userId',
                lower: [userId],
                includeLower: false,
                upper: [],
              ),
            );
      } else {
        return query
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'userId',
                lower: [userId],
                includeLower: false,
                upper: [],
              ),
            )
            .addWhereClause(
              IndexWhereClause.between(
                indexName: r'userId',
                lower: [],
                upper: [userId],
                includeUpper: false,
              ),
            );
      }
    });
  }
}

extension FocusSessionCollectionQueryFilter
    on
        QueryBuilder<
          FocusSessionCollection,
          FocusSessionCollection,
          QFilterCondition
        > {
  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  checkpointAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'checkpointAt'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  checkpointAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'checkpointAt'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  checkpointAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'checkpointAt', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  checkpointAtGreaterThan(DateTime? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'checkpointAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  checkpointAtLessThan(DateTime? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'checkpointAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  checkpointAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'checkpointAt',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  completedAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'completedAt'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  completedAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'completedAt'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  completedAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'completedAt', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  completedAtGreaterThan(DateTime? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'completedAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  completedAtLessThan(DateTime? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'completedAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  completedAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'completedAt',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  durationMinutesEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'durationMinutes', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  durationMinutesGreaterThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'durationMinutes',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  durationMinutesLessThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'durationMinutes',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  durationMinutesBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'durationMinutes',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  idEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'id', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  idGreaterThan(Id value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'id',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  idLessThan(Id value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'id',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  idBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'id',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  isFocusSessionIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'isFocusSession'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  isFocusSessionIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'isFocusSession'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  isFocusSessionEqualTo(bool? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'isFocusSession', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  keepTaskOpenIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'keepTaskOpen'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  keepTaskOpenIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'keepTaskOpen'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  keepTaskOpenEqualTo(bool? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'keepTaskOpen', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  pausedAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'pausedAt'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  pausedAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'pausedAt'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  pausedAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'pausedAt', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  pausedAtGreaterThan(DateTime? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'pausedAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  pausedAtLessThan(DateTime? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'pausedAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  pausedAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'pausedAt',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  pendingSyncEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'pendingSync', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  remainingSecondsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'remainingSeconds', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  remainingSecondsGreaterThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'remainingSeconds',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  remainingSecondsLessThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'remainingSeconds',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  remainingSecondsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'remainingSeconds',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  sessionIdEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  sessionIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  sessionIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  sessionIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'sessionId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  sessionIdStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  sessionIdEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  sessionIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'sessionId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  sessionIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'sessionId',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  sessionIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'sessionId', value: ''),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  sessionIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'sessionId', value: ''),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  startedAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'startedAt'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  startedAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'startedAt'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  startedAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'startedAt', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  startedAtGreaterThan(DateTime? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'startedAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  startedAtLessThan(DateTime? value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'startedAt',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  startedAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'startedAt',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNull(property: r'taskId'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        const FilterCondition.isNotNull(property: r'taskId'),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdEqualTo(String? value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'taskId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'taskId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'taskId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'taskId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'taskId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'taskId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'taskId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'taskId',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'taskId', value: ''),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  taskIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'taskId', value: ''),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  timerStatusEqualTo(TimerStatus value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'timerStatus', value: value),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  timerStatusGreaterThan(TimerStatus value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'timerStatus',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  timerStatusLessThan(TimerStatus value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'timerStatus',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  timerStatusBetween(
    TimerStatus lower,
    TimerStatus upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'timerStatus',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  userIdEqualTo(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'userId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  userIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'userId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  userIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'userId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  userIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'userId',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  userIdStartsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'userId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  userIdEndsWith(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'userId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  userIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'userId',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  userIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'userId',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  userIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'userId', value: ''),
      );
    });
  }

  QueryBuilder<
    FocusSessionCollection,
    FocusSessionCollection,
    QAfterFilterCondition
  >
  userIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(property: r'userId', value: ''),
      );
    });
  }
}

extension FocusSessionCollectionQueryObject
    on
        QueryBuilder<
          FocusSessionCollection,
          FocusSessionCollection,
          QFilterCondition
        > {}

extension FocusSessionCollectionQueryLinks
    on
        QueryBuilder<
          FocusSessionCollection,
          FocusSessionCollection,
          QFilterCondition
        > {}

extension FocusSessionCollectionQuerySortBy
    on QueryBuilder<FocusSessionCollection, FocusSessionCollection, QSortBy> {
  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByCheckpointAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'checkpointAt', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByCheckpointAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'checkpointAt', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByCompletedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedAt', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByCompletedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedAt', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByDurationMinutes() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'durationMinutes', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByDurationMinutesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'durationMinutes', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByIsFocusSession() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isFocusSession', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByIsFocusSessionDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isFocusSession', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByKeepTaskOpen() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'keepTaskOpen', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByKeepTaskOpenDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'keepTaskOpen', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByPausedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pausedAt', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByPausedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pausedAt', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByPendingSync() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pendingSync', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByPendingSyncDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pendingSync', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByRemainingSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'remainingSeconds', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByRemainingSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'remainingSeconds', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortBySessionId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionId', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortBySessionIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionId', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByStartedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByTaskId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'taskId', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByTaskIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'taskId', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByTimerStatus() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timerStatus', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByTimerStatusDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timerStatus', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByUserId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'userId', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  sortByUserIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'userId', Sort.desc);
    });
  }
}

extension FocusSessionCollectionQuerySortThenBy
    on
        QueryBuilder<
          FocusSessionCollection,
          FocusSessionCollection,
          QSortThenBy
        > {
  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByCheckpointAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'checkpointAt', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByCheckpointAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'checkpointAt', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByCompletedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedAt', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByCompletedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedAt', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByDurationMinutes() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'durationMinutes', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByDurationMinutesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'durationMinutes', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByIsFocusSession() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isFocusSession', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByIsFocusSessionDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isFocusSession', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByKeepTaskOpen() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'keepTaskOpen', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByKeepTaskOpenDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'keepTaskOpen', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByPausedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pausedAt', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByPausedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pausedAt', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByPendingSync() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pendingSync', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByPendingSyncDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pendingSync', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByRemainingSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'remainingSeconds', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByRemainingSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'remainingSeconds', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenBySessionId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionId', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenBySessionIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionId', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByStartedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByTaskId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'taskId', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByTaskIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'taskId', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByTimerStatus() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timerStatus', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByTimerStatusDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'timerStatus', Sort.desc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByUserId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'userId', Sort.asc);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QAfterSortBy>
  thenByUserIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'userId', Sort.desc);
    });
  }
}

extension FocusSessionCollectionQueryWhereDistinct
    on QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct> {
  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByCheckpointAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'checkpointAt');
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByCompletedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'completedAt');
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByDurationMinutes() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'durationMinutes');
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByIsFocusSession() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'isFocusSession');
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByKeepTaskOpen() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'keepTaskOpen');
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByPausedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'pausedAt');
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByPendingSync() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'pendingSync');
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByRemainingSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'remainingSeconds');
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctBySessionId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'sessionId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'startedAt');
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByTaskId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'taskId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByTimerStatus() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'timerStatus');
    });
  }

  QueryBuilder<FocusSessionCollection, FocusSessionCollection, QDistinct>
  distinctByUserId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'userId', caseSensitive: caseSensitive);
    });
  }
}

extension FocusSessionCollectionQueryProperty
    on
        QueryBuilder<
          FocusSessionCollection,
          FocusSessionCollection,
          QQueryProperty
        > {
  QueryBuilder<FocusSessionCollection, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<FocusSessionCollection, DateTime?, QQueryOperations>
  checkpointAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'checkpointAt');
    });
  }

  QueryBuilder<FocusSessionCollection, DateTime?, QQueryOperations>
  completedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'completedAt');
    });
  }

  QueryBuilder<FocusSessionCollection, int, QQueryOperations>
  durationMinutesProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'durationMinutes');
    });
  }

  QueryBuilder<FocusSessionCollection, bool?, QQueryOperations>
  isFocusSessionProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'isFocusSession');
    });
  }

  QueryBuilder<FocusSessionCollection, bool?, QQueryOperations>
  keepTaskOpenProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'keepTaskOpen');
    });
  }

  QueryBuilder<FocusSessionCollection, DateTime?, QQueryOperations>
  pausedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'pausedAt');
    });
  }

  QueryBuilder<FocusSessionCollection, bool, QQueryOperations>
  pendingSyncProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'pendingSync');
    });
  }

  QueryBuilder<FocusSessionCollection, int, QQueryOperations>
  remainingSecondsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'remainingSeconds');
    });
  }

  QueryBuilder<FocusSessionCollection, String, QQueryOperations>
  sessionIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'sessionId');
    });
  }

  QueryBuilder<FocusSessionCollection, DateTime?, QQueryOperations>
  startedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'startedAt');
    });
  }

  QueryBuilder<FocusSessionCollection, String?, QQueryOperations>
  taskIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'taskId');
    });
  }

  QueryBuilder<FocusSessionCollection, TimerStatus, QQueryOperations>
  timerStatusProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'timerStatus');
    });
  }

  QueryBuilder<FocusSessionCollection, String, QQueryOperations>
  userIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'userId');
    });
  }
}
