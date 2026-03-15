import 'package:flutter/material.dart';
import 'dart:ui';
import 'package:market/core/theme.dart';

class MarketScaffold extends StatelessWidget {
  final Widget body;
  final String? title;
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  const MarketScaffold({
    super.key,
    required this.body,
    this.title,
    this.actions,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: title != null
          ? AppBar(
              title: Text(
                title!,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: Colors.white,
                ),
              ),
              actions: actions,
              backgroundColor: Colors.transparent,
              elevation: 0,
            )
          : null,
      floatingActionButton: floatingActionButton,
      body: Stack(
        children: [
          // Arka Plan Tasarımı (Orblar)
          Positioned(
            top: -120,
            right: -80,
            child: _buildBackgroundCircle(
              MarketTheme.primary.withOpacity(0.18),
            ),
          ),
          Positioned(
            bottom: -150,
            left: -100,
            child: _buildBackgroundCircle(MarketTheme.accent.withOpacity(0.12)),
          ),

          // Ana İçerik
          SafeArea(child: body),
        ],
      ),
    );
  }

  Widget _buildBackgroundCircle(Color color) {
    return Container(
      width: 380,
      height: 380,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 100, sigmaY: 100),
        child: const SizedBox(),
      ),
    );
  }
}
