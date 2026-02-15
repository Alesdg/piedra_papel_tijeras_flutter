import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:piedra_papel_tijeras/service/model_service.dart';

class GameScreen extends StatefulWidget {
  final List<CameraDescription> cameras;

  const GameScreen({Key? key, required this.cameras}) : super(key: key);

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late CameraController _cameraController;
  final ModelService _modelService = ModelService();

  String userMove = "Esperando...";
  String appMove = "";
  String result = "";
  bool _isPlaying = false;
  bool _isProcessing = false;
  Timer? _gameTimer;
  int _countdown = 5;
  int _roundNumber = 0;

  // Intervalo entre capturas (en segundos)
  static const int captureInterval = 5;

  @override
  void initState() {
    super.initState();
    _initCamera();
    _loadModel();
  }

  Future<void> _initCamera() async {
    if (widget.cameras.isEmpty) {
      setState(() {
        userMove = 'No se encontró ninguna cámara';
      });
      return;
    }

    _cameraController = CameraController(
      widget.cameras[0],
      ResolutionPreset.medium,
      enableAudio: false,
    );

    try {
      await _cameraController.initialize();
      if (mounted) setState(() {});
    } catch (e) {
      setState(() {
        userMove = 'Error al inicializar la cámara: $e';
      });
    }
  }

  Future<void> _loadModel() async {
    try {
      await _modelService.loadModel();
      setState(() {
        userMove = 'Presiona "Jugar" para comenzar';
      });
    } catch (e) {
      setState(() {
        userMove = 'Error al cargar el modelo: $e';
      });
    }
  }

  void _toggleGame() {
    if (_isPlaying) {
      _stopGame();
    } else {
      _startGame();
    }
  }

  void _startGame() {
    if (!_modelService.isModelLoaded) return;

    setState(() {
      _isPlaying = true;
      _countdown = captureInterval;
      _roundNumber = 0;
      userMove = "¡Prepárate!";
      appMove = "";
      result = "";
    });

    // Iniciar cuenta regresiva
    _gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        _countdown--;
      });

      if (_countdown == 0) {
        _playRound();
        _countdown = captureInterval;
      }
    });
  }

  void _stopGame() {
    _gameTimer?.cancel();
    setState(() {
      _isPlaying = false;
      _countdown = captureInterval;
      _roundNumber = 0;
      userMove = "Juego detenido. Presiona 'Jugar' para reiniciar";
      appMove = "";
      result = "";
    });
  }

  Future<void> _playRound() async {
    if (_isProcessing || !_isPlaying) return;

    setState(() {
      _isProcessing = true;
      _roundNumber++;
      userMove = "📸 Capturando ronda $_roundNumber...";
    });

    try {
      // Capturar imagen
      final XFile image = await _cameraController.takePicture();
      final File imageFile = File(image.path);

      // Predecir jugada del usuario
      final prediction = await _modelService.predictImage(imageFile);

      // Jugada de la app
      final app = _modelService.getRandomMove();

      // Calcular resultado
      final gameResult = _modelService.calculateWinner(prediction, app);

      if (mounted && _isPlaying) {
        setState(() {
          userMove = prediction;
          appMove = app;
          result = "$gameResult - Ronda $_roundNumber";
          _isProcessing = false;
        });

        // Mensaje para la siguiente ronda
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted && _isPlaying && _countdown > 2) {
            setState(() {
              result = "$gameResult - Nueva ronda en $_countdown segundos...";
            });
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          userMove = "Error: $e";
          _isProcessing = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    _cameraController.dispose();
    _modelService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_cameraController.value.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('🪨 📄 ✂️ Piedra Papel Tijeras'),
        centerTitle: true,
        backgroundColor: _isPlaying ? Colors.green : Colors.blue,
      ),
      body: Column(
        children: [
          // Vista de cámara
          Expanded(
            flex: 3,
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: _cameraController.value.aspectRatio,
                  child: CameraPreview(_cameraController),
                ),
                // Contador en pantalla
                if (_isPlaying)
                  Positioned(
                    top: 20,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 30,
                          vertical: 15,
                        ),
                        decoration: BoxDecoration(
                          color: _countdown <= 2
                              ? Colors.red.withValues(alpha: 0.8)
                              : Colors.black54,
                          borderRadius: BorderRadius.circular(50),
                        ),
                        child: Text(
                          _countdown.toString(),
                          style: const TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                // Indicador de ronda
                if (_isPlaying && _roundNumber > 0)
                  Positioned(
                    top: 90,
                    right: 20,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Ronda $_roundNumber',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Panel de información
          Expanded(
            flex: 2,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Tu jugada
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "Tú: ",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          userMove,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Jugada de la app
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "App: ",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),
                      Text(
                        appMove.isEmpty ? "-" : appMove,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Resultado
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: result.contains("Ganaste")
                          ? Colors.green.withValues(alpha: 0.2)
                          : result.contains("Perdiste")
                              ? Colors.red.withValues(alpha: 0.2)
                              : Colors.blue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      result.isEmpty ? "Esperando..." : result,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: result.contains("Ganaste")
                            ? Colors.green.shade700
                            : result.contains("Perdiste")
                                ? Colors.red.shade700
                                : Colors.blue.shade700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Botón principal
                  ElevatedButton.icon(
                    onPressed: _toggleGame,
                    icon: Icon(
                      _isPlaying ? Icons.stop : Icons.play_arrow,
                      size: 20,
                    ),
                    label: Text(
                      _isPlaying ? "Detener" : "Jugar",
                      style: const TextStyle(fontSize: 18),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isPlaying ? Colors.red : Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
