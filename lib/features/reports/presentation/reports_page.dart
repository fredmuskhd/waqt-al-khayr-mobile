import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../data/report_repository.dart';
import '../domain/report.dart';

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  ReportPeriod _period = ReportPeriod.month;
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(reportSummaryProvider(_period));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rapports & statistiques'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Exporter le rapport',
            onSelected: _exporting ? null : _export,
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'pdf',
                child: ListTile(
                  leading: Icon(CupertinoIcons.doc_text),
                  title: Text('Exporter en PDF'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'csv',
                child: ListTile(
                  leading: Icon(CupertinoIcons.table),
                  title: Text('Exporter en CSV'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
            icon: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(CupertinoIcons.share),
          ),
        ],
      ),
      body: summary.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  CupertinoIcons.chart_bar_alt_fill,
                  size: 40,
                  color: AppColors.muted,
                ),
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'Les statistiques ne peuvent pas être chargées. Vérifiez les accès administrateur et réessayez.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                FilledButton.tonal(
                  onPressed: () =>
                      ref.invalidate(reportSummaryProvider(_period)),
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (report) => _ReportContent(
          summary: report,
          period: _period,
          onPeriodChanged: (period) => setState(() => _period = period),
        ),
      ),
    );
  }

  Future<void> _export(String format) async {
    setState(() => _exporting = true);
    try {
      final report = await ref.read(reportSummaryProvider(_period).future);
      if (format == 'pdf') {
        final document = _buildPdf(report);
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                Uint8List.fromList(await document.save()),
                mimeType: 'application/pdf',
                name: 'waqt-al-khayr-${_period.name}.pdf',
              ),
            ],
            subject: 'Rapport Waqt Al Khayr — ${_period.label}',
          ),
        );
      } else {
        final csv = _buildCsv(report);
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                Uint8List.fromList(utf8.encode(csv)),
                mimeType: 'text/csv',
                name: 'waqt-al-khayr-${_period.name}.csv',
              ),
            ],
            subject: 'Rapport Waqt Al Khayr — ${_period.label}',
          ),
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export impossible : ${error.message}')),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Export impossible : $error')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  pw.Document _buildPdf(ReportSummary report) {
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Text(
            'Waqt Al Khayr — Rapport d’impact',
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Période : ${report.period.label}'),
          pw.Text('Généré le : ${_dateLabel(DateTime.now())}'),
          pw.SizedBox(height: 18),
          pw.TableHelper.fromTextArray(
            headers: const ['Indicateur', 'Valeur'],
            data: [
              ['Campagnes actives', '${report.activeCampaignCount}'],
              ['Campagnes terminées', '${report.completedCampaignCount}'],
              ['Campagnes au total', '${report.campaignCount}'],
              ['Donateurs', '${report.donorCount}'],
              ['Bénévoles', '${report.volunteerCount}'],
              ['Engagements', '${report.commitmentCount}'],
              ['Quantité reçue', _number(report.receivedQuantity)],
              ['Quantité distribuée', _number(report.distributedQuantity)],
              ['Besoins satisfaits', '${report.satisfiedNeedCount}'],
              ['Besoins urgents', '${report.urgentNeedCount}'],
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Rapport par campagne',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Campagne',
              'Statut',
              'Dons',
              'Engagements',
              'Besoins satisfaits',
              'Reçu',
              'Distribué',
            ],
            data: [
              for (final campaign in report.campaignReports)
                [
                  campaign.title,
                  campaign.status,
                  '${campaign.donationCount}',
                  '${campaign.commitmentCount}',
                  '${campaign.satisfiedNeedCount}',
                  _number(campaign.receivedQuantity),
                  _number(campaign.distributedQuantity),
                ],
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Aides attribuées par bénéficiaire',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: const ['Bénéficiaire', 'Campagne', 'Besoin', 'Quantité'],
            data: [
              for (final aid in report.beneficiaryAid)
                [
                  aid.beneficiaryName,
                  aid.campaignTitle,
                  aid.needName,
                  '${_number(aid.quantity)} ${aid.unit}',
                ],
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Activité récente',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: const ['Période', 'Dons', 'Bénévoles'],
            data: [
              for (final item in report.activity)
                [item.label, '${item.donations}', '${item.volunteers}'],
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Engagements récents',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          for (final engagement in report.recentEngagements)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Text(
                '${engagement.title} — ${engagement.subtitle} — ${_dateLabel(engagement.createdAt)}',
              ),
            ),
        ],
      ),
    );
    return document;
  }

  String _buildCsv(ReportSummary report) {
    String cell(Object? value) {
      final text = '$value'.replaceAll('"', '""');
      return '"$text"';
    }

    return [
      ['Indicateur', 'Valeur'].map(cell).join(','),
      ['Période', report.period.label].map(cell).join(','),
      ['Campagnes actives', report.activeCampaignCount].map(cell).join(','),
      [
        'Campagnes terminées',
        report.completedCampaignCount,
      ].map(cell).join(','),
      ['Campagnes au total', report.campaignCount].map(cell).join(','),
      ['Donateurs', report.donorCount].map(cell).join(','),
      ['Bénévoles', report.volunteerCount].map(cell).join(','),
      ['Engagements', report.commitmentCount].map(cell).join(','),
      ['Quantité reçue', report.receivedQuantity].map(cell).join(','),
      ['Quantité distribuée', report.distributedQuantity].map(cell).join(','),
      ['Besoins satisfaits', report.satisfiedNeedCount].map(cell).join(','),
      ['Besoins urgents', report.urgentNeedCount].map(cell).join(','),
      '',
      ['Activité', 'Dons', 'Bénévoles'].map(cell).join(','),
      for (final activity in report.activity)
        [
          activity.label,
          activity.donations,
          activity.volunteers,
        ].map(cell).join(','),
      '',
      [
        'Campagne',
        'Statut',
        'Dons',
        'Engagements',
        'Besoins satisfaits',
        'Reçu',
        'Distribué',
      ].map(cell).join(','),
      for (final campaign in report.campaignReports)
        [
          campaign.title,
          campaign.status,
          campaign.donationCount,
          campaign.commitmentCount,
          campaign.satisfiedNeedCount,
          campaign.receivedQuantity,
          campaign.distributedQuantity,
        ].map(cell).join(','),
      '',
      ['Bénéficiaire', 'Campagne', 'Besoin', 'Quantité', 'Unité']
          .map(cell)
          .join(','),
      for (final aid in report.beneficiaryAid)
        [
          aid.beneficiaryName,
          aid.campaignTitle,
          aid.needName,
          aid.quantity,
          aid.unit,
        ].map(cell).join(','),
    ].join('\r\n');
  }
}

