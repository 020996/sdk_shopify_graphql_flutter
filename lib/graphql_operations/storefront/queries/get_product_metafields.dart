/// Query to get the given metafields of a product
const String getProductMetafieldsQuery = r'''
query getProductMetafields($id: ID!, $identifiers: [HasMetafieldsIdentifier!]!) {
  product(id: $id) {
    metafields(identifiers: $identifiers) {
      id
      namespace
      key
      type
      value
    }
  }
}
''';
