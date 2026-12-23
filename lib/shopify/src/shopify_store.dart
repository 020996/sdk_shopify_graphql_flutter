import 'dart:developer';

import 'package:shopify_flutter/enums/enums.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_all_collections_optimized.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_all_products_from_collection_by_id.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_all_products_on_query.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_collection_filters.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_collection_id_by_handle.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_collections_by_ids.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_gift_card_product_ids.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_product_by_handle.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_product_metafields.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_product_recommendations.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_product_selling_plans.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_products_by_ids.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_search_filters.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_shop.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_x_collections_and_n_products_sorted.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_x_products_after_cursor.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_x_products_after_cursor_within_collection.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/predictive_search.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/search_product.dart';
import 'package:shopify_flutter/graphql_operations/storefront/queries/get_x_products_on_query_after_cursor.dart';
import 'package:shopify_flutter/mixins/src/shopify_error.dart';
import 'package:shopify_flutter/models/src/collection/collections/collections.dart';
import 'package:shopify_flutter/models/src/predictive_search/predictive_search_result.dart';
import 'package:shopify_flutter/models/src/product/metafield/metafield.dart';
import 'package:shopify_flutter/models/src/product/metafield_identifier/metafield_identifier.dart';
import 'package:shopify_flutter/models/src/product/product.dart';
import 'package:shopify_flutter/models/src/product/product_filter/product_filter.dart';
import 'package:shopify_flutter/models/src/product/product_selling_plans/product_selling_plans.dart';
import 'package:shopify_flutter/models/src/product/products/products.dart';
import 'package:shopify_flutter/models/src/shop/shop.dart';
import 'package:graphql_flutter/graphql_flutter.dart';
import 'package:shopify_flutter/shopify/src/shopify_localization.dart';
import '../../graphql_operations/storefront/queries/get_featured_collections.dart';
import '../../graphql_operations/storefront/queries/get_n_products.dart';
import '../../graphql_operations/storefront/queries/get_products.dart';
import '../../models/src/collection/collection.dart';
import '../../shopify_config.dart';

/// ShopifyStore provides various methods related to the shopify store.
class ShopifyStore with ShopifyError {
  ShopifyStore._();

  /// Singleton instance of [ShopifyStore]
  static final ShopifyStore instance = ShopifyStore._();

  GraphQLClient? get _graphQLClient => ShopifyConfig.graphQLClient;

  /// Product metafield identifiers plus the standard review ones Judge.me
  /// writes and the app view count, so every product list carries them
  /// (see [Product.reviewRating], [Product.viewCount]).
  static List<Map<String, dynamic>> _withReviewMetafields(
          List<MetafieldIdentifier>? metafields) =>
      [
        ...?metafields,
        MetafieldIdentifier(namespace: 'reviews', key: 'rating'),
        MetafieldIdentifier(namespace: 'reviews', key: 'rating_count'),
        MetafieldIdentifier(namespace: 'mobile_app_builder', key: 'view_count'),
      ].map((e) => e.toJson()).toList();

  /// Returns a List of [Product].
  ///
  /// Simply returns all Products from your Store.
  Future<List<Product>> getAllProducts({
    bool reverse = false,
    List<MetafieldIdentifier>? metafields,
  }) async {
    List<Product> productList = [];
    Products tempProduct;
    String? cursor;
    WatchQueryOptions _options;
    do {
      _options = WatchQueryOptions(
        document: gql(getProductsQuery),
        variables: {
          'cursor': cursor,
          'reverse': reverse,
          'country': ShopifyLocalization.countryCode,
          'metafields': _withReviewMetafields(metafields),
        },
        fetchPolicy: ShopifyConfig.fetchPolicy,
      );
      final QueryResult result = await _graphQLClient!.query(_options);
      checkForError(result);
      tempProduct =
          (Products.fromGraphJson((result.data ?? const {})["products"] ?? {}));

      productList += tempProduct.productList;
      cursor = productList.isNotEmpty ? productList.last.cursor : '';
    } while ((tempProduct.hasNextPage == true));
    return productList;
  }

