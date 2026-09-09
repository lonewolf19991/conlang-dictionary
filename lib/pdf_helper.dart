import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfHelper {
  static void _log(String message) {
    debugPrint('[PdfHelper] $message');
  }

  // Rasterizes Undinian font text into PNG bytes with custom color support
  static Future<Uint8List> _renderUndinianToImage(
    String text, {
    double fontSize = 48.0,
    ui.Color color = const ui.Color(0xFF000000),
  }) async {
    try {
      final builder = ui.ParagraphBuilder(
        ui.ParagraphStyle(
          textAlign: ui.TextAlign.left,
          textDirection: ui.TextDirection.ltr,
        ),
      )
        ..pushStyle(ui.TextStyle(
          fontFamily: 'Undinian',
          fontSize: fontSize,
          color: color,
        ))
        ..addText(text);

      final paragraph = builder.build();
      paragraph.layout(const ui.ParagraphConstraints(width: 2000));

      final width = paragraph.maxIntrinsicWidth.ceil();
      final height = paragraph.height.ceil();

      if (width <= 0 || height <= 0) {
        return Uint8List(0);
      }

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      
      canvas.drawParagraph(paragraph, ui.Offset.zero);
      
      final picture = recorder.endRecording();
      final image = await picture.toImage(width + 10, height + 10);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData!.buffer.asUint8List();
    } catch (e) {
      _log('Error rendering Undinian image: $e');
      return Uint8List(0);
    }
  }

  /// Dictionary View PDF Export (Table format with filtered/full selection support)
  static Future<void> generateDictionaryPdf({
    required List<Map<String, dynamic>> entries,
    required bool printAll,
  }) async {
    _log('generateDictionaryPdf called with ${entries.length} entries (printAll: $printAll).');
    final pdf = pw.Document();

    pw.Font? charisFont;
    try {
      final charisFontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
      charisFont = pw.Font.ttf(charisFontData);
    } catch (_) {
      charisFont = pw.Font.helvetica();
    }

    pdf.addPage(
      pw.MultiPage(
        maxPages: 500,
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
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
                    font: charisFont,
                  ),
                ),
                pw.Text(
                  'Total Entries: ${entries.length}',
                  style: pw.TextStyle(fontSize: 12, font: charisFont),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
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
              font: charisFont,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.deepPurple,
            ),
            cellStyle: pw.TextStyle(font: charisFont, fontSize: 11),
            cellAlignment: pw.Alignment.topLeft,
            columnWidths: {
              0: const pw.FlexColumnWidth(2),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(1.5),
              3: const pw.FlexColumnWidth(3.5),
            },
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: printAll ? 'Full_Dictionary.pdf' : 'Filtered_Dictionary.pdf',
    );
  }

  /// Text Editor Workspace PDF Export
  static Future<void> generateDocumentPdf({
    required String documentTitle,
    required String plainTextContent,
  }) async {
    _log('generateDocumentPdf called for: $documentTitle');
    final pdf = pw.Document();

    pw.Font? charisFont;
    try {
      final charisFontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
      charisFont = pw.Font.ttf(charisFontData);
    } catch (_) {
      charisFont = pw.Font.helvetica();
    }

    final List<String> paragraphs = plainTextContent.split('\n');
    final title = documentTitle.isEmpty ? 'Untitled Document' : documentTitle;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(54),
        build: (context) => [
          pw.Text(
            title,
            style: pw.TextStyle(
              font: charisFont,
              fontSize: 26,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Container(height: 2, color: PdfColors.grey300),
          pw.SizedBox(height: 18),
          ...paragraphs.map((text) {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8.0),
              child: pw.Text(
                text,
                style: pw.TextStyle(
                  font: charisFont,
                  fontSize: 12,
                  lineSpacing: 4,
                ),
              ),
            );
          }),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: '${title.replaceAll(' ', '_')}.pdf',
    );
  }

  /// Linguistic Glossing Tool PDF Export (aligned word columns, colored words/glyphs)
  static Future<void> generateGlossingPdf({
    required dynamic glossingRows,
    String? documentTitle,
  }) async {
    _log('generateGlossingPdf called.');
    final pdf = pw.Document();

    pw.Font? charisFont;
    try {
      final charisFontData = await rootBundle.load('assets/fonts/charisRegular.ttf');
      charisFont = pw.Font.ttf(charisFontData);
    } catch (_) {
      charisFont = pw.Font.helvetica();
    }

    final docTitle = documentTitle ?? 'Linguistic Glossing Analysis';

    PdfColor _colorToPdfColor(Color color) {
      return PdfColor.fromInt(color.value);
    }

    // Pre-render Undinian images for all rows and words with their corresponding colors
    List<Map<int, Uint8List>> rowUndinianImages = [];
    for (var row in glossingRows) {
      Map<int, Uint8List> imgMap = {};
      final String undinianText = (row.undinian.text ?? '').toString();
      final List<String> words = undinianText.split(' ').where((String w) => w.isNotEmpty).toList();
      final uColors = row.undianianWordColors ?? row.undinianWordColors ?? {};

      for (int i = 0; i < words.length; i++) {
        final color = uColors[i];
        final uiColor = color != null 
            ? ui.Color(color.value) 
            : const ui.Color(0xFF000000);

        final imgBytes = await _renderUndinianToImage(words[i], color: uiColor);
        if (imgBytes.isNotEmpty) {
          imgMap[i] = imgBytes;
        }
      }
      rowUndinianImages.add(imgMap);
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          pw.Text(
            docTitle,
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              font: charisFont,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Container(height: 1.5, color: PdfColors.grey400),
          pw.SizedBox(height: 20),
          ...List.generate(glossingRows.length, (rowIndex) {
            final row = glossingRows[rowIndex];
            final String uText = (row.undinian.text ?? '').toString();
            final String iText = (row.ipa.text ?? '').toString();
            final String lText = (row.leipzig.text ?? '').toString();
            final String eText = (row.english.text ?? '').toString();

            if (uText.isEmpty && iText.isEmpty && lText.isEmpty && eText.isEmpty) {
              return pw.SizedBox.shrink();
            }

            final List<String> uWords = uText.split(' ').where((String w) => w.isNotEmpty).toList();
            final List<String> iWords = iText.split(' ').where((String w) => w.isNotEmpty).toList();
            final List<String> lWords = lText.split(' ').where((String w) => w.isNotEmpty).toList();
            final List<String> eWords = eText.split(' ').where((String w) => w.isNotEmpty).toList();

            final int maxCols = [uWords.length, iWords.length, lWords.length, eWords.length]
                .reduce((a, b) => a > b ? a : b);

            if (maxCols == 0) return pw.SizedBox.shrink();

            final uColors = row.undianianWordColors ?? row.undinianWordColors ?? {};
            final iColors = row.ipaWordColors ?? {};
            final lColors = row.leipzigWordColors ?? {};
            final eColors = row.englishWordColors ?? {};
            final imgMap = rowUndinianImages[rowIndex];

            List<pw.TableRow> tableRows = [];

            // 1. Undinian Row
            List<pw.Widget> uRowCells = [];
            for (int col = 0; col < maxCols; col++) {
              if (col < uWords.length) {
                final color = uColors[col];
                final pdfColor = color != null ? _colorToPdfColor(color) : null;
                final img = imgMap[col];

                uRowCells.add(
                  pw.Container(
                    padding: const pw.EdgeInsets.only(bottom: 6, right: 12),
                    child: img != null
                        ? pw.Image(pw.MemoryImage(img), height: 22, alignment: pw.Alignment.centerLeft)
                        : pw.Text(uWords[col], style: pw.TextStyle(font: charisFont, fontSize: 12)),
                  ),
                );
              } else {
                uRowCells.add(pw.SizedBox());
              }
            }
            tableRows.add(pw.TableRow(children: uRowCells));

            // 2. IPA Row
            List<pw.Widget> iRowCells = [];
            for (int col = 0; col < maxCols; col++) {
              if (col < iWords.length) {
                final color = iColors[col];
                final pdfColor = color != null ? _colorToPdfColor(color) : null;
                iRowCells.add(
                  pw.Container(
                    padding: const pw.EdgeInsets.only(bottom: 6, right: 12),
                    child: pw.Text(
                      iWords[col],
                      style: pw.TextStyle(
                        font: charisFont,
                        fontSize: 11,
                        fontStyle: pw.FontStyle.italic,
                        color: pdfColor ?? PdfColors.black,
                      ),
                    ),
                  ),
                );
              } else {
                iRowCells.add(pw.SizedBox());
              }
            }
            tableRows.add(pw.TableRow(children: iRowCells));

            // 3. Leipzig Row
            List<pw.Widget> lRowCells = [];
            for (int col = 0; col < maxCols; col++) {
              if (col < lWords.length) {
                final color = lColors[col];
                final pdfColor = color != null ? _colorToPdfColor(color) : null;
                lRowCells.add(
                  pw.Container(
                    padding: const pw.EdgeInsets.only(bottom: 6, right: 12),
                    child: pw.Text(
                      lWords[col],
                      style: pw.TextStyle(
                        font: charisFont,
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: pdfColor ?? PdfColors.black,
                      ),
                    ),
                  ),
                );
              } else {
                lRowCells.add(pw.SizedBox());
              }
            }
            tableRows.add(pw.TableRow(children: lRowCells));

            // 4. English Row
            List<pw.Widget> eRowCells = [];
            for (int col = 0; col < maxCols; col++) {
              if (col < eWords.length) {
                final color = eColors[col];
                final pdfColor = color != null ? _colorToPdfColor(color) : null;
                eRowCells.add(
                  pw.Container(
                    padding: const pw.EdgeInsets.only(bottom: 6, right: 12),
                    child: pw.Text(
                      eWords[col],
                      style: pw.TextStyle(
                        font: charisFont,
                        fontSize: 11,
                        color: pdfColor ?? PdfColors.black,
                      ),
                    ),
                  ),
                );
              } else {
                eRowCells.add(pw.SizedBox());
              }
            }
            tableRows.add(pw.TableRow(children: eRowCells));

            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 24),
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300, width: 1),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              ),
              child: pw.Table(
                defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
                children: tableRows,
              ),
            );
          }),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Undinian_Glossing.pdf',
    );
  }
}