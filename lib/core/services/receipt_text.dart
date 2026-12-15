import 'dart:typed_data';
import 'dart:ui' as ui;

final _nonAscii = RegExp(r'[^\x20-\x7E]');

bool needsReceiptRaster(String text) => _nonAscii.hasMatch(text);

Future<({Uint8List png, double width, double height})> rasterizeReceiptText(
  String text, {
  required double maxWidth,
  required double fontSize,
  bool bold = false,
  double scale = 1,
}) async {
  final paragraph = (ui.ParagraphBuilder(ui.ParagraphStyle(
    fontSize: fontSize,
    fontWeight: bold ? ui.FontWeight.bold : ui.FontWeight.normal,
  ))
        ..addText(text))
      .build()
    ..layout(ui.ParagraphConstraints(width: maxWidth));
  final width = paragraph.longestLine.ceilToDouble().clamp(1.0, maxWidth);
  final height = paragraph.height.ceilToDouble();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)..scale(scale);
  canvas.drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src);
  canvas.drawParagraph(paragraph, ui.Offset.zero);
  final picture = recorder.endRecording();
  try {
    final image =
        await picture.toImage((width * scale).ceil(), (height * scale).ceil());
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      return (png: bytes!.buffer.asUint8List(), width: width, height: height);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
    paragraph.dispose();
  }
}
