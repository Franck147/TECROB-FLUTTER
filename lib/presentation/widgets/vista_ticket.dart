/// Réplicas en pantalla del ticket de 80 mm y de los stickers, para ver lo
/// que se va a imprimir antes de mandarlo a la impresora. Las usan la
/// pantalla de impresión y los ajustes del ticket del administrador.
library;

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/especificaciones_pc.dart';
import '../../core/services/sticker_label_service.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/ajustes_ticket_model.dart';
import '../../data/models/cliente_model.dart';
import '../../data/models/equipo_model.dart';
import '../../data/models/orden_model.dart';
import 'orden_extras.dart';
import 'ui_kit.dart';

const Color _tinta = Color(0xFF111827);
const Color _tinta2 = Color(0xFF4B5563);

/// Orden ficticia para las vistas previas y las impresiones de prueba.
OrdenModel ordenDeMuestra() => OrdenModel(
      id: 0,
      numeroOrden: 'ORD-PRUEBA',
      estado: 'pendiente',
      createdAt: DateTime.now().toIso8601String(),
      cliente: ClienteModel(id: 0, nombre: 'Cliente', apellido: 'de Prueba', telefono: '999888777'),
      equipo: EquipoModel(
        id: 0,
        tipo: 'laptop',
        marca: 'Dell',
        modelo: 'Inspiron 15',
        numeroSerie: 'TEST-001',
        desperfecto: 'Impresión de prueba del ticket de 80 mm.',
        accesorios: 'Cargador, Funda',
        especificaciones: 'Procesador: Intel Core i5\nPlaca madre: Dell 0VHXCD\nRAM: 8 GB DDR4',
      ),
    );

/// Réplica en pantalla del ticket que genera `PdfInvoiceService`, con el
/// encabezado, los términos y el pie de [ajustes].
class VistaTicket extends StatelessWidget {
  final OrdenModel orden;

  /// Los stickers recortables que van al pie; vacío si no se incluyen.
  final List<StickerItem> stickers;

  /// Sin ellos usa los vigentes.
  final AjustesTicket? ajustes;

  const VistaTicket({super.key, required this.orden, this.stickers = const [], this.ajustes});

