import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show Override;
import 'package:linca_otaku_support/core/auth/providers.dart';
import 'package:linca_otaku_support/core/models/linca_user.dart';
import 'package:linca_otaku_support/core/network/controller/badge_controller.dart';
import 'package:linca_otaku_support/core/network/controller/group_controller.dart';
import 'package:linca_otaku_support/core/network/controller/user_controller.dart';
import 'package:linca_otaku_support/core/network/model/group.dart';
import 'package:linca_otaku_support/core/network/model/linca_badge.dart';
import 'package:linca_otaku_support/core/network/model/user.dart';
import 'package:linca_otaku_support/core/network/providers.dart';
import 'package:linca_otaku_support/core/network/repository/badge_repository.dart';
import 'package:linca_otaku_support/core/network/repository/friend_repository.dart';
import 'package:linca_otaku_support/core/network/repository/group_repository.dart';
import 'package:linca_otaku_support/core/network/repository/user_repository.dart';
import 'package:mocktail/mocktail.dart';

class _AuthUser extends Mock implements auth.User {}

class _Users extends Mock implements UserRepository {}

class _Friends extends Mock implements FriendRepository {}

class _Badges extends Mock implements BadgeRepository {}

class _Groups extends Mock implements GroupRepository {}

class _UserController extends UserController {
  @override
  Future<LincaUser> build() async => buildImpl();
}

class _GroupController extends GroupController {
  @override
  List<Group> build() => <Group>[];
}

class _BadgeController extends BadgeController {
  @override
  List<LincaBadge> build() => const <LincaBadge>[LincaBadge(slug: 'fav')];
}

void main() {
  test('startup keeps favorites without loading friends or earned badges',
      () async {
    final _AuthUser authUser = _AuthUser();
    final _Users users = _Users();
    final _Friends friends = _Friends();
    final _Badges badges = _Badges();
    when(() => authUser.uid).thenReturn('me');
    when(() => users.fetchUserData('me')).thenAnswer((_) async =>
        const User(id: 'me', favoriteBadges: <String>['fav', '', '']));
    when(() => friends.uid).thenReturn('me');
    when(() => friends.fetch())
        .thenAnswer((_) async => const <User>[User(id: 'friend')]);
    final ProviderContainer container = ProviderContainer(
      retry: (_, __) => null,
      overrides: <Override>[
      authStateProvider
          .overrideWith((Ref ref) => Stream<auth.User?>.value(authUser)),
      userRepositoryProvider.overrideWithValue(users),
      friendRepositoryProvider.overrideWithValue(friends),
      badgeRepositoryProvider.overrideWithValue(badges),
      groupRepositoryProvider.overrideWithValue(_Groups()),
      groupControllerProvider.overrideWith(_GroupController.new),
      badgeControllerProvider.overrideWith(_BadgeController.new),
      userControllerProvider.overrideWith(_UserController.new),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(userControllerProvider, (_, __) {});
    addTearDown(subscription.close);
    final LincaUser user = await container.read(userControllerProvider.future);
    expect(user.favoriteBadges.badge01?.slug, 'fav');
    verifyNever(() => friends.fetch());
    verifyZeroInteractions(badges);
    await container.read(userControllerProvider.notifier).updateFriends();
    expect(
        container.read(userControllerProvider).requireValue.friends.single.id,
        'friend');
    verify(() => friends.fetch()).called(1);
  });

  test('check-in watches one badge; list loads only when requested', () async {
    final _Badges badges = _Badges();
    when(() => badges.watchCheckIn('today'))
        .thenAnswer((_) => Stream<bool>.value(true));
    when(() => badges.acquiredBadgeIds())
        .thenAnswer((_) async => <String>{'today', 'other'});
    final ProviderContainer container = ProviderContainer(overrides: <Override>[
      badgeRepositoryProvider.overrideWithValue(badges),
    ]);
    addTearDown(container.dispose);
    final subscription = container.listen(checkInProvider('today'), (_, __) {});
    addTearDown(subscription.close);
    expect(await container.read(checkInProvider('today').future), isTrue);
    verifyNever(() => badges.acquiredBadgeIds());
    expect(await container.read(acquiredBadgeIdsProvider.future),
        <String>{'today', 'other'});
    verify(() => badges.acquiredBadgeIds()).called(1);
  });
}
