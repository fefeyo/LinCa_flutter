// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linca_otaku_support/core/network/model/user.dart';
import 'package:linca_otaku_support/core/network/repository/friend_repository.dart';
import 'package:linca_otaku_support/core/utils/preferences_service.dart';
import 'package:mocktail/mocktail.dart';

class _Store extends Mock implements FirebaseFirestore {}

class _Prefs extends Mock implements PreferencesService {}

class _Collection extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

class _Ref extends Mock implements DocumentReference<Map<String, dynamic>> {}

class _Snapshot extends Mock implements QuerySnapshot<Map<String, dynamic>> {}

class _Meta extends Mock implements SnapshotMetadata {}

class _Doc extends Mock
    implements QueryDocumentSnapshot<Map<String, dynamic>> {}

_Snapshot _snapshot(List<String> ids, {bool cached = false}) {
  final _Snapshot result = _Snapshot();
  final _Meta meta = _Meta();
  when(() => meta.isFromCache).thenReturn(cached);
  when(() => result.metadata).thenReturn(meta);
  final List<_Doc> docs = ids.map((String id) {
    final _Doc doc = _Doc();
    when(() => doc.id).thenReturn(id);
    when(() => doc.data()).thenReturn(<String, dynamic>{});
    return doc;
  }).toList();
  when(() => result.docs).thenReturn(docs);
  return result;
}

void main() {
  const GetOptions cache = GetOptions(source: Source.cache);
  late _Collection users;
  late _Collection links;
  late FriendRepository repository;
  setUp(() {
    final _Store store = _Store();
    users = _Collection();
    links = _Collection();
    final _Ref me = _Ref();
    when(() => store.collection('users')).thenReturn(users);
    when(() => users.doc('me')).thenReturn(me);
    when(() => me.collection('friends')).thenReturn(links);
    repository =
        FriendRepository(uid: 'me', fireStore: store, preferences: _Prefs());
  });

  test('empty server membership does not restore cached friends', () async {
    when(() => links.get()).thenAnswer((_) async => _snapshot(<String>[]));
    expect(await repository.fetch(), isEmpty);
    verifyNever(() => links.get(cache));
  });

  test('only missing profiles are requested from the server', () async {
    final _Collection local = _Collection();
    final _Collection remote = _Collection();
    final List<String> ids = <String>['a', 'b'];
    when(() => links.get()).thenAnswer((_) async => _snapshot(ids));
    when(() => users.where(FieldPath.documentId, whereIn: ids))
        .thenReturn(local);
    when(() => local.get(cache))
        .thenAnswer((_) async => _snapshot(<String>['b']));
    when(() => users.where(FieldPath.documentId, whereIn: <String>['a']))
        .thenReturn(remote);
    when(() => remote.get(const GetOptions()))
        .thenAnswer((_) async => _snapshot(<String>['a']));
    expect((await repository.fetch()).map((User u) => u.id), ids);
    verify(() => remote.get(const GetOptions())).called(1);
  });

  test('31 cached profiles are split without remote profile reads', () async {
    final List<String> ids = List<String>.generate(31, (int i) => 'u$i');
    when(() => links.get()).thenAnswer((_) async => _snapshot(ids));
    for (final List<String> batch in <List<String>>[
      ids.sublist(0, 30),
      ids.sublist(30)
    ]) {
      final _Collection query = _Collection();
      when(() => users.where(FieldPath.documentId, whereIn: batch))
          .thenReturn(query);
      when(() => query.get(cache)).thenAnswer((_) async => _snapshot(batch));
    }
    expect((await repository.fetch()).map((User u) => u.id), ids);
  });
}
