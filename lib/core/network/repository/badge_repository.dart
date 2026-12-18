import 'package:cloud_firestore/cloud_firestore.dart';

import '../../constants/app_constants.dart';
import '../model/linca_badge.dart';
import 'firestore_repository.dart';

class BadgeRepository extends FirestoreRepository<LincaBadge> {
  BadgeRepository({
    required super.uid,
    required super.fireStore,
    required super.preferences,
  });

  @override
  Future<List<LincaBadge>> fetch() => fetchAll(
        collectionPath: AppConstants.badgeCollectionPath,
        lastUpdatedAtKey: AppConstants.badgeLastUpdatedAtKey,
        fromJson: (Map<String, dynamic> json) => LincaBadge.fromJson(json),
      );

  @override
  Future<List<LincaBadge>> get() => fetchAllFromCache(
        collectionPath: AppConstants.badgeCollectionPath,
        fromJson: (Map<String, dynamic> json) => LincaBadge.fromJson(json),
      );

  CollectionReference<Map<String, dynamic>> get _acquired => fireStore
      .collection(AppConstants.userCollectionPath)
      .doc(uid)
      .collection(AppConstants.badgeCollectionPath);

  Future<Set<String>> acquiredBadgeIds() async {
    if (uid == null) return <String>{};
    final QuerySnapshot<Map<String, dynamic>> result = await _acquired.get();
    return result.docs
        .map((DocumentSnapshot<Map<String, dynamic>> doc) => doc.id)
        .toSet();
  }

  Stream<bool> watchCheckIn(String badgeId) {
    if (uid == null || badgeId.isEmpty) return Stream<bool>.value(false);
    return _acquired.doc(badgeId).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> doc) => doc.exists,
        );
  }

  Future<void> acquireBadge(String badgeId) async {
    if (uid == null || badgeId.isEmpty) return;
    await _acquired.doc(badgeId).set(<String, dynamic>{
      'achievedAt': FieldValue.serverTimestamp(),
    });
  }
}
