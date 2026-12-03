import 'package:flutter_test/flutter_test.dart';
import 'package:luia/utils/shared_wish_link.dart';

void main() {
  test('global share opens the top-level wish route', () {
    final link = sharedWishLink(wishItemId: 'global-wish');
    expect(link.path, '/wish/global-wish');
    expect(locationFromSharedUri(link), '/wish/global-wish?${link.query}');
  });

  test('list share preserves the owner and tracking through login', () {
    final link = sharedWishLink(
      wishItemId: 'wish',
      wishListId: 'list',
      ownerId: 'another-user',
    );
    final location = locationFromSharedUri(link);
    expect(Uri.parse(location).path, '/list/list/wish/wish');
    expect(Uri.parse(location).queryParameters['ownerId'], 'another-user');
    final login = Uri(path: '/login', queryParameters: {'from': location});
    expect(login.queryParameters['from'], location);
    expect(Uri.parse(location).queryParameters['utm_source'], 'share');
  });

  test('existing links and internal routes retain their paths', () {
    for (final path in [
      '/wish/old',
      '/list/list/wish/old',
      '/home/contacts',
      '/login',
    ]) {
      expect(
        locationFromSharedUri(Uri.parse('https://www.luia.app$path')),
        path,
      );
    }
    expect(locationFromSharedUri(Uri.parse('https://www.luia.app/')), '/home');
  });
}
