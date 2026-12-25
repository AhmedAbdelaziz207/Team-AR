import 'package:flutter/material.dart';
import 'package:team_ar/features/plans_screen/model/user_plan.dart';
import 'package:team_ar/core/widgets/plans_list_card.dart';

class PlansList extends StatelessWidget {
  const PlansList({
    super.key,
    required this.plans,
    this.isAdminFlow = false,
  });

  final List<UserPlan> plans;
  final bool isAdminFlow;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      itemCount: plans.length,
      itemBuilder: (context, index) {
        return PlansListCard(
          plan: plans[index],
          isAdmin: false,
          isAdminRegistrationFlow: isAdminFlow,
          isSelected: false,
        );
      },
    );
  }
}