class _ReportContent extends StatelessWidget {
  const _ReportContent({
    required this.summary,
    required this.period,
    required this.onPeriodChanged,
  });

  final ReportSummary summary;
  final ReportPeriod period;
  final ValueChanged<ReportPeriod> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Impact de la communauté',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                DropdownButton<ReportPeriod>(
                  value: period,
                  onChanged: (value) {
                    if (value != null) onPeriodChanged(value);
                  },
                  items: [
                    for (final item in ReportPeriod.values)
                      DropdownMenuItem(value: item, child: Text(item.label)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth > 700 ? 4 : 2;
                final width =
                    (constraints.maxWidth - AppSpacing.sm * (columns - 1)) /
                    columns;
                final metrics = [
                  _Metric(
                    title: 'Campagnes actives',
                    value: '${summary.activeCampaignCount}',
                    detail: '${summary.completedCampaignCount} terminées',
                    icon: CupertinoIcons.heart_fill,
                    color: AppColors.forest,
                  ),
                  _Metric(
                    title: 'Donateurs',
                    value: '${summary.donorCount}',
                    detail: 'sur la période',
                    icon: CupertinoIcons.person_2_fill,
                    color: const Color(0xFF596EB0),
                  ),
                  _Metric(
                    title: 'Bénévoles',
                    value: '${summary.volunteerCount}',
                    detail: 'sur la période',
                    icon: CupertinoIcons.hand_raised_fill,
                    color: const Color(0xFFB77D2B),
                  ),
                  _Metric(
                    title: 'Engagements',
                    value: '${summary.commitmentCount}',
                    detail: 'enregistrés',
                    icon: CupertinoIcons.checkmark_circle_fill,
                    color: const Color(0xFF8256A6),
                  ),
                  _Metric(
                    title: 'Quantités reçues',
                    value: _number(summary.receivedQuantity),
                    detail: 'unités déclarées',
                    icon: CupertinoIcons.cube_box_fill,
                    color: AppColors.forest,
                  ),
                  _Metric(
                    title: 'Quantités distribuées',
                    value: _number(summary.distributedQuantity),
                    detail: 'unités déclarées',
                    icon: CupertinoIcons.cube_box_fill,
                    color: const Color(0xFF596EB0),
                  ),
                  _Metric(
                    title: 'Besoins satisfaits',
                    value: '${summary.satisfiedNeedCount}',
                    detail: 'objectif de collecte atteint',
                    icon: CupertinoIcons.checkmark_seal_fill,
                    color: AppColors.forest,
                  ),
                  _Metric(
                    title: 'Besoins urgents',
                    value: '${summary.urgentNeedCount}',
                    detail: 'à suivre',
                    icon: CupertinoIcons.exclamationmark_triangle_fill,
                    color: AppColors.error,
                  ),
                ];
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final metric in metrics)
                      SizedBox(
                        width: width,
                        child: _MetricCard(metric: metric),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Activité',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    const Text('Dons et participations bénévoles'),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      height: 210,
                      width: double.infinity,
                      child: BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          maxY: _activityMax(summary.activity),
                          gridData: const FlGridData(show: false),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            leftTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 28,
                                getTitlesWidget: (value, meta) {
                                  final index = value.toInt();
                                  if (index < 0 ||
                                      index >= summary.activity.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return SideTitleWidget(
                                    meta: meta,
                                    child: Text(
                                      summary.activity[index].label,
                                      style: const TextStyle(
                                        fontSize: 9,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          barGroups: [
                            for (
                              var index = 0;
                              index < summary.activity.length;
                              index++
                            )
                              BarChartGroupData(
                                x: index,
                                barsSpace: 3,
                                barRods: [
                                  BarChartRodData(
                                    toY: summary.activity[index].donations
                                        .toDouble(),
                                    color: AppColors.forest,
                                    width: 7,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  BarChartRodData(
                                    toY: summary.activity[index].volunteers
                                        .toDouble(),
                                    color: AppColors.gold,
                                    width: 7,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _LegendDot(color: AppColors.forest, label: 'Dons'),
                        SizedBox(width: AppSpacing.lg),
                        _LegendDot(color: AppColors.gold, label: 'Bénévoles'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Rapport par campagne',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (summary.campaignReports.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Text('Aucune campagne enregistrée.'),
                ),
              )
            else
              for (final campaign in summary.campaignReports)
                Card(
                  child: ListTile(
                    leading: const Icon(
                      CupertinoIcons.chart_bar_alt_fill,
                      color: AppColors.forest,
                    ),
                    title: Text(campaign.title),
                    subtitle: Text(
                      '${campaign.status} · ${campaign.donationCount} dons · '
                      '${campaign.commitmentCount} engagements · '
                      '${campaign.satisfiedNeedCount} besoins satisfaits',
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('Reçu ${_number(campaign.receivedQuantity)}'),
                        Text(
                          'Distribué ${_number(campaign.distributedQuantity)}',
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Aides attribuées par bénéficiaire',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (summary.beneficiaryAid.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'Aucune distribution nominative enregistrée pour cette période.',
                  ),
                ),
              )
            else
              for (final aid in summary.beneficiaryAid)
                Card(
                  child: ListTile(
                    leading: const Icon(
                      CupertinoIcons.person_crop_circle,
                      color: AppColors.forest,
                    ),
                    title: Text(aid.beneficiaryName),
                    subtitle: Text(
                      '${aid.needName} · ${aid.campaignTitle}',
                    ),
                    trailing: Text(
                      '${_number(aid.quantity)} ${aid.unit}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Engagements récents',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (summary.recentEngagements.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Text('Aucun engagement pour cette période.'),
                ),
              )
            else
              for (final engagement in summary.recentEngagements)
                Card(
                  child: ListTile(
                    leading: const Icon(
                      CupertinoIcons.heart_circle,
                      color: AppColors.forest,
                    ),
                    title: Text(engagement.title),
                    subtitle: Text(engagement.subtitle),
                    trailing: Text(
                      _dateLabel(engagement.createdAt),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _Metric {
  const _Metric({
    required this.title,
    required this.value,
    required this.detail,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final String detail;
  final IconData icon;
  final Color color;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric});

  final _Metric metric;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(metric.icon, color: metric.color, size: 22),
            const SizedBox(height: AppSpacing.md),
            Text(
              metric.value,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 3),
            Text(metric.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 3),
            Text(metric.detail, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

double _activityMax(List<ReportActivity> activity) {
  final maximum = activity.fold<int>(0, (current, item) {
    final value = item.donations > item.volunteers
        ? item.donations
        : item.volunteers;
    return value > current ? value : current;
  });
  return maximum == 0 ? 1 : maximum.toDouble();
}

String _number(num value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

String _dateLabel(DateTime? date) {
  if (date == null) return '—';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}
