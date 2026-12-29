part of 'database.dart';

@DataClassName('RawProfile')
class Profiles extends Table {
  @override
  String get tableName => 'profiles';

  IntColumn get id => integer()();

  TextColumn get type => textEnum<ProfileType>()();

  TextColumn get label => text()();

  TextColumn get currentGroupName => text().nullable()();

  TextColumn get url => text()();

  TextColumn get ageSecretKey => text().nullable()();

  DateTimeColumn get lastUpdateDate => dateTime().nullable()();

  TextColumn get extendType => textEnum<ExtendType>()();

  IntColumn get scriptId => integer().nullable()();

  TextColumn get matchTarget => text().nullable()();

  IntColumn get autoUpdateDurationMillis => integer()();

  TextColumn get subscriptionInfo =>
      text().map(const SubscriptionInfoConverter()).nullable()();

  BoolColumn get autoUpdate => boolean()();

  TextColumn get selectedMap => text().map(const StringMapConverter())();

  TextColumn get unfoldSet => text().map(const StringSetConverter())();

  IntColumn get order => integer().nullable()();

  TextColumn get overrides =>
      text().map(const ProfileOverridesConverter()).nullable()();

  TextColumn get providerHeaders =>
      text().map(const StringMapConverter()).nullable()();

  BoolColumn get sendDeviceHeaders =>
      boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class ProfileOverridesConverter
    extends TypeConverter<ProfileOverrides?, String?> {
  const ProfileOverridesConverter();

  @override
  ProfileOverrides? fromSql(String? fromDb) {
    if (fromDb == null) return null;
    return decodeOrRestoreDefault(
      'profile overrides',
      () => ProfileOverrides.safeFromJson(json.decode(fromDb)),
      () => null,
    );
  }

  @override
  String? toSql(ProfileOverrides? value) {
    if (value == null || value == const ProfileOverrides()) return null;
    return json.encode(value.toJson());
  }
}

class SubscriptionInfoConverter
    extends TypeConverter<SubscriptionInfo?, String?> {
  const SubscriptionInfoConverter();

  @override
  SubscriptionInfo? fromSql(String? fromDb) {
    if (fromDb == null) return null;
    return decodeOrRestoreDefault(
      'subscription info',
      () => SubscriptionInfo.fromJson(json.decode(fromDb)),
      () => null,
    );
  }

  @override
  String? toSql(SubscriptionInfo? value) {
    if (value == null) return null;
    return json.encode(value.toJson());
  }
}

@DataClassName('RawProfileIdentity')
class ProfileIdentities extends Table {
  @override
  String get tableName => 'profile_identities';

  IntColumn get profileId =>
      integer().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get hwid => text().nullable()();
  TextColumn get deviceOs => text().nullable()();
  TextColumn get osVersion => text().nullable()();
  TextColumn get deviceModel => text().nullable()();

  @override
  Set<Column> get primaryKey => {profileId};
}

@DriftAccessor(tables: [Profiles, ProfileIdentities])
class ProfilesDao extends DatabaseAccessor<Database> with _$ProfilesDaoMixin {
  ProfilesDao(super.attachedDatabase);

  Selectable<Profile> query({int? id}) {
    final identity = profileIdentities;
    final query = profiles.selectOnly()
      ..addColumns([...profiles.$columns, ...identity.$columns])
      ..join([
        leftOuterJoin(
          identity,
          identity.profileId.equalsExp(profiles.id),
          useColumns: false,
        ),
      ])
      ..orderBy([
        OrderingTerm(expression: profiles.order, nulls: NullsOrder.last),
        OrderingTerm.asc(profiles.id),
      ]);
    if (id != null) query.where(profiles.id.equals(id));
    return _NonNullSelectable(
      query.map((row) {
        return profiles._readRow(
          row.rawData.data,
          (raw) => raw.toProfile(
            profileIdentity: ProfileIdentity(
              hwid: row.read(identity.hwid),
              deviceOs: row.read(identity.deviceOs),
              osVersion: row.read(identity.osVersion),
              deviceModel: row.read(identity.deviceModel),
            ),
          ),
        );
      }),
    );
  }

  Future<void> save(Profile profile) =>
      batch((b) => saveWithBatch(b, [profile]));

  void saveWithBatch(Batch batch, Iterable<Profile> items) {
    putAllWithBatch(batch, items.map((item) => item.toCompanion()));
    _saveIdentities(batch, items);
  }

