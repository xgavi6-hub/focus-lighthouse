// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lighthouse_collection.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetLighthouseCollectionCollection on Isar {
  IsarCollection<LighthouseCollection> get lighthouseCollections =>
      this.collection();
}

const LighthouseCollectionSchema = CollectionSchema(
  name: r'LighthouseCollection',
  id: -5120907188213305111,
  properties: {
    r'currentStreak': PropertySchema(
      id: 0,
      name: r'currentStreak',
      type: IsarType.long,
    ),
    r'longestStreak': PropertySchema(
      id: 1,
      name: r'longestStreak',
      type: IsarType.long,
    ),
    r'totalFocusSeconds': PropertySchema(
      id: 2,
      name: r'totalFocusSeconds',
      type: IsarType.long,
    ),
    r'unlockedAchievementIds': PropertySchema(
      id: 3,
      name: r'unlockedAchievementIds',
      type: IsarType.stringList,
    ),
    r'userId': PropertySchema(id: 4, name: r'userId', type: IsarType.string),
  },

  estimateSize: _lighthouseCollectionEstimateSize,
  serialize: _lighthouseCollectionSerialize,
  deserialize: _lighthouseCollectionDeserialize,
  deserializeProp: _lighthouseCollectionDeserializeProp,
  idName: r'id',
  indexes: {
    r'userId': IndexSchema(
      id: -2005826577402374815,
      name: r'userId',
      unique: true,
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

  getId: _lighthouseCollectionGetId,
  getLinks: _lighthouseCollectionGetLinks,
  attach: _lighthouseCollectionAttach,
  version: '3.3.2',
);

int _lighthouseCollectionEstimateSize(
  LighthouseCollection object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.unlockedAchievementIds.length * 3;
  {
    for (var i = 0; i < object.unlockedAchievementIds.length; i++) {
      final value = object.unlockedAchievementIds[i];
      bytesCount += value.length * 3;
    }
  }
  bytesCount += 3 + object.userId.length * 3;
  return bytesCount;
}

void _lighthouseCollectionSerialize(
  LighthouseCollection object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeLong(offsets[0], object.currentStreak);
  writer.writeLong(offsets[1], object.longestStreak);
  writer.writeLong(offsets[2], object.totalFocusSeconds);
  writer.writeStringList(offsets[3], object.unlockedAchievementIds);
  writer.writeString(offsets[4], object.userId);
}

LighthouseCollection _lighthouseCollectionDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = LighthouseCollection(
    currentStreak: reader.readLongOrNull(offsets[0]) ?? 0,
    id: id,
    longestStreak: reader.readLongOrNull(offsets[1]) ?? 0,
    totalFocusSeconds: reader.readLongOrNull(offsets[2]) ?? 0,
    unlockedAchievementIds: reader.readStringList(offsets[3]) ?? const [],
    userId: reader.readString(offsets[4]),
  );
  return object;
}

P _lighthouseCollectionDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 1:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 2:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 3:
      return (reader.readStringList(offset) ?? const []) as P;
    case 4:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _lighthouseCollectionGetId(LighthouseCollection object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _lighthouseCollectionGetLinks(
  LighthouseCollection object,
) {
  return [];
}

void _lighthouseCollectionAttach(
  IsarCollection<dynamic> col,
  Id id,
  LighthouseCollection object,
) {
  object.id = id;
}

extension LighthouseCollectionByIndex on IsarCollection<LighthouseCollection> {
  Future<LighthouseCollection?> getByUserId(String userId) {
    return getByIndex(r'userId', [userId]);
  }

  LighthouseCollection? getByUserIdSync(String userId) {
    return getByIndexSync(r'userId', [userId]);
  }

  Future<bool> deleteByUserId(String userId) {
    return deleteByIndex(r'userId', [userId]);
  }

  bool deleteByUserIdSync(String userId) {
    return deleteByIndexSync(r'userId', [userId]);
  }

  Future<List<LighthouseCollection?>> getAllByUserId(
    List<String> userIdValues,
  ) {
    final values = userIdValues.map((e) => [e]).toList();
    return getAllByIndex(r'userId', values);
  }

  List<LighthouseCollection?> getAllByUserIdSync(List<String> userIdValues) {
    final values = userIdValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'userId', values);
  }

  Future<int> deleteAllByUserId(List<String> userIdValues) {
    final values = userIdValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'userId', values);
  }

  int deleteAllByUserIdSync(List<String> userIdValues) {
    final values = userIdValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'userId', values);
  }

  Future<Id> putByUserId(LighthouseCollection object) {
    return putByIndex(r'userId', object);
  }

  Id putByUserIdSync(LighthouseCollection object, {bool saveLinks = true}) {
    return putByIndexSync(r'userId', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllByUserId(List<LighthouseCollection> objects) {
    return putAllByIndex(r'userId', objects);
  }

  List<Id> putAllByUserIdSync(
    List<LighthouseCollection> objects, {
    bool saveLinks = true,
  }) {
    return putAllByIndexSync(r'userId', objects, saveLinks: saveLinks);
  }
}

extension LighthouseCollectionQueryWhereSort
    on QueryBuilder<LighthouseCollection, LighthouseCollection, QWhere> {
  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterWhere>
  anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension LighthouseCollectionQueryWhere
    on QueryBuilder<LighthouseCollection, LighthouseCollection, QWhereClause> {
  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterWhereClause>
  idEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(lower: id, upper: id));
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterWhereClause>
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

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterWhereClause>
  idGreaterThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterWhereClause>
  idLessThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterWhereClause>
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

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterWhereClause>
  userIdEqualTo(String userId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IndexWhereClause.equalTo(indexName: r'userId', value: [userId]),
      );
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterWhereClause>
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

extension LighthouseCollectionQueryFilter
    on
        QueryBuilder<
          LighthouseCollection,
          LighthouseCollection,
          QFilterCondition
        > {
  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  currentStreakEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'currentStreak', value: value),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  currentStreakGreaterThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'currentStreak',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  currentStreakLessThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'currentStreak',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  currentStreakBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'currentStreak',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  longestStreakEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'longestStreak', value: value),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  longestStreakGreaterThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'longestStreak',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  longestStreakLessThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'longestStreak',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  longestStreakBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'longestStreak',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  totalFocusSecondsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'totalFocusSeconds', value: value),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  totalFocusSecondsGreaterThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'totalFocusSeconds',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  totalFocusSecondsLessThan(int value, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'totalFocusSeconds',
          value: value,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  totalFocusSecondsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'totalFocusSeconds',
          lower: lower,
          includeLower: includeLower,
          upper: upper,
          includeUpper: includeUpper,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsElementEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(
          property: r'unlockedAchievementIds',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsElementGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          include: include,
          property: r'unlockedAchievementIds',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsElementLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.lessThan(
          include: include,
          property: r'unlockedAchievementIds',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsElementBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.between(
          property: r'unlockedAchievementIds',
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
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsElementStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.startsWith(
          property: r'unlockedAchievementIds',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsElementEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.endsWith(
          property: r'unlockedAchievementIds',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsElementContains(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.contains(
          property: r'unlockedAchievementIds',
          value: value,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsElementMatches(
    String pattern, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.matches(
          property: r'unlockedAchievementIds',
          wildcard: pattern,
          caseSensitive: caseSensitive,
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsElementIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.equalTo(property: r'unlockedAchievementIds', value: ''),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsElementIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(
        FilterCondition.greaterThan(
          property: r'unlockedAchievementIds',
          value: '',
        ),
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsLengthEqualTo(int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'unlockedAchievementIds',
        length,
        true,
        length,
        true,
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(r'unlockedAchievementIds', 0, true, 0, true);
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'unlockedAchievementIds',
        0,
        false,
        999999,
        true,
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsLengthLessThan(int length, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'unlockedAchievementIds',
        0,
        true,
        length,
        include,
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsLengthGreaterThan(int length, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'unlockedAchievementIds',
        length,
        include,
        999999,
        true,
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
    QAfterFilterCondition
  >
  unlockedAchievementIdsLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'unlockedAchievementIds',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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
    LighthouseCollection,
    LighthouseCollection,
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

extension LighthouseCollectionQueryObject
    on
        QueryBuilder<
          LighthouseCollection,
          LighthouseCollection,
          QFilterCondition
        > {}

extension LighthouseCollectionQueryLinks
    on
        QueryBuilder<
          LighthouseCollection,
          LighthouseCollection,
          QFilterCondition
        > {}

extension LighthouseCollectionQuerySortBy
    on QueryBuilder<LighthouseCollection, LighthouseCollection, QSortBy> {
  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  sortByCurrentStreak() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currentStreak', Sort.asc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  sortByCurrentStreakDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currentStreak', Sort.desc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  sortByLongestStreak() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'longestStreak', Sort.asc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  sortByLongestStreakDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'longestStreak', Sort.desc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  sortByTotalFocusSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'totalFocusSeconds', Sort.asc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  sortByTotalFocusSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'totalFocusSeconds', Sort.desc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  sortByUserId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'userId', Sort.asc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  sortByUserIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'userId', Sort.desc);
    });
  }
}

extension LighthouseCollectionQuerySortThenBy
    on QueryBuilder<LighthouseCollection, LighthouseCollection, QSortThenBy> {
  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  thenByCurrentStreak() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currentStreak', Sort.asc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  thenByCurrentStreakDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currentStreak', Sort.desc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  thenByLongestStreak() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'longestStreak', Sort.asc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  thenByLongestStreakDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'longestStreak', Sort.desc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  thenByTotalFocusSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'totalFocusSeconds', Sort.asc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  thenByTotalFocusSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'totalFocusSeconds', Sort.desc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  thenByUserId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'userId', Sort.asc);
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QAfterSortBy>
  thenByUserIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'userId', Sort.desc);
    });
  }
}

extension LighthouseCollectionQueryWhereDistinct
    on QueryBuilder<LighthouseCollection, LighthouseCollection, QDistinct> {
  QueryBuilder<LighthouseCollection, LighthouseCollection, QDistinct>
  distinctByCurrentStreak() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'currentStreak');
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QDistinct>
  distinctByLongestStreak() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'longestStreak');
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QDistinct>
  distinctByTotalFocusSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'totalFocusSeconds');
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QDistinct>
  distinctByUnlockedAchievementIds() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'unlockedAchievementIds');
    });
  }

  QueryBuilder<LighthouseCollection, LighthouseCollection, QDistinct>
  distinctByUserId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'userId', caseSensitive: caseSensitive);
    });
  }
}

extension LighthouseCollectionQueryProperty
    on
        QueryBuilder<
          LighthouseCollection,
          LighthouseCollection,
          QQueryProperty
        > {
  QueryBuilder<LighthouseCollection, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<LighthouseCollection, int, QQueryOperations>
  currentStreakProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'currentStreak');
    });
  }

  QueryBuilder<LighthouseCollection, int, QQueryOperations>
  longestStreakProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'longestStreak');
    });
  }

  QueryBuilder<LighthouseCollection, int, QQueryOperations>
  totalFocusSecondsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'totalFocusSeconds');
    });
  }

  QueryBuilder<LighthouseCollection, List<String>, QQueryOperations>
  unlockedAchievementIdsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'unlockedAchievementIds');
    });
  }

  QueryBuilder<LighthouseCollection, String, QQueryOperations>
  userIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'userId');
    });
  }
}
