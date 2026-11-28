
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:life_cycle/features/button_nav_bar/view/screens/button_nav_bar_screen.dart';
import 'package:life_cycle/features/onBoarding/logic/cubit/on_boarding_cubit.dart';
import 'package:life_cycle/features/onBoarding/view/screens/onboarding_screen.dart';
import 'package:life_cycle/features/prayer/logic/prayer_cubit/prayer_cubit.dart';

class AppStartScreen extends StatelessWidget {
  const AppStartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OnBoardingCubit, OnBoardingState>(
      listener: (context, state) {
        final onBoardingCubit = context.read<OnBoardingCubit>();

        if (onBoardingCubit.isCompleted) {
          // هنا فقط بنبدأ طلب صلاحية الموقع وجلب مواقيت الصلاة.
          context.read<PrayerCubit>().getPrayerTimes();
        }
      },
      builder: (context, state) {
        final cubit = context.read<OnBoardingCubit>();

        if (state is OnBoardingInitial) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (cubit.isCompleted) {
          return const ButtonNavBarScreen();
        }

        return const OnBoardingScreen();
      },
    );
  }
}