  /// Returns a List of [Product].
  ///
  /// Returns the first [limit] Products after the given [startCursor].
  /// [limit] has to be in the range of 0 and 250.
  Future<List<Product>> getXProductsAfterCursor(
    int limit,
    String startCursor, {
    bool reverse = false,
    SortKeyProduct sortKeyProduct = SortKeyProduct.TITLE,
    List<MetafieldIdentifier>? metafields,
  }) async {
    List<Product> productList = [];
    Products tempProduct;
    String cursor = startCursor;
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getXProductsAfterCursorQuery),
      variables: {
        'x': limit,
        'cursor': cursor,
        'reverse': reverse,
        'sortKey': sortKeyProduct.parseToString(),
        'country': ShopifyLocalization.countryCode,
        'metafields': _withReviewMetafields(metafields),
      },
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    tempProduct =
        (Products.fromGraphJson((result.data ?? const {})["products"] ?? {}));
    productList += tempProduct.productList;
    return productList;
  }

  /// Returns a List of [Product].
  ///
  /// Returns the Products associated to the given id's in [idList]
  Future<List<Product>?> getProductsByIds(
    List<String> idList, {
    List<MetafieldIdentifier>? metafields,
    String? countryCode,
  }) async {
    List<Product>? productList = [];
    final QueryOptions _options = WatchQueryOptions(
      document: gql(getProductsByIdsQuery),
      variables: {
        'ids': idList,
        'country': countryCode,
        'metafields': _withReviewMetafields(metafields),
      },
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    var response = result.data!;
    // var newResponse = {
    //   'edges': List.generate(response['nodes'].length,
    //       (index) => {'node': response['nodes'][index]})
    // };
    var newResponse = {
      'edges': List.generate(response['nodes'].length, (index) {
        var node = response['nodes'][index];
        return node != null ? {'node': node} : null;
      }).where((edge) => edge != null).toList()
    };
    productList = Products.fromGraphJson(newResponse).productList;
    return productList;
  }

  /// Returns Product.
  ///
  /// Returns Product by [handle]
  Future<Product?> getProductByHandle(String handle,
      {List<MetafieldIdentifier>? metafields}) async {
    final QueryOptions _options = WatchQueryOptions(
      document: gql(getProductByHandleQuery),
      variables: {
        'handle': handle,
        'country': ShopifyLocalization.countryCode,
        'metafields': _withReviewMetafields(metafields),
      },
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    var response = result.data!;
    if (response['productByHandle'] == null) {
      return null;
    }
    return Product.fromJson(response['productByHandle']);
  }

  /// Returns [n] Products.
  ///
  /// Returns the first [n] sorted by the [sortKey].
  /// [reverse] reverses the returned products if set on true.
  /// [SortKey] is an enum, example use cases:
  ///
  ///  SortKey.TITLE,
  ///  SortKey.PRODUCT_TYPE,
  ///  SortKey.VENDOR,
  ///  SortKey.UPDATED_AT,
  ///  SortKey.CREATED_AT,
  ///  SortKey.BEST_SELLING,
  ///  SortKey.PRICE,
  ///  SortKey.ID,
  ///  SortKey.RELEVANCE,
  Future<List<Product>?> getNProducts(
    int n, {
    bool? reverse,
    SortKeyProduct sortKey = SortKeyProduct.PRODUCT_TYPE,
    List<MetafieldIdentifier>? metafields,
  }) async {
    List<Product>? productList = [];
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getNProductsQuery),
      variables: {
        'n': n,
        'sortKey': sortKey.parseToString(),
        'reverse': reverse,
        'country': ShopifyLocalization.countryCode,
        'metafields': _withReviewMetafields(metafields),
      },
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    productList =
        (Products.fromGraphJson((result.data ?? const {})["products"] ?? {}))
            .productList;
    return productList;
  }

  /// Returns a list of recommended [Product] by given id.
  Future<Products> getProductRecommendations(
    String productId, {
    List<MetafieldIdentifier>? metafields,
  }) async {
    try {
      final WatchQueryOptions _options = WatchQueryOptions(
        document: gql(getProductRecommendationsQuery),
        variables: {
          'id': productId,
          'country': ShopifyLocalization.countryCode,
          'metafields': _withReviewMetafields(metafields),
        },
        fetchPolicy: ShopifyConfig.fetchPolicy,
      );
      final QueryResult result = await _graphQLClient!.query(_options);
      checkForError(result);
      var newResponse = List.generate(
          result.data!['productRecommendations']?.length ?? 0,
          (index) => {
                "node":
                    (result.data!['productRecommendations'] ?? const {})[index]
              });
      var tempProducts = {"edges": newResponse};
      return Products.fromGraphJson(tempProducts);
    } catch (e) {
      log(e.toString());
    }
    return Products(productList: [], hasNextPage: false);
  }

  /// Returns a List of [Collection]
  Future<List<Collection>?> getCollectionsByIds(
    List<String> idList, {
    List<MetafieldIdentifier>? metafields,
  }) async {
    try {
      final WatchQueryOptions _options = WatchQueryOptions(
        document: gql(getCollectionsByIdsQuery),
        variables: {
          'ids': idList,
          'metafields': metafields != null
              ? metafields.map((e) => e.toJson()).toList()
              : [],
        },
        fetchPolicy: ShopifyConfig.fetchPolicy,
      );
      final QueryResult result = await _graphQLClient!.query(_options);
      checkForError(result);
      var newResponse = List.generate(result.data!['nodes']?.length ?? 0,
          (index) => {"node": (result.data!['nodes'] ?? const {})[index]});
      var tempCollection = {"edges": newResponse};
      return Collections.fromGraphJson(tempCollection).collectionList;
    } catch (e) {
      log(e.toString());
    }
    return [Collection.fromJson({})];
  }

  /// Returns the Shop.
  Future<Shop> getShop() async {
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getShopQuery),
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    return Shop.fromJson(result.data!['shop']);
  }

  /// Returns a collection by handle.
  @Deprecated('Use [getCollectionById]')
  Future<Collection> getCollectionByHandle(
    String collectionName, {
    List<MetafieldIdentifier>? metafields,
  }) async {
    try {
      final WatchQueryOptions _options = WatchQueryOptions(
        document: gql(getFeaturedCollectionQuery),
        variables: {
          'query': collectionName,
          'country': ShopifyLocalization.countryCode,
          'metafields': metafields != null
              ? metafields.map((e) => e.toJson()).toList()
              : [],
        },
        fetchPolicy: ShopifyConfig.fetchPolicy,
      );
      final QueryResult result = await _graphQLClient!.query(_options);
      checkForError(result);
      return Collections.fromGraphJson(result.data!['collections'])
          .collectionList[0];
    } catch (e) {
      log(e.toString());
    }
    return Collection.fromGraphJson({});
  }

  /// Returns a collection by id.
  Future<Collection?> getCollectionById(
    String collectionId, {
    List<MetafieldIdentifier>? metafields,
  }) async {
    try {
      final WatchQueryOptions _options = WatchQueryOptions(
        document: gql(getCollectionsByIdsQuery),
        variables: {
          'ids': [collectionId],
          'metafields': metafields != null
              ? metafields.map((e) => e.toJson()).toList()
              : [],
        },
        fetchPolicy: ShopifyConfig.fetchPolicy,
      );
      final QueryResult result = await _graphQLClient!.query(_options);
      checkForError(result);
      return Collection.fromGraphJson(result.data!);
    } catch (e) {
      log(e.toString());
    }
    return null;
  }

  /// Returns all available collections.
  ///
  /// Tip: When editing Collections you can choose on which channel or app you want to make them available.
  Future<List<Collection>> getAllCollections({
    SortKeyCollection sortKeyCollection = SortKeyCollection.UPDATED_AT,
    bool reverse = false,
    List<MetafieldIdentifier>? metafields,
  }) async {
    List<Collection> collectionList = [];
    Collections tempCollection;
    String? cursor;
    WatchQueryOptions _options;
    do {
      _options = WatchQueryOptions(
        document: gql(getAllCollectionsOptimizedQuery),
        variables: {
          'cursor': cursor,
          'sortKey': sortKeyCollection.parseToString(),
          'reverse': reverse,
          'metafields': metafields != null
              ? metafields.map((e) => e.toJson()).toList()
              : [],
        },
        fetchPolicy: ShopifyConfig.fetchPolicy,
      );
      final QueryResult result = await _graphQLClient!.query(_options);
      checkForError(result);
      tempCollection = (Collections.fromGraphJson(
          (result.data ?? const {})['collections'] ?? {}));
      collectionList.addAll(tempCollection.collectionList);
      cursor = collectionList.isNotEmpty ? collectionList.last.cursor : '';
    } while ((tempCollection.hasNextPage == true));
    return collectionList;
  }

  /// Returns N products from each X collections.
  ///
  /// Tip: When editing Collections you can choose on which channel or app you want to make them available.
  Future<List<Collection>?> getXCollectionsAndNProductsSorted(
    int n,
    int x, {
    SortKeyProductCollection sortKeyProductCollection =
        SortKeyProductCollection.CREATED,
    SortKeyCollection sortKeyCollection = SortKeyCollection.UPDATED_AT,
    bool reverse = false,
    List<MetafieldIdentifier>? productMetafields,
    List<MetafieldIdentifier>? collectionMetafields,
  }) async {
    List<Collection>? collectionList;
    String? cursor;
    WatchQueryOptions _options;
    _options = WatchQueryOptions(
      document: gql(getXCollectionsAndNProductsSortedQuery),
      variables: {
        'cursor': cursor,
        'sortKey': sortKeyCollection.parseToString(),
        'reverse': reverse,
        'sortKeyProduct': sortKeyProductCollection.parseToString(),
        'x': x,
        'n': n,
        'country': ShopifyLocalization.countryCode,
        'productMetafields': _withReviewMetafields(productMetafields),
        'collectionMetafields': collectionMetafields != null
            ? collectionMetafields.map((e) => e.toJson()).toList()
            : [],
      },
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    collectionList = (Collections.fromGraphJson(
            (result.data ?? const {})['collections'] ?? {}))
        .collectionList;
    return collectionList;
  }

  /// Returns a List of [Product].
  ///
  /// Returns all Products from the [Collection] with the [id].
  Future<List<Product>> getAllProductsFromCollectionById(
    String id, {
    SortKeyProductCollection sortKeyProductCollection =
        SortKeyProductCollection.CREATED,
    List<MetafieldIdentifier>? metafields,
  }) async {
    String? cursor;
    List<Product> productList = [];
    Collection collection;
    QueryOptions _options;
    do {
      _options = WatchQueryOptions(
        document: gql(getAllProductsFromCollectionByIdQuery),
        variables: {
          'id': id,
          'cursor': cursor,
          'sortKey': sortKeyProductCollection.parseToString(),
          'country': ShopifyLocalization.countryCode,
          'metafields': _withReviewMetafields(metafields),
        },
        fetchPolicy: ShopifyConfig.fetchPolicy,
      );
      final QueryResult result = await _graphQLClient!.query(_options);
      checkForError(result);
      productList
          .addAll(Collection.fromGraphJson(result.data!).products.productList);
      collection = (Collection.fromGraphJson(result.data!));
      cursor = productList.isNotEmpty ? productList.last.cursor : '';
    } while (collection.products.hasNextPage == true);
    return productList;
  }

  /// Returns the id (GID) of the collection with [handle], or null when no
  /// collection has that handle.
  Future<String?> getCollectionIdByHandle(String handle) async {
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getCollectionIdByHandleQuery),
      variables: {'handle': handle},
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    return result.data?['collection']?['id'] as String?;
  }

  /// Returns the selling plans of the product [id], or null when not found.
  Future<ProductSellingPlans?> getProductSellingPlans(String id) async {
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getProductSellingPlansQuery),
      variables: {'id': id},
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    final product = result.data?['product'];
    return product is Map
        ? ProductSellingPlans.fromJson(Map<String, dynamic>.from(product))
        : null;
  }

  /// Returns product [id]'s metafields for [identifiers]; unset or not
  /// Storefront-readable ones are left out.
  Future<List<Metafield>> getProductMetafields(
    String id,
    List<MetafieldIdentifier> identifiers,
  ) async {
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getProductMetafieldsQuery),
      variables: {
        'id': id,
        'identifiers': identifiers.map((e) => e.toJson()).toList(),
      },
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    return [
      for (final m in result.data?['product']?['metafields'] ?? const [])
        if (m != null) Metafield.fromGraphJson(m),
    ];
  }

  /// Returns the ids in [idList] that are gift card products.
  Future<Set<String>> getGiftCardProductIds(List<String> idList) async {
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getGiftCardProductIdsQuery),
      variables: {'ids': idList},
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    return {
      for (final n in result.data?['nodes'] as List? ?? const [])
        if (n is Map && n['isGiftCard'] == true) '${n['id']}',
    };
  }

  /// Returns the available product [ProductFilter]s (facets) of a collection.
  ///
  /// [handle] is the collection handle (e.g. `all`).
  /// [limit] is how many products Shopify samples to build the filters.
  Future<List<ProductFilter>> getCollectionFilters(
    String handle, {
    int limit = 250,
  }) async {
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getCollectionFiltersQuery),
      variables: {
        'handle': handle,
        'limit': limit,
        'country': ShopifyLocalization.countryCode,
      },
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    final filters = (result.data?['collection']?['products']?['filters']
            as List<dynamic>?) ??
        const [];
    return filters
        .map((e) => ProductFilter.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Returns the available product [ProductFilter]s (facets) for a search
  /// [query] (the `search` connection exposes its own `productFilters`).
  Future<List<ProductFilter>> getSearchFilters(String query) async {
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getSearchFiltersQuery),
      variables: {
        'query': query,
        'country': ShopifyLocalization.countryCode,
      },
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    final filters =
        (result.data?['search']?['productFilters'] as List<dynamic>?) ??
            const [];
    return filters
        .map((e) => ProductFilter.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Returns a List of [Product].
  ///
  /// Returns the first [limit] Products after the given [startCursor].
  /// [limit] has to be in the range of 0 and 250.
  ///
  /// [filters] is a Map of String and dynmaic, example:
  ///
  /// {"price": {"min":100, "max":500} } gets products with a price between 100 and 500
  ///
  /// {"price": {"min":100, "max":500}, "available": true} } gets products with a price between 100 and 500 which are available
  ///
  /// { "variantOption": { "name": "color", "value": "blue" } } gets products with a variant option with name "color" and value "blue"
  ///
  /// for more information about filters visit:
  ///
  /// 1. https://shopify.dev/docs/custom-storefronts/building-with-the-storefront-api/products-collections/filter-products#step-1-query-products
  ///
  /// 2. https://shopify.dev/docs/api/storefront/2024-07/input-objects/productfilter
  Future<Products> getXProductsAfterCursorWithinCollection(
    String id,
    int limit, {
    String? startCursor,
    SortKeyProductCollection sortKey = SortKeyProductCollection.BEST_SELLING,
    bool reverse = false,
    List<Map<String, dynamic>>? filters,
    List<MetafieldIdentifier>? metafields,
    String? countryCode,
  }) async {
    String? cursor = startCursor;
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getXProductsAfterCursorWithinCollectionQuery),
      variables: {
        'id': id,
        'cursor': cursor,
        'limit': limit,
        'sortKey': sortKey.parseToString(),
        'reverse': reverse,
        'filters': filters ?? const [],
        'country': countryCode,
        'metafields': _withReviewMetafields(metafields),
      },
      // noCache: facet counts must reflect THIS query. cacheAndNetwork returns
      // a stale eager (previous-query) result, so counts lag one search.
      fetchPolicy: FetchPolicy.noCache,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    return (Collection.fromGraphJson(result.data!)).products;
  }

  /// Returns a List of [Product].
  ///
  /// Returns the first [limit] Products after the given [startCursor].
  ///
  /// [limit] has to be in the range of 0 and 250.
  /// [prefix] turns on a partial-word match on the last term.
  ///
  /// [unavailableProducts] is how Shopify itself hides or demotes out-of-stock
  /// products — prefer it over an `available: true` entry in [filters], which
  /// also locks the Availability facet.
  ///
  /// The `*First` arguments and the two `include*` flags size the product
  /// payload. Shopify prices a query on the values a caller ASKS for, so a
  /// results grid showing a thumbnail and a price should not pay for 250
  /// images, 250 media and 250 selling plans per product. Defaults keep the
  /// historical shape.
  Future<Products?> searchProducts(
    String query, {
    int limit = 15,
    String? startCursor,
    SearchSortKeys sortKey = SearchSortKeys.RELEVANCE,
    bool reverse = false,
    List<Map<String, dynamic>>? filters,
    List<MetafieldIdentifier>? metafields,
    String? countryCode,
    SearchPrefixQueryType? prefix,
    SearchUnavailableProductsType? unavailableProducts,
    int imagesFirst = 250,
    int mediaFirst = 250,
    int variantsFirst = 250,
    int collectionsFirst = 250,
    int sellingPlansFirst = 250,
    bool includeMedia = true,
    bool includeSellingPlans = true,
  }) async {
    String? cursor = startCursor;
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getSearchedProducts),
      variables: {
        'query': query,
        'cursor': cursor,
        'limit': limit,
        'sortKey': sortKey.parseToString(),
        'reverse': reverse,
        'filters': filters ?? const [],
        'country': countryCode,
        'prefix': prefix?.parseToString(),
        'unavailableProducts': unavailableProducts?.parseToString(),
        'imagesFirst': imagesFirst,
        'mediaFirst': mediaFirst,
        'variantsFirst': variantsFirst,
        'collectionsFirst': collectionsFirst,
        'sellingPlansFirst': sellingPlansFirst,
        'includeMedia': includeMedia,
        'includeSellingPlans': includeSellingPlans,
        'metafields': _withReviewMetafields(metafields),
      },
      // noCache: facet counts must reflect THIS query. cacheAndNetwork returns
      // a stale eager (previous-query) result, so counts lag one search.
      fetchPolicy: FetchPolicy.noCache,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    return Products.fromGraphJson(result.data?['search']);
  }

  /// Type-ahead suggestions for [query]: suggested terms, products and
  /// collections, each parsed into the same model the rest of the package
  /// returns, so a suggestion row can show an image and a price and a tap can
  /// open it without a second fetch.
  ///
  /// Pages and articles are not offered: they need the
  /// `unauthenticated_read_content` access scope, and Shopify rejects the
  /// WHOLE query when a SELECTED field is out of scope, so asking for them on
  /// a token that cannot read them would cost every other suggestion too.
  ///
  /// Never cached: the payload carries no `id`, so a normalised cache cannot
  /// store it and a cached round trip reads back as null.
  ///
  /// [searchableFields] narrows matching, e.g. `[VARIANTS_BARCODE]` for a
  /// scanned barcode; null keeps Shopify's defaults.
  Future<PredictiveSearchResult> predictiveSearch(
    String query, {
    int limit = 5,
    List<PredictiveSearchType> types = PredictiveSearchType.values,
    SearchUnavailableProductsType? unavailableProducts,
    List<SearchableField>? searchableFields,
    String? countryCode,
  }) async {
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getPredictiveSearch),
      variables: {
        'query': query,
        'limit': limit,
        'types': types.map((e) => e.parseToString()).toList(),
        'unavailableProducts': unavailableProducts?.parseToString(),
        'searchableFields':
            searchableFields?.map((e) => e.parseToString()).toList(),
        'country': countryCode,
      },
      fetchPolicy: FetchPolicy.noCache,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    return PredictiveSearchResult.fromGraphJson(result.data ?? const {});
  }

  /// Type-ahead via `search` + `collections` for locales [predictiveSearch]
  /// does not serve. [languageCode] like `ar` or `pt-BR`.
  Future<PredictiveSearchResult> searchSuggestions(
    String query, {
    int limit = 5,
    bool withProducts = true,
    bool withCollections = true,
    SearchUnavailableProductsType? unavailableProducts,
    String? countryCode,
    String? languageCode,
  }) async {
    if (!withProducts && !withCollections) return PredictiveSearchResult();
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getSearchSuggestions),
      variables: {
        'query': query,
        'collectionQuery': 'title:${query.replaceAll('"', '')}*',
        'limit': limit,
        'withProducts': withProducts,
        'withCollections': withCollections,
        'unavailableProducts': unavailableProducts?.parseToString(),
        'country': countryCode,
        'language': languageCode?.toUpperCase().replaceAll('-', '_'),
      },
      fetchPolicy: FetchPolicy.noCache,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    final data = result.data ?? const {};
    return PredictiveSearchResult.fromGraphJson({
      'predictiveSearch': {
        'products': data['search']?['nodes'],
        'collections': data['collections']?['nodes'],
      },
    });
  }

  /// How many products match [query], with no product payload attached.
  ///
  /// Null when the answer did not come back — callers must not read that as
  /// "no results".
  Future<int?> searchTotalCount(
    String query, {
    SearchUnavailableProductsType? unavailableProducts,
    String? countryCode,
  }) async {
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getSearchTotalCount),
      variables: {
        'query': query,
        'unavailableProducts': unavailableProducts?.parseToString(),
        'country': countryCode,
      },
      fetchPolicy: FetchPolicy.noCache,
    );
    final QueryResult result = await _graphQLClient!.query(_options);
    checkForError(result);
    return (result.data?['search'] as Map<String, dynamic>?)?['totalCount']
        as int?;
  }

  /// Returns a List of [Product].
  ///
  /// Gets all [Product] from a [query] search sorted by [sortKey].
  Future<List<Product>> getAllProductsOnQuery(
    String cursor,
    String query, {
    SortKeyProduct? sortKey,
    bool reverse = false,
    List<MetafieldIdentifier>? metafields,
  }) async {
    String? cursor;
    List<Product> productList = [];
    Products products;
    WatchQueryOptions _options;
    do {
      _options = WatchQueryOptions(
        document: gql(getAllProductsOnQueryQuery),
        variables: {
          'cursor': cursor,
          'sortKey': sortKey?.parseToString(),
          'query': query,
          'reverse': reverse,
          'country': ShopifyLocalization.countryCode,
          'metafields': _withReviewMetafields(metafields),
        },
        fetchPolicy: ShopifyConfig.fetchPolicy,
      );
      final QueryResult result = await _graphQLClient!.query(_options);
      checkForError(result);
      productList.addAll(
          (Products.fromGraphJson((result.data!)['products'])).productList);
      products =
          (Products.fromGraphJson((result.data ?? const {})['products']));
      cursor = productList.isNotEmpty ? productList.last.cursor : '';
    } while (products.hasNextPage == true);
    return productList;
  }

  /// Returns a List of [Product].
  ///
  /// Gets [limit] amount of [Product] from the [query] search, sorted by [sortKey].
  Future<Products?> getXProductsOnQueryAfterCursor(
    String query,
    int limit,
    String? cursor, {
    SortKeyProduct? sortKey,
    bool reverse = false,
    List<MetafieldIdentifier>? metafields,
  }) async {
    final WatchQueryOptions _options = WatchQueryOptions(
      document: gql(getXProductsOnQueryAfterCursorQuery),
      variables: {
        if (cursor != null) 'cursor': cursor,
        'limit': limit,
        'sortKey': sortKey?.parseToString(),
        'query': query,
        'reverse': reverse,
        'country': ShopifyLocalization.countryCode,
        'metafields': _withReviewMetafields(metafields),
      },
      fetchPolicy: ShopifyConfig.fetchPolicy,
    );
    final QueryResult result =
        await ShopifyConfig.graphQLClient!.query(_options);
    checkForError(result);
    return Products.fromGraphJson((result.data ?? const {})['products']);
  }
}
