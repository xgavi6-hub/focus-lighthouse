import 'package:isar_community/isar.dart';

part 'ai_cache_collection.g.dart';

@collection
class AiCacheCollection {
  AiCacheCollection({
    this.id = Isar.autoIncrement,
    required this.cacheKey,
    required this.responseJson,
    this.tokensUsed = 0,
    required this.providerUsed,
    required this.createdAt,
    required this.expiresAt,
    required this.userId,
  });

  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String cacheKey;

  late String responseJson;

  late int tokensUsed;

  late String providerUsed;

  late DateTime createdAt;

  @Index()
  late DateTime expiresAt;

  @Index()
  late String userId;
}
