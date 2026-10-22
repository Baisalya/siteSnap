import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Visible company-provided marks, not a certificate-backed PDF signature.
class PdfReportApproval {
  PdfReportApproval({
    this.companyName = '',
    this.signerName = '',
    this.signerRole = '',
    Uint8List? stampImage,
    Uint8List? signatureImage,
  })  : stampImage = stampImage == null ? null : Uint8List.fromList(stampImage),
        signatureImage =
            signatureImage == null ? null : Uint8List.fromList(signatureImage);

  static const maxNameCharacters = 80;
  static const maxRoleCharacters = 60;
  static const maxImageBytes = 8 * 1024 * 1024;
  final String companyName;
  final String signerName;
  final String signerRole;
  final Uint8List? stampImage;
  final Uint8List? signatureImage;

  PdfReportApproval validate() {
    String clean(String value, int limit) {
      final text = value.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (text.runes.length > limit) {
        throw FormatException(
            'Authorisation text must be $limit characters or fewer.');
      }
      return text;
    }

    final company = clean(companyName, maxNameCharacters);
    final name = clean(signerName, maxNameCharacters);
    final role = clean(signerRole, maxRoleCharacters);
    if (stampImage == null && signatureImage == null) {
      throw const FormatException(
          'Add the selected stamp or signature before generating the PDF.');
    }
    if (stampImage != null && company.isEmpty) {
      throw const FormatException('Enter the company name for this stamp.');
    }
    if (signatureImage != null && name.isEmpty) {
      throw const FormatException('Enter the authorised signatory name.');
    }
    return PdfReportApproval(
        companyName: company,
        signerName: name,
        signerRole: role,
        stampImage: stampImage,
        signatureImage: signatureImage);
  }
}

class ApprovalImageRequest {
  const ApprovalImageRequest(this.bytes, {this.removeWhiteBackground = true});
  final Uint8List bytes;
  final bool removeWhiteBackground;
}

/// Normalise on an isolate. Keep transparent ink and trim surrounding paper.
Uint8List prepareApprovalImage(ApprovalImageRequest request) {
  try {
    return _prepareApprovalImage(request);
  } on FormatException {
    rethrow;
  } catch (_) {
    throw const FormatException(
        'Could not read this image. Choose a PNG, JPG or WebP image.');
  }
}

Uint8List _prepareApprovalImage(ApprovalImageRequest request) {
  if (request.bytes.length > PdfReportApproval.maxImageBytes) {
    throw const FormatException('Choose an image smaller than 8 MB.');
  }
  final decoder = img.findDecoderForData(request.bytes);
  if (decoder is! img.PngDecoder &&
      decoder is! img.JpegDecoder &&
      decoder is! img.WebPDecoder) {
    throw const FormatException('Choose a PNG, JPG or WebP image.');
  }
  final info = decoder?.startDecode(request.bytes);
  if (info == null ||
      info.width <= 0 ||
      info.height <= 0 ||
      info.width * info.height > 16000000) {
    throw const FormatException('Choose an image up to 16 megapixels.');
  }
  final decoded = decoder!.decodeFrame(0);
  if (decoded == null) {
    throw const FormatException('Could not read this image.');
  }
  final image = img.bakeOrientation(decoded).convert(numChannels: 4);
  var left = image.width;
  var right = -1;
  var top = image.height;
  var bottom = -1;
  for (final pixel in image) {
    if (request.removeWhiteBackground &&
        pixel.r >= 242 &&
        pixel.g >= 242 &&
        pixel.b >= 242) {
      pixel.a = 0;
    }
    if (pixel.a < 16) continue;
    if (pixel.x < left) left = pixel.x;
    if (pixel.x > right) right = pixel.x;
    if (pixel.y < top) top = pixel.y;
    if (pixel.y > bottom) bottom = pixel.y;
  }
  if (right < left || bottom < top) {
    throw const FormatException(
        'This image is blank. Choose a visible stamp or signature.');
  }
  var cropped = img.copyCrop(image,
      x: left, y: top, width: right - left + 1, height: bottom - top + 1);
  // Crop before resizing, keeping normalisation stable when a saved stamp is
  // reused. The transparent padding is included in the final 1200-pixel cap.
  if (cropped.width > 1184 || cropped.height > 1184) {
    cropped = cropped.width >= cropped.height
        ? img.copyResize(cropped, width: 1184)
        : img.copyResize(cropped, height: 1184);
  }
  final padded = img.Image(
      width: cropped.width + 16, height: cropped.height + 16, numChannels: 4);
  img.compositeImage(padded, cropped,
      dstX: 8, dstY: 8, blend: img.BlendMode.direct);
  return Uint8List.fromList(img.encodePng(padded));
}

PdfReportApproval preparePdfReportApproval(PdfReportApproval approval) {
  final clean = approval.validate();
  return PdfReportApproval(
    companyName: clean.companyName,
    signerName: clean.signerName,
    signerRole: clean.signerRole,
    // Background cleanup is chosen in the editor; do not change that choice.
    stampImage: clean.stampImage == null
        ? null
        : prepareApprovalImage(ApprovalImageRequest(clean.stampImage!,
            removeWhiteBackground: false)),
    signatureImage: clean.signatureImage == null
        ? null
        : prepareApprovalImage(ApprovalImageRequest(clean.signatureImage!,
            removeWhiteBackground: false)),
  );
}
