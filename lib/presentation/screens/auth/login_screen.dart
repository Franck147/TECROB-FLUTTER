import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/ui_kit.dart';
import '../main/main_layout_screen.dart';

/// Pantalla de acceso, como en el diseño: marca, selector de rol, correo,
/// contraseña y el botón "Ingresar".
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  static const List<String> _roles = ['Administrador', 'Técnico'];
  static const int _indiceAdministrador = 0;

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  /// Técnico por defecto: es la cuenta más común y un administrador también
  /// puede entrar por ahí.
  int _rol = 1;

  /// Cascada de aparición de la marca, el selector, los campos y el botón.
  late final AnimationController _entrada;

  /// Sacudida de los campos cuando las credenciales fallan.
  late final AnimationController _sacudida;

  /// Se activa entre la autenticación correcta y la navegación, para dar
  /// tiempo a que el botón muestre la palomita.
  bool _exito = false;

  @override
  void initState() {
    super.initState();
    _entrada = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();
    _sacudida = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
  }

  @override
  void dispose() {
    _entrada.dispose();
    _sacudida.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _intentarLogin() async {
    if (!_formKey.currentState!.validate()) {
      _sacudida.forward(from: 0);
      HapticFeedback.mediumImpact();
      return;
    }
    FocusScope.of(context).unfocus();

    final ok = await ref.read(authProvider.notifier).login(
          _emailController.text,
          _passwordController.text,
          soloAdministrador: _rol == _indiceAdministrador,
        );

    if (!ok || !mounted) return;

    setState(() => _exito = true);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainLayoutScreen()),
    );
  }

  void _mostrarAyudaContrasena() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Olvidaste tu contraseña?'),
        content: const Text(
          'Pide al administrador del taller que te asigne una contraseña nueva. '
          'Por seguridad, las cuentas del equipo sólo las gestiona el administrador.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  /// Progreso de un tramo de la cascada, normalizado a 0..1 y suavizado.
  double _tramo(double inicio, double fin) {
    return Interval(inicio, fin, curve: Curves.easeOutCubic).transform(_entrada.value);
  }

  /// Envuelve a un hijo en el desvanecido y deslizamiento de su tramo.
  Widget _enCascada(double inicio, double fin, Widget hijo) {
    final t = _tramo(inicio, fin);
    return Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, (1 - t) * 20),
        child: hijo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final bloqueado = authState.isLoading || _exito;

    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.errorMessage != null && next.errorMessage!.isNotEmpty) {
        _sacudida.forward(from: 0);
        HapticFeedback.mediumImpact();
        mostrarAviso(context, next.errorMessage!, esError: true);
      }
    });

    final tonal = AppColors.primarioContenedorOf(context);

    return Scaffold(
      backgroundColor: AppColors.fondoTarjetaOf(context),
      body: Stack(
        children: [
          // Círculos decorativos del diseño.
          AnimatedBuilder(
            animation: _entrada,
            builder: (context, _) {
              final t = _tramo(0.0, 0.8);
              return Stack(
                children: [
                  Positioned(
                    top: -150,
                    right: -140,
                    child: Transform.scale(
                      scale: 0.85 + 0.15 * t,
                      child: Opacity(
                        opacity: t,
                        child: _Circulo(tamano: 360, color: tonal),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 90,
                    left: -60,
                    child: Opacity(
                      opacity: t,
                      child: _Circulo(
                        tamano: 160,
                        color: tonal.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Form(
                    key: _formKey,
                    child: AnimatedBuilder(
                      animation: _entrada,
                      builder: (context, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 32),
                          _enCascada(0.0, 0.55, const _Marca()),
                          const SizedBox(height: 28),
                          _enCascada(
                            0.18,
                            0.68,
                            SelectorSegmentado(
                              opciones: _roles,
                              seleccionado: _rol,
                              onCambio: bloqueado ? (_) {} : (i) => setState(() => _rol = i),
                            ),
                          ),
                          const SizedBox(height: 28),
                          _enCascada(
                            0.3,
                            0.82,
                            _Sacudible(
                              animacion: _sacudida,
                              child: AutofillGroup(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    CustomTextField(
                                      controller: _emailController,
                                      label: 'Correo electrónico',
                                      hint: 'tecnico@tecrobsys.pe',
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      autofillHints: const [AutofillHints.email],
                                      prefixIcon: Icons.mail_outline_rounded,
                                      enabled: !bloqueado,
                                      validator: (val) {
                                        if (val == null || val.trim().isEmpty) {
                                          return 'Ingresa tu correo electrónico';
                                        }
                                        if (!val.contains('@')) {
                                          return 'Correo inválido';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 16),
                                    CustomTextField(
                                      controller: _passwordController,
                                      label: 'Contraseña',
                                      hint: '••••••••',
                                      obscureText: _obscurePassword,
                                      textInputAction: TextInputAction.done,
                                      autofillHints: const [AutofillHints.password],
                                      onFieldSubmitted: (_) => _intentarLogin(),
                                      prefixIcon: Icons.lock_outline_rounded,
                                      enabled: !bloqueado,
                                      suffixIcon: IconButton(
                                        tooltip: _obscurePassword
                                            ? 'Mostrar contraseña'
                                            : 'Ocultar contraseña',
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          setState(() => _obscurePassword = !_obscurePassword);
                                        },
                                      ),
                                      validator: (val) {
                                        if (val == null || val.trim().isEmpty) {
                                          return 'Ingresa tu contraseña';
                                        }
                                        if (val.length < 6) {
                                          return 'La contraseña debe tener al menos 6 caracteres';
                                        }
                                        return null;
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          _enCascada(
                            0.4,
                            0.88,
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _mostrarAyudaContrasena,
                                child: const Text('¿Olvidaste tu contraseña?'),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _enCascada(
                            0.45,
                            0.95,
                            _BotonIngresar(
                              cargando: authState.isLoading,
                              exito: _exito,
                              onPressed: _intentarLogin,
                            ),
                          ),
                          const SizedBox(height: 24),
                          _enCascada(
                            0.6,
                            1.0,
                            Text(
                              'v1.0 · Soporte técnico TecrobSys',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textoMutedOf(context),
                              ),
                            ),
                          ),
                        ],
                      ),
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

/// Logo de la empresa y lema, centrados.
class _Marca extends StatelessWidget {
  const _Marca();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // El logo ya lleva el nombre, así que no se repite en texto. Es la
        // versión sin fondo: la original deja un recuadro blanco sobre los
        // círculos decorativos y en modo oscuro.
        Image.asset(
          AppConstants.logoAsset,
          height: 92,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'TecrobSys',
          // Si el asset falta, la pantalla sigue siendo usable.
          errorBuilder: (_, __, ___) => Text(
            'TecrobSys',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              height: 1.1,
              color: AppColors.textoPrincipalOf(context),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Gestiona órdenes, reparaciones y entregas\ndesde un solo lugar.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            height: 1.45,
            color: AppColors.textoSecundarioOf(context),
          ),
        ),
      ],
    );
  }
}

class _Circulo extends StatelessWidget {
  final double tamano;
  final Color color;

  const _Circulo({required this.tamano, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// Desplaza a su hijo de lado a lado con amplitud decreciente. Señala unas
/// credenciales rechazadas sin depender sólo del aviso.
class _Sacudible extends StatelessWidget {
  final Animation<double> animacion;
  final Widget child;

  const _Sacudible({required this.animacion, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animacion,
      builder: (context, hijo) {
        final t = animacion.value;
        final desplazamiento = math.sin(t * math.pi * 4) * 10 * (1 - t);
        return Transform.translate(
          offset: Offset(desplazamiento, 0),
          child: hijo,
        );
      },
      child: child,
    );
  }
}

/// Botón principal con tres estados: reposo, cargando y éxito.
///
/// Al autenticar correctamente se vuelve verde y muestra una palomita antes
/// de que la pantalla navegue, para que el salto no se sienta abrupto.
class _BotonIngresar extends StatelessWidget {
  final bool cargando;
  final bool exito;
  final VoidCallback onPressed;

  const _BotonIngresar({
    required this.cargando,
    required this.exito,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colorTexto = AppColors.isDark(context) && !exito ? AppColors.onPrimary : Colors.white;

    final Widget contenido;
    if (exito) {
      contenido = Icon(
        Icons.check_rounded,
        key: const ValueKey('exito'),
        color: colorTexto,
        size: 26,
      );
    } else if (cargando) {
      contenido = SizedBox(
        key: const ValueKey('cargando'),
        width: 22,
        height: 22,
        child: CircularProgressIndicator(color: colorTexto, strokeWidth: 2.2),
      );
    } else {
      contenido = Text(
        'Ingresar',
        key: const ValueKey('reposo'),
        style: TextStyle(
          color: colorTexto,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      );
    }

    final fondo = exito ? AppColors.exitoOf(context) : AppColors.primarioOf(context);
    final radio = BorderRadius.circular(AppTheme.radioBoton);

    return AnimatedContainer(
      duration: AppTheme.duracionMedia,
      height: AppTheme.altoBoton,
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: radio,
        boxShadow: [
          BoxShadow(
            color: fondo.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: (cargando || exito) ? null : onPressed,
          borderRadius: radio,
          child: Center(
            child: AnimatedSwitcher(
              duration: AppTheme.duracionMedia,
              transitionBuilder: (hijo, animacion) => ScaleTransition(
                scale: animacion,
                child: FadeTransition(opacity: animacion, child: hijo),
              ),
              child: contenido,
            ),
          ),
        ),
      ),
    );
  }
}
