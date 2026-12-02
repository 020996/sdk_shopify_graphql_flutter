/// Query to resolve a collection handle to its id
const String getCollectionIdByHandleQuery = r'''
query getCollectionIdByHandle($handle: String!) {
  collection(handle: $handle) {
    id
  }
}
''';
