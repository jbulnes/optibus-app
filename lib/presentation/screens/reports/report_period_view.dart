import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_date_pickers/flutter_date_pickers.dart' as dp;
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/data/services/report_service.dart';
import 'package:satelite_peru_mibus/domain/models/mileage_lap_report.dart';
import 'package:satelite_peru_mibus/presentation/components/buttons/rounded_button.dart';
import 'package:satelite_peru_mibus/presentation/components/dialogs/custom_dialogs.dart';
import 'package:share_plus/share_plus.dart';

/// Vista unificada de reportes de kilometraje y vueltas para Día, Semana o Mes.
/// Consulta en paralelo /api/v1/reports/mileage y /api/v1/reports/daily-laps y exporta a PDF.
class ReportPeriodView extends StatefulWidget {
  final int vehicleId;
  final String licensePlate;
  final String internalCode;
  final ReportPeriodType periodType;

  const ReportPeriodView({
    super.key,
    required this.vehicleId,
    required this.licensePlate,
    required this.internalCode,
    required this.periodType,
  });

  @override
  State<ReportPeriodView> createState() => _ReportPeriodViewState();
}

class _ReportPeriodViewState extends State<ReportPeriodView> {
  DateTime _selectedDate = DateTime.now();
  dp.DatePeriod? _selectedWeekPeriod;
  MileageLapReport? _report;
  bool _isLoading = false;

  Future<void> _fetchReport() async {
    late DateTime startDate;
    late DateTime endDate;

    switch (widget.periodType) {
      case ReportPeriodType.day:
        startDate = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
        endDate = startDate;
        break;
      case ReportPeriodType.week:
        final period = _selectedWeekPeriod ??
            dp.DatePeriod(
              _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1)),
              _selectedDate.add(Duration(days: 7 - _selectedDate.weekday)),
            );
        startDate = period.start;
        endDate = period.end;
        break;
      case ReportPeriodType.month:
        startDate = DateTime(_selectedDate.year, _selectedDate.month, 1);
        endDate = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);
        break;
    }

    setState(() => _isLoading = true);
    final authService = Provider.of<AuthService>(context, listen: false);
    final reportService = Provider.of<ReportService>(context, listen: false);
    final result = await reportService.fetchMileageAndLapsReport(
      vehicleId: widget.vehicleId,
      licensePlate: widget.licensePlate,
      internalCode: widget.internalCode,
      periodType: widget.periodType,
      startDate: startDate,
      endDate: endDate,
      companyId: authService.activeCompanyId,
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _report = result;
    });

    if (result == null) {
      CustomDialogs.show(
        context,
        type: DialogType.warning,
        message: 'No se encontró información en el período indicado.',
      );
    }
  }

  Future<void> _exportPdf({required bool share}) async {
    final report = _report;
    if (report == null) return;

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'OptiBus — Reporte de Kilometraje y Vueltas',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 12),
            pw.Text('Placa: ${report.licensePlate}'),
            if (report.internalCode.isNotEmpty)
              pw.Text('Padrón: PD${report.internalCode}'),
            pw.Text('Período: ${report.startDate} al ${report.endDate}'),
            pw.SizedBox(height: 16),
            pw.TableHelper.fromTextArray(
              headers: ['Placa', 'Desde', 'Hasta', 'Kilometraje (km)', 'Vueltas'],
              data: [
                [
                  report.licensePlate,
                  report.startDate,
                  report.endDate,
                  report.totalKm.toStringAsFixed(2),
                  report.totalLaps.toStringAsFixed(1),
                ],
              ],
            ),
          ],
        ),
      ),
    );

    final directory = await getApplicationDocumentsDirectory();
    final safePlate = report.licensePlate.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    final filePath =
        '${directory.path}/reporte_${safePlate}_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf';
    final file = File(filePath);
    await file.writeAsBytes(await doc.save());

    if (share) {
      await Share.shareXFiles([XFile(file.path)], text: 'Reporte OptiBus ${report.licensePlate}');
    } else {
      await OpenFile.open(file.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLightMode = MediaQuery.of(context).platformBrightness == Brightness.light;
    final firstDate = DateTime(DateTime.now().year - 1, 1, 1);
    final lastDate = DateTime.now().add(const Duration(days: 30));

    final pickerStyles = dp.DatePickerRangeStyles(
      displayedPeriodTitle: TextStyle(color: isLightMode ? Colors.black : Colors.white),
      defaultDateTextStyle: TextStyle(color: isLightMode ? Colors.black : Colors.white),
      selectedSingleDateDecoration: const BoxDecoration(
        color: Color(0xFF6456FF),
        shape: BoxShape.circle,
      ),
      selectedPeriodStartDecoration: const BoxDecoration(
        color: Color(0xFF6456FF),
        borderRadius: BorderRadius.horizontal(left: Radius.circular(10)),
      ),
      selectedPeriodLastDecoration: const BoxDecoration(
        color: Color(0xFF6456FF),
        borderRadius: BorderRadius.horizontal(right: Radius.circular(10)),
      ),
      selectedPeriodMiddleDecoration: BoxDecoration(
        color: const Color(0xFF6456FF).withOpacity(0.35),
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (widget.periodType == ReportPeriodType.day)
            dp.DayPicker.single(
              selectedDate: _selectedDate,
              onChanged: (date) => setState(() => _selectedDate = date),
              firstDate: firstDate,
              lastDate: lastDate,
              datePickerStyles: pickerStyles,
            )
          else if (widget.periodType == ReportPeriodType.week)
            dp.WeekPicker(
              selectedDate: _selectedDate,
              onChanged: (period) {
                setState(() {
                  _selectedDate = period.start;
                  _selectedWeekPeriod = period;
                });
              },
              firstDate: firstDate,
              lastDate: lastDate,
              datePickerStyles: pickerStyles,
            )
          else
            dp.MonthPicker.single(
              selectedDate: _selectedDate,
              onChanged: (date) => setState(() => _selectedDate = date),
              firstDate: firstDate,
              lastDate: lastDate,
              datePickerStyles: pickerStyles,
            ),
          const SizedBox(height: 16),
          _isLoading
              ? const CircularProgressIndicator(color: Color(0xFF6456FF))
              : RoundedButton(
                  text: 'BUSCAR REPORTE',
                  color: const Color(0xFF6456FF),
                  press: _fetchReport,
                ),
          const SizedBox(height: 20),
          if (_report != null) ...[
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    _summaryRow('Placa', _report!.licensePlate),
                    _summaryRow('Período', '${_report!.startDate}  →  ${_report!.endDate}'),
                    _summaryRow('Kilometraje Total', '${_report!.totalKm.toStringAsFixed(2)} km'),
                    _summaryRow('Total de Vueltas', _report!.totalLaps.toStringAsFixed(1)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _exportPdf(share: false),
                  icon: const Icon(Icons.download),
                  label: const Text('Descargar PDF'),
                ),
                ElevatedButton.icon(
                  onPressed: () => _exportPdf(share: true),
                  icon: const Icon(Icons.share),
                  label: const Text('Compartir'),
                ),
              ],
            ),
          ] else
            const Text('Seleccione un período y presione Buscar Reporte.'),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
