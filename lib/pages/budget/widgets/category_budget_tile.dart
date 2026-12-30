import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/budget_repository.dart';
import '../../../services/data/category_service.dart';
import '../../../styles/tokens.dart';
import '../../../utils/ui_scale_extensions.dart';
import '../../shared/resources/category_icon_adapter.dart';
import 'budget_progress_bar.dart';

/// 分类预算条目组件
class CategoryBudgetTile extends ConsumerWidget {
  final CategoryBudgetUsage usage;
  final String currencySymbol;
  final VoidCallback? onTap;

  const CategoryBudgetTile({
    required this.usage,
    this.currencySymbol = '¥',
    this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budget = usage.usage;
    final statusColor = _getStatusColor(budget.status);

    return Container(
      margin: EdgeInsets.only(bottom: 8.0.scaled(context, ref)),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.35),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: 12.0.scaled(context, ref),
            horizontal: 12.0.scaled(context, ref),
          ),
          child: Row(
            children: [
              // 分类图标 —— 优先用 CategoryIconWidget(支持 iconType='custom' 的
              // 上传图片);Category 缺失(老数据 / 云端模式)才回退到 switch 拿
              // Material icon。
              Container(
                width: 38.0.scaled(context, ref),
                height: 38.0.scaled(context, ref),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.0.scaled(context, ref)),
                ),
                alignment: Alignment.center,
                child: usage.category != null
                    ? CategoryIconWidget(
                        category: usage.category,
                        size: 20.0.scaled(context, ref),
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : Icon(
                        CategoryService.getCategoryIcon(usage.categoryIcon,
                            categoryName: usage.categoryName),
                        size: 20.0.scaled(context, ref),
                        color: Theme.of(context).colorScheme.primary,
                      ),
              ),
              SizedBox(width: 12.0.scaled(context, ref)),
              // 分类信息和进度
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            usage.categoryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: BeeTokens.textPrimary(context),
                            ),
                          ),
                        ),
                        SizedBox(width: 8.0.scaled(context, ref)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${(budget.rate * 100).toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8.0.scaled(context, ref)),
                    BudgetProgressBar(
                      used: budget.used,
                      budget: budget.budget,
                      showLabel: true,
                      height: 7,
                      currencySymbol: currencySymbol,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'exceeded':
        return Colors.red[700]!;
      case 'danger':
        return Colors.red;
      case 'warning':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }
}
