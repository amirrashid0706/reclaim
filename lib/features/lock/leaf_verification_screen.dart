import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import '../../core/theme.dart';

class LeafVerificationScreen extends StatefulWidget {
  const LeafVerificationScreen({super.key});

  @override
  State<LeafVerificationScreen> createState() => _LeafVerificationScreenState();
}

class _LeafVerificationScreenState extends State<LeafVerificationScreen> {
  CameraController? _controller;
  Future<void>? _initializeControllerFuture;
  bool _isProcessing = false;
  String? _message;
  final ImageLabeler _imageLabeler = ImageLabeler(
    options: ImageLabelerOptions(),
  );

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    final firstCamera = cameras.first;

    _controller = CameraController(firstCamera, ResolutionPreset.medium);

    _initializeControllerFuture = _controller!.initialize();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _imageLabeler.close();
    super.dispose();
  }

  Future<void> _takePicture() async {
    if (_controller == null || !_controller!.value.isInitialized) {
      return;
    }

    if (_isProcessing) return;

    setState(() {
      _isProcessing = true;
      _message = "Analyzing...";
    });

    try {
      await _initializeControllerFuture;

      final image = await _controller!.takePicture();
      final inputImage = InputImage.fromFilePath(image.path);
      final labels = await _imageLabeler.processImage(inputImage);

      bool isLeaf = false;
      for (final label in labels) {
        final text = label.label.toLowerCase();
        // Check for keywords related to leaves/plants
        if (text.contains('leaf') ||
            text.contains('plant') ||
            text.contains('tree') ||
            text.contains('flower') ||
            text.contains('vegetation')) {
          isLeaf = true;
          break;
        }
      }

      if (isLeaf) {
        if (mounted) {
          setState(() {
            _message = "Verified! It's a leaf.";
          });
          await Future.delayed(const Duration(seconds: 1));
          Navigator.pop(context, true);
        }
      } else {
        if (mounted) {
          setState(() {
            _message = "Not a leaf. Try again.";
            _isProcessing = false;
          });
        }
      }
    } catch (e) {
      print(e);
      if (mounted) {
        setState(() {
          _message = "Error: $e";
          _isProcessing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return Stack(
              children: [
                // Camera Preview
                Center(child: CameraPreview(_controller!)),

                // Overlay
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    color: Colors.black54,
                    child: SafeArea(
                      child: Column(
                        children: [
                          const Text(
                            "Find a Leaf",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            "Take a picture of a real leaf to unlock.",
                            style: TextStyle(color: Colors.white70),
                          ),
                          if (_message != null) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _message!,
                                style: const TextStyle(
                                  color: ReclaimTheme.successGreen,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

                // Capture Button
                Positioned(
                  bottom: 30,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: GestureDetector(
                      onTap: _takePicture,
                      child: Container(
                        height: 80,
                        width: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                          color: _isProcessing ? Colors.grey : Colors.white24,
                        ),
                        child: _isProcessing
                            ? const CircularProgressIndicator(
                                color: ReclaimTheme.successGreen,
                              )
                            : const Icon(
                                Icons.camera_alt,
                                color: Colors.white,
                                size: 40,
                              ),
                      ),
                    ),
                  ),
                ),

                // Close button (optional, maybe we don't want them to exit easily?)
                // For now, let's allow backing out to choose another challenge if they want?
                // The prompt says "user task are ONLY to go out and take a picture",
                // imply strictly this challenge.
                // But generally users might be stuck if camera fails.
                // Let's add a back button for now that goes back to challenge selection.
                Positioned(
                  top: 40,
                  left: 20,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
              ],
            );
          } else {
            return const Center(child: CircularProgressIndicator());
          }
        },
      ),
    );
  }
}
