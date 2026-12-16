import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../domain/entities/campaign.dart';

/// Couleurs d'identité (conception §2). Le thème global reste prioritaire ;
/// ces teintes ne servent qu'aux éléments propres aux campagnes.
abstract final class CampaignColors {
  static const deepGreen = Color(0xFF176B53);
  static const green = Color(0xFF27856A);
  static const ivory = Color(0xFFF3EFE5);
  static const gold = Color(0xFFD9A85C);
  static const urgent = Color(0xFFC2410C);

  static Color status(CampaignStatus s) => switch (s) {
        CampaignStatus.draft => const Color(0xFF6B7280),
        CampaignStatus.scheduled => const Color(0xFF2563EB),
        CampaignStatus.active => green,
        CampaignStatus.suspended => const Color(0xFFB45309),
        CampaignStatus.completed => deepGreen,
        CampaignStatus.cancelled => const Color(0xFFB91C1C),
        CampaignStatus.archived => const Color(0xFF4B5563),
      };
}

/// Icônes de catégories (CupertinoIcons exclusivement).
abstract final class CategoryIcons {
  static const _icons = <String, IconData>{
    'moon_stars': CupertinoIcons.moon_stars,
    'gift': CupertinoIcons.gift,
    'snow': CupertinoIcons.snow,
    'cart': CupertinoIcons.cart,
    'bag': CupertinoIcons.bag,
    'exclamationmark_triangle': CupertinoIcons.exclamationmark_triangle,
    'heart': CupertinoIcons.heart,
  };

  static IconData of(String? name) => _icons[name] ?? CupertinoIcons.heart;
}

/// Pastille de statut.
class CampaignStatusBadge extends StatelessWidget {
  const CampaignStatusBadge({super.key, required this.status, this.onImage = false});

  final CampaignStatus status;

  /// Fond opaque pour rester lisible sur une photo.
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    final color = CampaignColors.status(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: onImage ? Colors.white : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Pastille « Besoin urgent ».
class UrgentBadge extends StatelessWidget {
  const UrgentBadge({super.key, this.label = 'Besoin urgent'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: CampaignColors.urgent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(CupertinoIcons.flame, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barre de progression arrondie, animée lorsque la valeur change
/// (les progressions se mettent à jour en direct après chaque mouvement).
class SoftProgressBar extends StatelessWidget {
  const SoftProgressBar({
    super.key,
    required this.value,
    this.height = 8,
    this.color,
    this.backgroundColor,
  });

  final double value;
  final double height;
  final Color? color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0).toDouble();
    final radius = BorderRadius.circular(height);
    return Semantics(
      value: '${(v * 100).round()} %',
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: backgroundColor ?? scheme.surfaceContainerHighest,
          borderRadius: radius,
        ),
        alignment: Alignment.centerLeft,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          widthFactor: v,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color ?? scheme.primary,
              borderRadius: radius,
            ),
          ),
        ),
      ),
    );
  }
}

/// Image de couverture : URL https, image data:image ou visuel par défaut.
class CampaignCover extends StatelessWidget {
  const CampaignCover({
    super.key,
    this.imagePath,
    this.iconName,
    this.height,
    this.width,
    this.borderRadius = BorderRadius.zero,
  });

  final String? imagePath;
  final String? iconName;
  final double? height;
  final double? width;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final path = imagePath;
    final placeholder = _Placeholder(iconName: iconName);
    Widget image;
    if (path != null && path.startsWith('data:image')) {
      image = Image.memory(
        base64Decode(path.substring(path.indexOf(',') + 1)),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (context, error, stack) => placeholder,
      );
    } else if (path != null &&
        (path.startsWith('http://') || path.startsWith('https://'))) {
      image = Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => placeholder,
      );
    } else {
      image = placeholder;
    }
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        height: height,
        width: width ?? double.infinity,
        child: image,
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.iconName});

  final String? iconName;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [CampaignColors.deepGreen, CampaignColors.green],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -12,
            bottom: -18,
            child: Icon(
              CategoryIcons.of(iconName),
              size: 120,
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),
          Center(
            child: Icon(
              CategoryIcons.of(iconName),
              size: 34,
              color: CampaignColors.gold,
            ),
          ),
        ],
      ),
    );
  }
}
