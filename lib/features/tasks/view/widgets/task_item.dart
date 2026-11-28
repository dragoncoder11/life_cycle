
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:life_cycle/core/helper/spacing.dart';
import 'package:life_cycle/core/routing/routes.dart';
import 'package:life_cycle/core/theme/app_colors.dart';
import 'package:life_cycle/core/theme/app_text_styles.dart';
import 'package:life_cycle/features/tasks/data/models/task_model.dart';
import 'package:intl/intl.dart';
import 'package:life_cycle/features/tasks/logic/get_tasks/tasks_cubit.dart';

class TaskItem extends StatelessWidget {
  const TaskItem({super.key, required this.taskModel});

  final TaskModel taskModel;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TasksCubit>();
    final isSelected = cubit.isTaskSelected(taskModel);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final endTime = DateFormat('hh:mm a', 'en').format(taskModel.endTime!);
    final dayName = DateFormat('EEE', 'en').format(taskModel.endTime!);
    final dayNumber = DateFormat('dd', 'en').format(taskModel.endTime!);
    final monthName = DateFormat('MMM', 'en').format(taskModel.endTime!);

    return GestureDetector(
      onLongPress: () {
        cubit.toggleTaskSelection(taskModel);
      },
      onTap: () {
        if (cubit.isSelectionMode) {
          cubit.toggleTaskSelection(taskModel);
        } else {
          Navigator.pushNamed(
            context,
            Routes.editTaskScreen,
            arguments: {'task': taskModel, 'cubit': cubit},
          );
        }
      },
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Card(
          elevation: 3,
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? Colors.red.withOpacity(0.15)
                  : isDark
                      ? AppColors.notificationCard
                      : AppColors.whiteColor,
              border: Border.all(
                color: isSelected ? Colors.red : Colors.transparent,
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? AppColors.whiteColor.withValues(alpha: 0.08)
                      : AppColors.blackColor.withValues(alpha: 0.08),
                  blurRadius: 2,
                  spreadRadius: 1,
                  offset: const Offset(0, 0),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        // Circle + Check Icon
                        Container(
                          height: 30,
                          width: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.kPrimaryColor,
                              width: 2,
                            ),
                            color: isSelected
                                ? AppColors.kPrimaryColor
                                : Colors.transparent,
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check,
                                  color: Colors.white,
                                  size: 20,
                                )
                              : null,
                        ),

                        horizontalSpace(8),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                taskModel.title!,
                                style: Theme.of(context)
                                    .textTheme
                                    .displaySmall
                                    ?.copyWith(fontSize: 18.sp),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),

                              verticalSpace(8),

                              Row(
                                children: [
                                  const Icon(
                                    Icons.date_range,
                                    size: 16,
                                  ),
                                  horizontalSpace(4),

                                  Expanded(
                                    child: Text(
                                      endTime,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(fontSize: 11.sp),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),

                                  Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(
                                          text: '$dayName ',
                                          style: AppTextStyles.interGrey(
                                            11,
                                            FontWeight.w600,
                                          ),
                                        ),
                                        TextSpan(
                                          text: '$dayNumber ',
                                          style: AppTextStyles.interGrey(
                                            11,
                                            FontWeight.w600,
                                          ),
                                        ),
                                        TextSpan(
                                          text: monthName,
                                          style: AppTextStyles.interLightGreen(
                                            11,
                                            FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
