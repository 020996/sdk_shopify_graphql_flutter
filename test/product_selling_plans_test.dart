import 'package:flutter_test/flutter_test.dart';
import 'package:shopify_flutter/models/models.dart';

Map<String, dynamic> _plan(String id, Map<String, dynamic> value) => {
      'id': id,
      'name': id,
      'priceAdjustments': [
        {'adjustmentValue': value},
      ],
    };

void main() {
  final p = ProductSellingPlans.fromJson({
    'requiresSellingPlan': true,
    'sellingPlanGroups': {
      'nodes': [
        {
          'name': 'Subscribe',
          'sellingPlans': {
            'nodes': [
              _plan('weekly', {'adjustmentPercentage': 15}),
              _plan('monthly', {}),
            ],
          },
        },
        {
          'name': 'Pre-order',
          'sellingPlans': {
            'nodes': [_plan('preorder', {})],
          },
        },
      ],
    },
    'variants': {
      'nodes': [
        {
          'id': 'v1',
          'sellingPlanAllocations': {
            'nodes': [
              {
                'sellingPlan': {'id': 'weekly'},
              },
            ],
          },
        },
        {
          'id': 'v2',
          'sellingPlanAllocations': {
            'nodes': [
              {
                'sellingPlan': {'id': 'preorder'},
              },
            ],
          },
        },
        {
          'id': 'v3',
          'sellingPlanAllocations': {'nodes': []},
        },
      ],
    },
  });

  test('parses plans in group order with their percentage', () {
    expect(p.requiresSellingPlan, isTrue);
    expect(p.plans.map((e) => e.id), ['weekly', 'monthly', 'preorder']);
    expect(p.plans.first.priceAdjustments.first.adjustmentPercentage, 15);
    expect(p.plans[1].priceAdjustments.first.adjustmentPercentage, isNull);
  });

  test('plansFor keeps only plans allocated to the variant', () {
    expect(p.plansFor(null).map((e) => e.id), ['weekly']);
    expect(p.plansFor('v2').map((e) => e.id), ['preorder']);
    expect(p.plansFor('v3'), isEmpty);
    expect(p.plansFor('gone').map((e) => e.id), ['weekly']);
  });

  test('no variant data = every plan; empty json = no plans', () {
    final noVariants = ProductSellingPlans.fromJson({
      'sellingPlanGroups': {
        'nodes': [
          {
            'sellingPlans': {
              'nodes': [_plan('a', {})],
            },
          },
        ],
      },
    });
    expect(noVariants.plansFor('v1').map((e) => e.id), ['a']);
    expect(ProductSellingPlans.fromJson({}).plans, isEmpty);
  });
}