  @override
  Widget build(BuildContext context) {
    final a = ajustes ?? AjustesTicket.vigentes.value;
    final cliente = orden.cliente;
    final equipo = orden.equipo;
    final accesorios = orden.listaAccesorios;
    final razonSocial = a.razonSocial.trim();

    return Center(
      child: Container(
        key: const Key('vista-ticket'),
        constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [
            BoxShadow(color: Color(0x1A000000), blurRadius: 24, offset: Offset(0, 8)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (a.mostrarLogo) ...[
              Center(
                child: Image.asset(
                  AppConstants.logoImpresionAsset,
                  width: 184,
                  filterQuality: FilterQuality.medium,
                  semanticLabel: 'TecrobSys',
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (razonSocial.isNotEmpty)
              Text(
                razonSocial,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: a.mostrarLogo ? 12 : 16,
                  fontWeight: FontWeight.w700,
                  color: _tinta,
                ),
              ),
            if (a.lineasEncabezado.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                a.lineasEncabezado.join('\n'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, height: 1.45, color: _tinta2),
              ),
            ],
            const _Guiones(),
            const Text(
              'ORDEN DE SERVICIO',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                color: _tinta,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              orden.codigoCorto,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: _tinta),
            ),
            Text(
              '${DateFormatter.formatearFechaHora(orden.createdAt)} · ${orden.tecnicoCorto}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: _tinta2),
            ),
            const SizedBox(height: 8),
            const Center(child: Icon(Icons.qr_code_2_rounded, size: 120, color: _tinta)),
            const SizedBox(height: 4),
            Text(
              'Entrega estimada: ${(orden.fechaPrometida ?? '').trim().isEmpty ? 'Por definir' : DateFormatter.formatearFechaCorta(orden.fechaPrometida)}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _tinta),
            ),
            const _Guiones(),
            const _Seccion('CLIENTE'),
            _Fila('Nombre', cliente?.nombreCompleto ?? '—'),
            if ((cliente?.dni ?? '').isNotEmpty) _Fila('DNI', cliente!.dni!),
            _Fila('Celular', cliente?.telefono ?? '—'),
            const _Seccion('EQUIPO'),
            _Fila('Tipo', equipo?.tipoFormateado ?? '—'),
            _Fila('Marca / modelo', equipo?.nombreCompleto ?? '—'),
            if ((equipo?.numeroSerie ?? '').isNotEmpty) _Fila('N° de serie', equipo!.numeroSerie!),
            for (final (etiqueta, valor) in EspecificacionesPc.leer(equipo?.especificaciones))
              _Fila(etiqueta, valor),
            if ((equipo?.descripcionGeneral ?? '').trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Estado al recibir: ${equipo!.descripcionGeneral!.trim()}',
                  style: const TextStyle(fontSize: 11.5, height: 1.35, color: _tinta2),
                ),
              ),
            const _Seccion('FALLA REPORTADA'),
            Text(
              (equipo?.desperfecto ?? '').trim().isEmpty ? '—' : equipo!.desperfecto!.trim(),
              style: const TextStyle(fontSize: 12, height: 1.4, color: _tinta),
            ),
            const _Seccion('ACCESORIOS (CON STICKER)'),
            if (accesorios.isEmpty)
              const Text('Sin accesorios', style: TextStyle(fontSize: 12, color: _tinta))
            else
              for (var i = 0; i < accesorios.length; i++)
                _Fila(codigoAccesorio(i), accesorios[i]),
            const _Seccion('SERVICIO Y PRESUPUESTO'),
            if (orden.itemsServicio.isEmpty)
              const Text(
                'Se cotiza después del diagnóstico.',
                style: TextStyle(fontSize: 12, color: _tinta),
              )
            else
              for (final item in orden.itemsServicio)
                _Fila(
                  item.cantidad > 1
                      ? '${item.cantidad} × ${item.servicio?.nombre ?? 'Servicio'}'
                      : (item.servicio?.nombre ?? 'Servicio'),
                  CurrencyFormatter.format(item.subtotal),
                ),
            if (orden.descuento > 0) ...[
              _Fila('Subtotal', CurrencyFormatter.format(orden.subtotal)),
              _Fila('Descuento', '- ${CurrencyFormatter.format(orden.descuento)}'),
            ],
            _Fila('Total', CurrencyFormatter.format(orden.total)),
            if (orden.totalPagado > 0)
              _Fila('Pagado', '- ${CurrencyFormatter.format(orden.totalPagado)}'),
            _Fila(
              orden.saldoPendiente < -0.009 ? 'A FAVOR' : 'SALDO',
              CurrencyFormatter.format(orden.saldoPendiente.abs()),
              negrita: true,
            ),
            if ((orden.observaciones ?? '').trim().isNotEmpty) ...[
              const _Seccion('OBSERVACIONES'),
              Text(
                orden.observaciones!.trim(),
                style: const TextStyle(fontSize: 12, height: 1.4, color: _tinta),
              ),
            ],
            const _Guiones(),
            if (a.listaTerminos.isNotEmpty) ...[
              const _Seccion('TÉRMINOS Y CONDICIONES'),
              Text(
                a.listaTerminos.map((t) => '• $t').join('\n'),
                style: const TextStyle(fontSize: 10, height: 1.45, color: _tinta2),
              ),
            ],
            if (a.mostrarFirma) ...[
              const SizedBox(height: 28),
              Center(child: Container(width: 180, height: 1, color: _tinta)),
              const SizedBox(height: 4),
              const Text(
                'Firma del cliente',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, color: _tinta2),
              ),
            ],
            if (a.lineasPie.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (var i = 0; i < a.lineasPie.length; i++)
                Text(
                  a.lineasPie[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: i == 0 ? 11 : 10.5,
                    fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w400,
                    color: i == 0 ? _tinta : _tinta2,
                  ),
                ),
            ],
            if (stickers.isNotEmpty) ...[
              const SizedBox(height: 14),
              const _Guiones(),
              const Text(
                'STICKERS DEL EQUIPO Y ACCESORIOS',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _tinta),
              ),
              const Text(
                'Recortar por la línea punteada y pegar en cada pieza',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, color: _tinta2),
              ),
              const SizedBox(height: 10),
              if (a.stickerCompacto)
                for (var i = 0; i < stickers.length; i += 2) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: StickerImpreso(item: stickers[i], compacto: true, tamanoQr: 46)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: i + 1 < stickers.length
                            ? StickerImpreso(item: stickers[i + 1], compacto: true, tamanoQr: 46)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  const _Guiones(),
                ]
              else
                for (final item in stickers) ...[
                  StickerImpreso(item: item, compacto: false, tamanoQr: 76, conLogo: false),
                  const _Guiones(),
                ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Un sticker tal como sale impreso: siempre negro sobre blanco, también en
/// el tema oscuro, porque representa el papel. Compacto lleva sólo el QR, el
/// número de orden y el código; completo, además la descripción y el cliente.
class StickerImpreso extends StatelessWidget {
  final StickerItem item;
  final bool compacto;
  final double tamanoQr;
  final bool conLogo;

  const StickerImpreso({
    super.key,
    required this.item,
    required this.compacto,
    this.tamanoQr = 84,
    this.conLogo = true,
  });

  @override
  Widget build(BuildContext context) {
    final etiqueta = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: _tinta, borderRadius: BorderRadius.circular(4)),
      child: Text(
        item.codigo,
        style: TextStyle(
          fontSize: compacto ? 9.5 : 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: Colors.white,
        ),
      ),
    );

    return Container(
      padding: EdgeInsets.all(compacto ? 6 : 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(compacto ? 6 : 10),
        border: Border.all(color: _tinta, width: 1.2),
      ),
      child: Row(
        children: [
          Icon(Icons.qr_code_2_rounded, size: tamanoQr, color: _tinta),
          SizedBox(width: compacto ? 6 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!compacto && conLogo) ...[
                  Image.asset(
                    AppConstants.logoImpresionAsset,
                    height: 22,
                    filterQuality: FilterQuality.medium,
                    semanticLabel: 'TecrobSys',
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 4),
                ],
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    item.ordenCodigo,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: compacto ? 14 : 18,
                      fontWeight: FontWeight.w700,
                      color: _tinta,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                etiqueta,
                if (!compacto) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.subtitulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _tinta),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.clienteNombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                  ),
                  Text(
                    [
                      item.fecha,
                      if ((item.clienteTelefono ?? '').trim().isNotEmpty) item.clienteTelefono!.trim(),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Guiones extends StatelessWidget {
  const _Guiones();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: LineaPunteada(color: Color(0xFF9CA3AF)),
    );
  }
}

class _Seccion extends StatelessWidget {
  final String texto;

  const _Seccion(this.texto);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 5),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: Color(0xFF6B7280),
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final bool negrita;

  const _Fila(this.etiqueta, this.valor, {this.negrita = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: TextStyle(
              fontSize: 12,
              fontWeight: negrita ? FontWeight.w700 : FontWeight.w400,
              color: negrita ? _tinta : _tinta2,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              valor,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: negrita ? 14 : 12,
                fontWeight: FontWeight.w700,
                color: _tinta,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
