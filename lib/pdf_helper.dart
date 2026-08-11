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
        maxPages: 500, // Increase this to your expected maximum page count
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
              'Notes & Examples',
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

  // NEW METHOD: Generates a printable PDF from the text editor workspace
  static Future<void> generateDocumentPdf({
    required String documentTitle,
    required String plainTextContent,
  }) async {
    final pdf = pw.Document();

    // Load your registered IPA font asset for phonetic support
    final fontData = await rootBundle.load(
      'assets/fonts/charisRegular.ttf',
    );
    final ipaFont = pw.Font.ttf(fontData);

    // Split text by newlines to handle paragraph separation gracefully
    final List<String> paragraphs = plainTextContent.split('\n');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(54), // Elegant printing margins
        build: (context) => [
          // Document Header Title Block
          pw.Text(
            documentTitle.isEmpty ? 'Untitled Document' : documentTitle,
            style: pw.TextStyle(
              font: ipaFont,
              fontSize: 26,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Container(height: 2, color: PdfColors.grey300),
          pw.SizedBox(height: 18),

          // Paragraph Rendering Loop
          ...paragraphs.map((text) {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8.0),
              child: pw.Text(
                text,
                style: pw.TextStyle(
                  font: ipaFont,
                  fontSize: 12,
                  lineSpacing: 4, // Clean line spacing for readability
                ),
              ),
            );
          }),
        ],
      ),
    );

    // Open the native Linux system layout print preview frame
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: '${documentTitle.replaceAll(' ', '_')}.pdf',
    );
  }
}
