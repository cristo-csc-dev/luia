/// The public routes are top-level routes, without the internal /home prefix.
String locationFromSharedUri(Uri uri) {
  final path = uri.path.isEmpty || uri.path == '/' ? '/home' : uri.path;
  return Uri(path: path, query: uri.hasQuery ? uri.query : null).toString();
}

Uri sharedWishLink({
  required String wishItemId,
  String? wishListId,
  String? ownerId,
}) {
  return Uri(
    scheme: 'https',
    host: 'www.luia.app',
    pathSegments: wishListId == null
        ? ['wish', wishItemId]
        : ['list', wishListId, 'wish', wishItemId],
    queryParameters: {
      if (wishListId != null && ownerId != null) 'ownerId': ownerId,
      'utm_source': 'share',
      'utm_medium': 'app',
      'utm_campaign': 'share_button',
      'utm_content': wishListId == null ? 'global_detail' : 'list_detail',
      'utm_term': wishItemId,
    },
  );
}
