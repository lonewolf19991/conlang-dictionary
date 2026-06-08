import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfHelper {
  static Future<void> generateDictionaryPdf({
    required List<Map<String, dynamic>> entries,
    required bool printAll,
  }) async {
    final pdf = pw.Document();

    // 1. Load the system IPA font asset into memory for the PDF canvas
    final fontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
    final ipaFont = pw.Font.ttf(fontData);

    // 2. Build multi-page structured document layouts
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
          // Header Banner
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  printAll 
                      ? 'Undinian Lexicon - Full Edition' 
                      : 'Undinian Lexicon - Filtered Selection',
                  style: pw.TextStyle(
                    fontSize: 22, 
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  'Total Entries: ${entries.length}',
                  style: const pw.TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Core Data Layout Table
          pw.TableHelper.fromTextArray(
            headers: [
              'English Definition', 
              'Undinian Phonetics', 
              'Type', 
              'Notes & Examples'
            ],
            data: entries.map((item) {
              final notes = item['notes'] ?? '';
              final examples = item['example_sentences'] ?? '';
              
              // Combine text blocks safely for the layout row column
              String details = notes;
              if (examples.isNotEmpty) {
                details += (details.isNotEmpty ? '\n' : '') + 'Ex: $examples';
              }
              if (details.isEmpty) details = '---';

              return [
                item['english'] ?? '---',
                item['undinian'] ?? '---',
                item['word_type'] ?? '---',
                details,
              ];
            }).toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold, 
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.deepPurple,
            ),
            cellStyle: pw.TextStyle(font: ipaFont, fontSize: 11),
            cellAlignment: pw.Alignment.topLeft,
            columnWidths: {
              0: const pw.FlexColumnWidth(2), // English
              1: const pw.FlexColumnWidth(2), // Undinian
              2: const pw.FlexColumnWidth(1.5), // Word Type
              3: const pw.FlexColumnWidth(3.5), // Notes & Examples
            },
          ),
        ],
      ),
    );

    // 3. Launch the native Linux system layout print preview frame panel sheet
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: printAll ? 'Full_Dictionary.pdf' : 'Filtered_Dictionary.pdf',
    );
  }
}
