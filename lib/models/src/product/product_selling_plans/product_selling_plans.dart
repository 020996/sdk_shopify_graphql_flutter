import 'package:shopify_flutter/models/src/product/selling_plan_allocation/selling_plan/selling_plan.dart';

/// A product's selling plans (subscriptions) and the plans each variant takes
class ProductSellingPlans {
  /// The ProductSellingPlans constructor
  const ProductSellingPlans({
    this.requiresSellingPlan = false,
    this.plans = const [],
    this.variantPlanIds = const {},
  });

  /// True when the product can only be bought on a selling plan
  final bool requiresSellingPlan;

  /// Every plan, group order then plan order
  final List<SellingPlan> plans;

  /// Variant id to the ids of the plans it can be bought with
  final Map<String, Set<String>> variantPlanIds;

  /// The ProductSellingPlans from the `product` node of `getProductSellingPlansQuery`
  factory ProductSellingPlans.fromJson(Map<String, dynamic> json) {
    List<dynamic> nodes(dynamic connection) =>
        (connection is Map ? connection['nodes'] : null) as List? ?? const [];
    return ProductSellingPlans(
      requiresSellingPlan: json['requiresSellingPlan'] ?? false,
      plans: [
        for (final group in nodes(json['sellingPlanGroups']))
          for (final plan in nodes(group?['sellingPlans']))
            if (plan != null)
              SellingPlan.fromJson(Map<String, dynamic>.from(plan)),
      ],
      variantPlanIds: {
        for (final variant in nodes(json['variants']))
          if (variant != null)
            '${variant['id']}': {
              for (final a in nodes(variant['sellingPlanAllocations']))
                if (a?['sellingPlan']?['id'] != null)
                  '${a['sellingPlan']['id']}',
            },
      },
    );
  }

  /// Plans [variantId] can be bought with. Unknown / null id = first variant;
  /// no variant data = every plan.
  List<SellingPlan> plansFor(String? variantId) {
    if (variantPlanIds.isEmpty) return plans;
    final allowed =
        variantPlanIds[variantId] ?? variantPlanIds.values.first;
    return [
      for (final p in plans)
        if (allowed.contains(p.id)) p,
    ];
  }
}
