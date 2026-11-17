import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'ui_kit.dart';

/// Lector de códigos con la cámara. Devuelve el texto del primer código de
/// barras o QR que reconoce, o null si se cierra sin leer nada.
///
/// Se usa para el N° de serie: las etiquetas de laptops e impresoras lo traen
/// en código de barras y leerlo evita los errores de copiarlo a mano.
class EscanerCodigoScreen extends StatefulWidget {
  final String titulo;
  final String ayuda;

  const EscanerCodigoScreen({
    super.key,
    this.titulo = 'Leer código',
    this.ayuda = 'Apunta la cámara al código de barras',
  });

  /// La cámara sólo se puede usar en celular, tablet, Mac y navegador. En
  /// Windows y Linux de escritorio no hay lector, y el botón no se muestra.
  static bool get disponible =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  static Future<String?> abrir(
    BuildContext context, {
    String titulo = 'Leer código',
    String ayuda = 'Apunta la cámara al código de barras',
  }) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        fullscreenDialog: true,
        builder: (_) => EscanerCodigoScreen(titulo: titulo, ayuda: ayuda),
      ),
    );
  }

  @override
  State<EscanerCodigoScreen> createState() => _EscanerCodigoScreenState();
}

class _EscanerCodigoScreenState extends State<EscanerCodigoScreen> {
  final _camara = MobileScannerController();

  /// La cámara sigue detectando mientras la pantalla se cierra; sin esto se
  /// intentaría cerrar dos veces.
  bool _leido = false;

  @override
  void dispose() {
    _camara.dispose();
    super.dispose();
  }

  void _alDetectar(BarcodeCapture captura) {
    if (_leido) return;
    for (final codigo in captura.barcodes) {
      final texto = codigo.rawValue?.trim() ?? '';
      if (texto.isEmpty) continue;
      _leido = true;
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      Navigator.of(context).pop(texto);
      return;
    }
  }

  String _mensajeDeError(MobileScannerException error) {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'La app no tiene permiso para usar la cámara. Actívalo en los '
            'ajustes del dispositivo o del navegador y vuelve a intentarlo.';
      case MobileScannerErrorCode.unsupported:
        return 'Este dispositivo no tiene una cámara que se pueda usar para '
            'leer códigos.';
      default:
        return 'No se pudo abrir la cámara.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _camara,
            onDetect: _alDetectar,
            // Sobre fondo oscuro, igual que la cámara, para que la cabecera
            // blanca se siga leyendo.
            errorBuilder: (context, error) => _SinCamara(mensaje: _mensajeDeError(error)),
            // El marco y la ayuda sólo aparecen con la cámara funcionando. El
            // marco indica dónde poner el código pero no recorta la lectura:
            // se detecta en toda la imagen.
            overlayBuilder: (context, _) => _Guia(ayuda: widget.ayuda),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: [
                    _BotonSobreCamara(
                      icono: Icons.close_rounded,
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          shadows: [Shadow(blurRadius: 8, color: Colors.black54)],
                        ),
                      ),
                    ),
                    // El navegador no deja encender la linterna.
                    if (!kIsWeb)
                      _BotonSobreCamara(
                        icono: Icons.flashlight_on_outlined,
                        tooltip: 'Linterna',
                        onPressed: _camara.toggleTorch,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Marco y texto de ayuda que se dibujan sobre la imagen de la cámara.
class _Guia extends StatelessWidget {
  final String ayuda;

  const _Guia({required this.ayuda});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.82,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: AspectRatio(
                  aspectRatio: 1.9,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white, width: 2.5),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    ayuda,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lo que se ve cuando no hay cámara o falta el permiso.
class _SinCamara extends StatelessWidget {
  final String mensaje;

  const _SinCamara({required this.mensaje});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 44),
                const SizedBox(height: 16),
                const Text(
                  'Cámara no disponible',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  mensaje,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.45),
                ),
                const SizedBox(height: 20),
                BotonApp(
                  texto: 'Volver y escribirlo a mano',
                  tipo: TipoBoton.tonal,
                  alto: 46,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BotonSobreCamara extends StatelessWidget {
  final IconData icono;
  final String tooltip;
  final VoidCallback onPressed;

  const _BotonSobreCamara({
    required this.icono,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return BotonIcono(
      icono: icono,
      tooltip: tooltip,
      conBorde: false,
      fondo: Colors.black.withValues(alpha: 0.55),
      color: Colors.white,
      onPressed: onPressed,
    );
  }
}
