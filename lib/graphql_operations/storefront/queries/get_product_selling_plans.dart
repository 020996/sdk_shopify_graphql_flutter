/// Query for a product's selling plans and which plans each variant takes
const String getProductSellingPlansQuery = r'''
query getProductSellingPlans($id: ID!) {
  product(id: $id) {
    requiresSellingPlan
    sellingPlanGroups(first: 5) {
      nodes {
        name
        sellingPlans(first: 10) {
          nodes {
            id
            name
            priceAdjustments {
              adjustmentValue {
                ... on SellingPlanPercentagePriceAdjustment { adjustmentPercentage }
              }
            }
          }
        }
      }
    }
    variants(first: 100) {
      nodes {
        id
        sellingPlanAllocations(first: 20) {
          nodes { sellingPlan { id } }
        }
      }
    }
  }
}
''';
