import 'package:share_plus/share_plus.dart';

import '../../../core/utils/formatters.dart';
import '../domain/entities/campaign_overview.dart';

/// Partage d'une campagne (page 06, section 7).
abstract final class CampaignShare {
  /// Texte partagé : pur, donc testable.
  static String buildText(CampaignOverview overview) {
    final c = overview.campaign;
    final buffer = StringBuffer()
      ..writeln('🤲 ${c.title}')
      ..writeln();
    if (c.description.isNotEmpty) {
      final short = c.description.length > 180
          ? '${c.description.substring(0, 177)}…'
          : c.description;
      buffer
        ..writeln(short)
        ..writeln();
    }
    buffer.writeln('📅 ${Fmt.period(c.startDate, c.endDate)}');
    if (c.locationName != null) {
      buffer.writeln(
        '📍 ${c.locationName}${c.address != null ? ' — ${c.address}' : ''}',
      );
    }
    if (overview.needs.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('Progression : ${Fmt.percent(overview.progress)}');
      for (final n in overview.needs.where((n) => !n.isReached).take(5)) {
        buffer.writeln(
          '• ${n.name} : ${Fmt.qty(n.receivedQuantity)}/'
          '${Fmt.qty(n.targetQuantity)} ${n.unit} '
          '(il manque ${Fmt.qty(n.remainingQuantity)})',
        );
      }
    }
    buffer
      ..writeln()
      ..write('Chaque geste compte — rejoignez la campagne sur Waqt Al Khayr.');
    return buffer.toString();
  }

  static Future<void> share(CampaignOverview overview) {
    return SharePlus.instance.share(
      ShareParams(
        text: buildText(overview),
        subject: overview.campaign.title,
      ),
    );
  }
}
