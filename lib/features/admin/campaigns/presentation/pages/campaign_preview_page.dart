import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../../core/widgets/empty_state.dart';
import '../../../../campaigns/domain/entities/campaign_overview.dart';
import '../../../../campaigns/presentation/widgets/campaign_details_view.dart';
import '../../../../campaigns/presentation/widgets/campaign_visuals.dart';

/// Aperçu avant publication : exactement la page que verront les donateurs,
/// sans les actions.
class CampaignPreviewPage extends StatelessWidget {
  const CampaignPreviewPage({super.key, required this.overview});

  /// null si la page est ouverte sans données (ex. rechargement web).
  final CampaignOverview? overview;

  @override
  Widget build(BuildContext context) {
    final o = overview;
    if (o == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: CupertinoIcons.eye_slash,
          title: 'Aperçu indisponible',
          message: 'Revenez au formulaire pour générer un aperçu.',
        ),
      );
    }
    return Scaffold(
      body: CampaignDetailsView(
        overview: o,
        isPreview: true,
        bottomBanner: Container(
          color: CampaignColors.gold,
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          child: const Text(
            'APERÇU — voici ce que verront les donateurs',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ),
    );
  }
}
