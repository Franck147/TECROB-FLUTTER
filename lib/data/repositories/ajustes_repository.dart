import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/offline/servicio_offline.dart';
import '../models/ajustes_ticket_model.dart';

/// Ajustes del taller guardados en la base (tabla `ajustes_taller`). Por
/// ahora sólo los del ticket y los stickers.
///
/// Los lee cualquier técnico; sólo un administrador los guarda (lo exige la
/// base con sus políticas, ver db/12_ajustes_ticket.sql).
class AjustesRepository {
  final SupabaseClient _supabase;
  final ServicioOffline _offline;

  static const _tabla = 'ajustes_taller';
  static const _claveTicket = 'ticket';

  AjustesRepository(SupabaseClient supabase, [ServicioOffline? offline])
      : _supabase = supabase,
        _offline = offline ?? ServicioOffline(supabase: supabase);

  /// Los ajustes del ticket. Sin fila guardada devuelve los de fábrica; sin
  /// conexión, los de la copia local.
  Future<AjustesTicket> leerTicket() {
    return _offline.leer(
      remoto: () async {
        final fila = await _supabase
            .from(_tabla)
            .select('valor')
            .eq('clave', _claveTicket)
            .maybeSingle()
            .retry(enabled: false);
        final valor = fila?['valor'];
        final datos = valor is Map ? Map<String, dynamic>.from(valor) : null;
        await _offline.guardarCopia(CopiaLocal.ajustesTicket, datos);
        return AjustesTicket.fromJson(datos);
      },
      local: () async {
        final copia = await _offline.leerCopia(CopiaLocal.ajustesTicket);
        return copia is Map ? AjustesTicket.fromJson(Map<String, dynamic>.from(copia)) : null;
      },
    );
  }

  /// Guarda los ajustes del ticket. Necesita internet: es un cambio que
  /// afecta a todos los equipos y no conviene dejarlo en cola.
  Future<void> guardarTicket(AjustesTicket ajustes) {
    return _offline.soloEnLinea(() async {
      await _supabase.from(_tabla).upsert({
        'clave': _claveTicket,
        'valor': ajustes.toJson(),
      });
      await _offline.guardarCopia(CopiaLocal.ajustesTicket, ajustes.toJson());
    });
  }
}
