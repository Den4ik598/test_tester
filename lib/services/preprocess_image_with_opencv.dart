import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:opencv_dart/opencv_dart.dart' as cv;

class PreprocessImageWithOpencv {
  static Uint8List preprocessImageWithOpenCv(
    String imagePath, {
    bool blackAndWhite = false,
    bool sharpen = false,
    bool addEdgePadding = true,
  }) {
    final src = cv.imread(imagePath);
    if (src.isEmpty) {
      throw Exception('OpenCV error from take image');
    }

    var processed = blackAndWhite ? _blackAndWhiteWithoutShadows(src) : src;
    if (sharpen) {
      processed = _sharpen(processed);
    }
    if (addEdgePadding) {
      processed = _addEdgePadding(processed);
    }

    final encoded = cv.imencode('.jpg', processed);
    if (!encoded.$1) {
      throw Exception('OpenCV не смог закодировать изображение в JPG');
    }
    return encoded.$2;
  }

  static cv.Mat _blackAndWhiteWithoutShadows(cv.Mat src) {
    final gray = cv.cvtColor(src, cv.COLOR_BGR2GRAY);
    final background = cv.gaussianBlur(
      gray,
      (0, 0),
      _shadowBlurSigma(src.rows, src.cols),
    );
    final withoutShadows = cv.divide(gray, background, scale: 230);
    final normalized = cv.normalize(
      withoutShadows,
      cv.Mat.empty(),
      alpha: 18,
      beta: 238,
      normType: cv.NORM_MINMAX,
    );
    final denoised = cv.bilateralFilter(normalized, 5, 35, 35);
    final clahe = cv.createCLAHE(clipLimit: 1.2, tileGridSize: (12, 12));
    final contrast = clahe.apply(denoised);
    final softGrayscale = cv.addWeighted(contrast, 0.82, gray, 0.18, 0);

    return cv.cvtColor(softGrayscale, cv.COLOR_GRAY2BGR);
  }

  static cv.Mat _sharpen(cv.Mat src) {
    final contrastImage = _enhanceContrast(src);
    final blurred = cv.gaussianBlur(contrastImage, (0, 0), 1.0);

    return cv.addWeighted(contrastImage, 1.4, blurred, -0.4, 0);
  }

  static cv.Mat _enhanceContrast(cv.Mat src) {
    final lab = cv.cvtColor(src, cv.COLOR_BGR2Lab);
    final channels = cv.split(lab);
    final l = channels[0];
    final a = channels[1];
    final b = channels[2];
    final clahe = cv.createCLAHE(clipLimit: 2.0, tileGridSize: (8, 8));
    final l2 = clahe.apply(l);
    final vec = cv.VecMat.fromList([l2, a, b]);
    final mergedLab = cv.merge(vec);

    return cv.cvtColor(mergedLab, cv.COLOR_Lab2BGR);
  }

  static cv.Mat _addEdgePadding(cv.Mat src) {
    final padding = _edgePaddingSize(src.rows, src.cols);

    return cv.copyMakeBorder(
      src,
      padding,
      padding,
      padding,
      padding,
      cv.BORDER_CONSTANT,
      value: cv.Scalar.all(114),
    );
  }

  static double _shadowBlurSigma(int rows, int cols) {
    final shortestSide = rows < cols ? rows : cols;
    var sigma = shortestSide / 22;
    if (sigma < 18) sigma = 18;
    if (sigma > 58) sigma = 58;

    return sigma.toDouble();
  }

  static int _edgePaddingSize(int rows, int cols) {
    final shortestSide = rows < cols ? rows : cols;
    var size = (shortestSide / 25).round();
    if (size < 24) size = 24;
    if (size > 96) size = 96;

    return size;
  }

  static Future<DecodedImageSize> readImageSize(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;

    return DecodedImageSize(width: image.width, height: image.height);
  }
}

class DecodedImageSize {
  const DecodedImageSize({required this.width, required this.height});

  final int width;
  final int height;
}
