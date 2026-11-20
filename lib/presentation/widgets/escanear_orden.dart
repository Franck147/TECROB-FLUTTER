import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/codigo_orden_qr.dart';
import '../../data/models/orden_model.dart';
import '../providers/app_providers.dart';
import 'escaner_codigo_screen.dart';
import 'ui_kit.dart';

/// Abre la cámara, lee el QR de un sticker o del ticket y devuelve la orden.
///
/// Primero la busca entre las órdenes ya cargadas y, si no está, la pide a
/// la base. Devuelve null (y avisa) si se cierra la cámara, si el código no
/// es de una orden o si la orden no existe.
///
/// [leer] reemplaza a la cámara en las pruebas.
Future<OrdenModel?> escanearOrden(
  BuildContext context,
  WidgetRef ref, {
  Future<String?> Function(BuildContext context)? leer,
}) async {
  final leido = await (leer ??
      (ctx) => EscanerCodigoScreen.abrir(
            ctx,
            titulo: 'Escanear orden',
            ayuda: 'Apunta al QR del sticker o del ticket',
          ))(context);
  if (leido == null || !context.mounted) return null;

  final codigo = CodigoOrdenQr.interpretar(leido);
  if (codigo == null) {
    mostrarAviso(context, 'Ese código no es de una orden: $leido', esError: true);
    return null;
  }

  var orden = codigo.buscarEn(ref.read(ordenesProvider).todasLasOrdenes);
  if (orden == null) {
    try {
      final repo = ref.read(ordenRepositoryProvider);
      orden = codigo.id != null
          ? await repo.obtenerOrdenPorId(codigo.id!)
          : await repo.obtenerOrdenPorNumero(codigo.numeroOrdenBuscado!);
    } catch (e) {
      if (context.mounted) {
        mostrarAviso(context, 'No se pudo buscar la orden ${codigo.texto}: $e', esError: true);
      }
      return null;
    }
  }

  if (orden == null && context.mounted) {
    mostrarAviso(context, 'No se encontró la orden ${codigo.texto}', esError: true);
  }
  return orden;
}
