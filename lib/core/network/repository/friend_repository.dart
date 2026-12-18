import 'package:collection/collection.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:linca_otaku_support/core/constants/app_constants.dart';
import 'package:linca_otaku_support/core/network/repository/firestore_repository.dart';

import '../model/user.dart';

class FriendRepository extends FirestoreRepository<User> {
  FriendRepository({
    required super.uid,
    required super.fireStore,
    required super.preferences,
  });

  Future<void> registerFriend(String friendUid) async {
    if (uid == null) return;

    final FieldValue date = FieldValue.serverTimestamp();
    // 自分の友達リストに追加
    final DocumentReference<Map<String, dynamic>> document = fireStore
        .collection(AppConstants.userCollectionPath)
        .doc(uid)
        .collection(AppConstants.friendCollectionPath)
        .doc(friendUid);
    await document.set(<String, dynamic>{
      'updatedAt': date,
    });

    // 友達の友達リストに追加
    final DocumentReference<Map<String, dynamic>> friendDocument = fireStore
        .collection(AppConstants.userCollectionPath)
        .doc(friendUid)
        .collection(AppConstants.friendCollectionPath)
        .doc(uid);
    await friendDocument.set(<String, dynamic>{
      'updatedAt': date,
    });
  }

  @override
  Future<List<User>> fetch() => _load(cacheOnly: false);

  @override
  Future<List<User>> get() => _load(cacheOnly: true);

  Future<List<User>> _load({required bool cacheOnly}) async {
    if (uid == null) return <User>[];
    const GetOptions cache = GetOptions(source: Source.cache);
    final CollectionReference<Map<String, dynamic>> users =
        fireStore.collection(AppConstants.userCollectionPath);
    final CollectionReference<Map<String, dynamic>> links =
        users.doc(uid).collection(AppConstants.friendCollectionPath);
    // A complete snapshot replaces membership. Unioning it with the cache
    // can resurrect removed friends and duplicate IDs in whereIn.
    final QuerySnapshot<Map<String, dynamic>> snapshot =
        cacheOnly ? await links.get(cache) : await links.get();
    final List<String> ids = snapshot.docs
        .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) => doc.id)
        .toList();
    final Map<String, User> profiles = <String, User>{};

    Future<void> readProfiles(List<String> batch, GetOptions options) async {
      final QuerySnapshot<Map<String, dynamic>> result =
          await users.where(FieldPath.documentId, whereIn: batch).get(options);
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in result.docs) {
        profiles[doc.id] = User.fromJson(doc.data()).copyWith(id: doc.id);
      }
    }

    // Keep each document-ID query within Firestore's disjunction limit.
    for (final List<String> batch in ids.slices(30)) {
      await readProfiles(batch, cache);
      if (cacheOnly || snapshot.metadata.isFromCache) continue;
      final List<String> missing =
          batch.where((String id) => !profiles.containsKey(id)).toList();
      if (missing.isNotEmpty) await readProfiles(missing, const GetOptions());
    }
    return ids.map((String id) => profiles[id]).whereType<User>().toList();
  }
}