  void _saveIdentities(Batch batch, Iterable<Profile> items) {
    final rows = <ProfileIdentitiesCompanion>[];
    final cleared = <int>[];
    for (final item in items) {
      final identity = item.profileIdentity;
      if (identity == const ProfileIdentity()) {
        cleared.add(item.id);
      } else {
        rows.add(
          ProfileIdentitiesCompanion.insert(
            profileId: Value(item.id),
            hwid: Value(identity.hwid),
            deviceOs: Value(identity.deviceOs),
            osVersion: Value(identity.osVersion),
            deviceModel: Value(identity.deviceModel),
          ),
        );
      }
    }
    profileIdentities.deleteInChunks(
      batch,
      cleared,
      (t, ids) => t.profileId.isIn(ids),
    );
    batch.insertAllOnConflictUpdate(profileIdentities, rows);
  }

  /// The order [query] reads profiles back in.
  static int compare(Profile a, Profile b) => switch ((a.order, b.order)) {
    (final x?, final y?) when x != y => x.compareTo(y),
    (null, _?) => 1,
    (_?, null) => -1,
    _ => a.id.compareTo(b.id),
  };

  Future<void> putAll<T extends Table, D extends DataClass>(
    Iterable<Insertable<D>> items,
  ) async {
    await batch((b) async {
      putAllWithBatch(b, items);
    });
  }

  void putAllWithBatch<T extends Table, D extends DataClass>(
    Batch batch,
    Iterable<Insertable<D>> items,
  ) {
    batch.insertAllOnConflictUpdate(profiles, items);
  }

  Selectable<int> ids() {
    final query = profiles.selectOnly()..addColumns([profiles.id]);
    return query.map((row) => row.read(profiles.id)!);
  }

  Selectable<int> customIds() {
    final query = profiles.selectOnly()
      ..addColumns([profiles.id])
      ..where(profiles.type.equalsValue(ProfileType.custom));
    return query.map((row) => row.read(profiles.id)!);
  }

  Future<Profile?> get(int id) => query(id: id).getSingleOrNull();

  void setAllWithBatch(Batch batch, Iterable<Profile> profiles) {
    final List<ProfilesCompanion> items = [];
    final List<int> ids = [];
    profiles.forEachIndexed((index, profile) {
      ids.add(profile.id);
      items.add(profile.toCompanion(index));
    });

    this.profiles.setAll(batch, items, deleteFilter: (t) => t.id.isNotIn(ids));
    _saveIdentities(batch, profiles);
  }
}

extension RawProfilExt on RawProfile {
  Profile toProfile({
    ProfileIdentity profileIdentity = const ProfileIdentity(),
  }) {
    return Profile(
      id: id,
      type: type,
      label: label,
      currentGroupName: currentGroupName,
      url: url,
      ageSecretKey: ageSecretKey ?? '',
      lastUpdateDate: lastUpdateDate,
      autoUpdateDuration: Duration(milliseconds: autoUpdateDurationMillis),
      subscriptionInfo: subscriptionInfo,
      autoUpdate: autoUpdate,
      selectedMap: selectedMap,
      unfoldSet: unfoldSet,
      extendType: extendType,
      scriptId: scriptId,
      matchTarget: matchTarget,
      order: order,
      overrides: overrides ?? const ProfileOverrides(),
      providerHeaders: providerHeaders ?? const {},
      sendDeviceHeaders: sendDeviceHeaders,
      profileIdentity: profileIdentity,
    );
  }
}

extension ProfilesCompanionExt on Profile {
  ProfilesCompanion toCompanion([int? order]) {
    return ProfilesCompanion.insert(
      id: Value(id),
      type: type,
      label: label,
      currentGroupName: Value(currentGroupName),
      url: url,
      ageSecretKey: Value(ageSecretKey.isEmpty ? null : ageSecretKey),
      lastUpdateDate: Value(lastUpdateDate),
      autoUpdateDurationMillis: autoUpdateDuration.inMilliseconds,
      subscriptionInfo: Value(subscriptionInfo),
      autoUpdate: autoUpdate,
      selectedMap: selectedMap,
      unfoldSet: unfoldSet,
      extendType: extendType,
      scriptId: Value(scriptId),
      matchTarget: Value(matchTarget),
      order: Value(order ?? this.order),
      overrides: Value(overrides),
      providerHeaders: Value(providerHeaders.isEmpty ? null : providerHeaders),
      sendDeviceHeaders: Value(sendDeviceHeaders),
    );
  }
}
