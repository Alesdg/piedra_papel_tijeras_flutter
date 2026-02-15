import 'dart:io';
import 'dart:math';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;

class ModelService {
  Interpreter? _interpreter;
  final List<String> _labels = ['Piedra', 'Papel', 'Tijeras'];

  bool get isModelLoaded => _interpreter != null;

  Future<void> loadModel() async {
    try {
      _interpreter = await Interpreter.fromAsset('assets/model.tflite');
      
      var inputTensor = _interpreter!.getInputTensor(0);
      var outputTensor = _interpreter!.getOutputTensor(0);
      
      print('Modelo cargado:');
      print('   Input: ${inputTensor.shape} tipo: ${inputTensor.type}');
      print('   Output: ${outputTensor.shape} tipo: ${outputTensor.type}');
    } catch (e) {
      print('Error al cargar modelo: $e');
      rethrow;
    }
  }

  Future<String> predictImage(File imageFile) async {
    if (_interpreter == null) {
      throw Exception('Modelo no cargado');
    }

    try {
      // Leer y decodificar imagen
      final bytes = await imageFile.readAsBytes();
      img.Image? image = img.decodeImage(bytes);
      
      if (image == null) {
        throw Exception('Error al decodificar imagen');
      }

      // Crop cuadrado centrado
      int cropSize = image.width < image.height ? image.width : image.height;
      int offsetX = (image.width - cropSize) ~/ 2;
      int offsetY = (image.height - cropSize) ~/ 2;
      
      img.Image croppedImage = img.copyCrop(
        image,
        x: offsetX,
        y: offsetY,
        width: cropSize,
        height: cropSize,
      );

      // Redimensionar a 224x224
      img.Image resizedImage = img.copyResize(croppedImage, width: 224, height: 224);

      // Convertir a uint8 (0-255)
      var inputBytes = <int>[];
      
      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          var pixel = resizedImage.getPixel(x, y);
          inputBytes.add(pixel.r.toInt());
          inputBytes.add(pixel.g.toInt());
          inputBytes.add(pixel.b.toInt());
        }
      }

      // Obtener tensors
      var inputTensor = _interpreter!.getInputTensor(0);
      var outputTensor = _interpreter!.getOutputTensor(0);
      
      // Copiar datos
      inputTensor.data.setRange(0, inputBytes.length, inputBytes);
      
      // Ejecutar inferencia
      _interpreter!.invoke();
      
      // Leer resultado
      var outputData = outputTensor.data;
      var outputValues = List<int>.filled(3, 0);
      for (int i = 0; i < 3; i++) {
        outputValues[i] = outputData[i];
      }

      // Dequantizar
      List<double> probs = outputValues.map((q) {
        return 0.00390625 * q;
      }).toList();

      // Encontrar máximo
      int maxIndex = 0;
      double maxProb = probs[0];
      
      for (int i = 1; i < probs.length; i++) {
        if (probs[i] > maxProb) {
          maxProb = probs[i];
          maxIndex = i;
        }
      }

      return _labels[maxIndex];
    } catch (e) {
      print('❌ Error en predicción: $e');
      rethrow;
    }
  }

  String getRandomMove() {
    final random = Random();
    return _labels[random.nextInt(3)];
  }

  String calculateWinner(String userMove, String appMove) {
    if (userMove == appMove) return "Empate 🤝";
    
    if ((userMove == "Piedra" && appMove == "Tijeras") ||
        (userMove == "Papel" && appMove == "Piedra") ||
        (userMove == "Tijeras" && appMove == "Papel")) {
      return "¡Ganaste! 🎉";
    }
    
    return "Perdiste 😢";
  }

  void dispose() {
    _interpreter?.close();
  }
}