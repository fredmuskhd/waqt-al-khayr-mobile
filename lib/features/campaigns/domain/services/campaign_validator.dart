import '../../../../core/location/geo_point.dart';
import '../../../needs/domain/entities/need.dart';
import '../entities/campaign.dart';

/// Mode d'enregistrement choisi à l'étape « Publication ».
enum PublicationMode {
  draft('Enregistrer le brouillon'),
  schedule('Programmer'),
  publishNow('Publier maintenant');

  const PublicationMode(this.label);

  final String label;

  CampaignStatus get targetStatus => switch (this) {
        PublicationMode.draft => CampaignStatus.draft,
        PublicationMode.schedule => CampaignStatus.scheduled,
        PublicationMode.publishNow => CampaignStatus.active,
      };
}

/// Clés des champs, pour rattacher chaque erreur à la bonne étape.
abstract final class CampaignField {
  static const title = 'title';
  static const description = 'description';
  static const category = 'category';
  static const startDate = 'startDate';
  static const endDate = 'endDate';
  static const location = 'location';
  static const coordinates = 'coordinates';
  static const needs = 'needs';
}

/// Validation des champs obligatoires avant enregistrement / publication.
///
/// Un brouillon n'exige qu'un titre ; une publication exige une campagne
/// complète (conception page 16 : « empêcher la publication d'une campagne
/// dont les informations obligatoires sont incomplètes »).
abstract final class CampaignValidator {
  static Map<String, String> validate(
    Campaign c,
    List<Need> needs,
    PublicationMode mode,
    DateTime now,
  ) {
    final errors = <String, String>{};
    final title = c.title.trim();

    if (title.length < 3) {
      errors[CampaignField.title] = 'Le titre doit contenir au moins 3 caractères.';
    } else if (title.length > 120) {
      errors[CampaignField.title] = '120 caractères maximum.';
    }

    if ((c.latitude != null || c.longitude != null) &&
        !GeoPoint.isValid(c.latitude, c.longitude)) {
      errors[CampaignField.coordinates] =
          'Coordonnées invalides (latitude -90…90, longitude -180…180).';
    }

    if (c.startDate != null &&
        c.endDate != null &&
        !c.endDate!.isAfter(c.startDate!)) {
      errors[CampaignField.endDate] =
          'La date de fin doit être postérieure à la date de début.';
    }

    for (final n in needs) {
      if (n.name.trim().isEmpty || n.unit.trim().isEmpty || n.targetQuantity <= 0) {
        errors[CampaignField.needs] =
            'Chaque besoin doit avoir un nom, une unité et une quantité cible > 0.';
        break;
      }
    }

    if (mode == PublicationMode.draft) return errors;

    // --- Exigences de publication -------------------------------------------
    if (c.description.trim().length < 10) {
      errors[CampaignField.description] =
          'Décrivez la campagne (10 caractères minimum).';
    }
    if (c.categoryId == null) {
      errors[CampaignField.category] = 'Choisissez une catégorie.';
    }
    if (c.startDate == null) {
      errors[CampaignField.startDate] = 'La date de début est obligatoire.';
    }
    if (c.endDate == null) {
      errors[CampaignField.endDate] = 'La date de fin est obligatoire.';
    } else if (!c.endDate!.isAfter(now)) {
      errors[CampaignField.endDate] ??= 'La date de fin est déjà passée.';
    }
    if ((c.locationName ?? '').trim().isEmpty) {
      errors[CampaignField.location] =
          'Indiquez le lieu principal de collecte.';
    }
    if (!needs.any((n) => n.isActive)) {
      errors[CampaignField.needs] ??= 'Ajoutez au moins un besoin.';
    }
    if (mode == PublicationMode.schedule &&
        c.startDate != null &&
        !c.startDate!.isAfter(now)) {
      errors[CampaignField.startDate] =
          'Pour programmer, la date de début doit être dans le futur.';
    }
    return errors;
  }
}
