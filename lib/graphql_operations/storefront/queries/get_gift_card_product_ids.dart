/// Query to tell which of the given products are gift cards
const String getGiftCardProductIdsQuery = r'''
query getGiftCardProductIds($ids: [ID!]!) {
  nodes(ids: $ids) {
    ... on Product {
      id
      isGiftCard
    }
  }
}
''';
