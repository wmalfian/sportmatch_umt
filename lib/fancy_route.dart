// File: lib/fancy_route.dart
import 'package:flutter/material.dart';

class FancyRoute extends PageRouteBuilder {
  final Widget page;

  FancyRoute({required this.page}) : super(
    // 1. SLOWER DURATION: Increased to 800ms for a "luxury" slow feel
    transitionDuration: const Duration(milliseconds: 500), 
    reverseTransitionDuration: const Duration(milliseconds: 500),
    
    pageBuilder: (context, animation, secondaryAnimation) => page,
    
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      // 2. SMOOTHER CURVE: "easeInOut" removes the sudden burst of speed
      var curve = Curves.easeInOut; 

      var tween = Tween(begin: const Offset(1.0, 0.0), end: Offset.zero)
          .chain(CurveTween(curve: curve));

      var fadeTween = Tween(begin: 0.0, end: 1.0);

      return SlideTransition(
        position: animation.drive(tween),
        child: FadeTransition(
          opacity: animation.drive(fadeTween),
          child: child,
        ),
      );
    },
  );
}
