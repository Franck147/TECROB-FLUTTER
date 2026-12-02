/// Marcas y líneas de modelo más comunes en el taller, por tipo de equipo.
///
/// Sirven de sugerencia en la recepción: el técnico elige de la lista en vez
/// de escribir, pero el campo sigue aceptando cualquier texto, porque siempre
/// llega alguna marca que no está aquí. Para agregar una marca o un modelo
/// basta con sumarlo a estas listas; no hay nada que tocar en la base.
class CatalogoEquipos {
  CatalogoEquipos._();

  /// Fallas más comunes reportadas por el cliente para cada tipo de equipo.
  static List<String> fallasComunes(String tipo) =>
      _fallasComunes[tipo.toLowerCase()] ?? _fallasComunes['otro']!;

  static const Map<String, List<String>> _fallasComunes = {
    'laptop': [
      'No enciende',
      'No da video',
      'Lenta / se congela',
      'Pantalla rota o con líneas',
      'Teclado falla',
      'No carga / batería dañada',
      'Se recalienta / se apaga',
      'Bisagra o carcasa rota',
      'No inicia Windows / virus',
      'Sin audio o Wi-Fi',
    ],
    'computadora': [
      'No enciende',
      'No da video',
      'Se reinicia o apaga sola',
      'Lenta / se congela',
      'Pantalla azul / error de Windows',
      'Fuente de poder dañada',
      'Disco duro / SSD falla',
      'Se recalienta',
      'No detecta periféricos o red',
    ],
    'impresora': [
      'Cabezal tapado o dañado',
      'Imprime con rayas o borroso',
      'No imprime en color / negro',
      'Atasco de papel',
      'No jala el papel',
      'Almohadillas llenas / requiere reset',
      'Error de tintas o tóner',
      'No enciende',
      'No conecta Wi-Fi o USB',
      'Mancha las hojas',
    ],
    'fotocopiadora': [
      'Atasco de papel',
      'Copias con rayas o manchas',
      'Copias borrosas o claras',
      'Error de fusor',
      'Error de tóner / cilindro',
      'No jala papel de bandeja',
      'Código de error en pantalla',
      'Escáner no funciona',
    ],
    'tablet': [
      'Pantalla / táctil roto',
      'No carga / puerto dañado',
      'No enciende',
      'Batería se descarga rápido',
      'Lenta / se queda en logo',
      'Sin sonido o micrófono',
    ],
    'celular': [
      'Pantalla rota / sin imagen',
      'Táctil no responde',
      'No carga / pin de carga dañado',
      'Batería inflada o dura poco',
      'No enciende',
      'Mojado / humedad',
      'Sin señal o Wi-Fi',
      'Cámara o audio falla',
      'Se queda en el logo',
    ],
    'parlante': [
      'No carga / puerto dañado',
      'No enciende',
      'Sonido distorsionado / gangoso',
      'No conecta Bluetooth',
      'Batería dura poco',
      'Sin audio en un canal',
    ],
    'otro': [
      'No enciende',
      'No carga',
      'Falla intermitente',
      'Mantenimiento general',
    ],
  };

  /// Indica si un servicio del catálogo aplica al [tipoEquipo] recibido.
  ///
  /// Si el servicio tiene [tipoEquipoServicio] definido (por ejemplo `'impresora'`
  /// o `'laptop,computadora'`), respeta ese valor. Si no lo tiene (servicios
  /// antiguos sin columna o creados para todos), clasifica por palabras clave y
  /// deja pasar servicios universales como diagnóstico o mantenimiento general.
  static bool servicioAplicaA({
    required String nombre,
    String? descripcion,
    String? categoria,
    String? tipoEquipoServicio,
    required String tipoEquipo,
  }) {
    final tipo = tipoEquipo.trim().toLowerCase();
    if (tipo.isEmpty || tipo == 'otro') return true;

    final asignado = tipoEquipoServicio?.trim().toLowerCase() ?? '';
    if (asignado.isNotEmpty) {
      if (asignado == 'todos') return true;
      final tipos = asignado.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty);
      return tipos.contains(tipo);
    }

    final texto = _normalizar('$nombre ${descripcion ?? ''}');
    final tiposCoincidentes = <String>{};

    for (final entrada in _palabrasClaveServicio.entries) {
      if (entrada.value.any((kw) => _contienePalabra(texto, kw))) {
        tiposCoincidentes.add(entrada.key);
      }
    }

    if (tiposCoincidentes.isNotEmpty) {
      return tiposCoincidentes.contains(tipo);
    }

    if ((categoria ?? '').toLowerCase() == 'software') {
      return const {'laptop', 'computadora', 'tablet', 'celular'}.contains(tipo);
    }

    // Servicios generales sin palabras específicas (ej. "Diagnóstico general",
    // "Mantenimiento preventivo") aplican a cualquier equipo.
    return true;
  }

  static String _normalizar(String texto) {
    return texto
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n');
  }

  static bool _contienePalabra(String texto, String palabra) {
    if (palabra.length <= 3 && !palabra.contains(' ')) {
      return RegExp('\\b${RegExp.escape(palabra)}\\b').hasMatch(texto);
    }
    return texto.contains(palabra);
  }

  static const Map<String, List<String>> _palabrasClaveServicio = {
    'impresora': [
      'cabezal', 'cabezales', 'almohadilla', 'tinta', 'inyector', 'rodillo',
      'atasco', 'papel', 'toner', 'fusor', 'cartucho', 'reset', 'impresora',
      'ecotank', 'purga', 'manguera', 'sistema continuo', 'bandeja', 'escaner',
      'laser',
    ],
    'fotocopiadora': [
      'fotocopiadora', 'copiadora', 'toner', 'fusor', 'cilindro', 'drum',
      'revelador', 'rodillo', 'atasco', 'papel', 'bandeja', 'escaner',
      'unidad de imagen', 'cuchilla', 'faja',
    ],
    'laptop': [
      'laptop', 'portatil', 'teclado', 'pantalla', 'bisagra', 'bateria',
      'cargador', 'jack', 'pin de carga', 'touchpad', 'flex', 'ventilador',
      'cooler', 'pasta termica', 'ram', 'ssd', 'hdd', 'disco', 'm.2', 'nvme',
      'windows', 'sistema operativo', 'instalacion de sistema', 'formateo',
      'office', 'antivirus', 'driver', 'respaldo', 'backup',
      'recuperacion de datos', 'placa madre', 'reballing', 'bios',
    ],
    'computadora': [
      'pc', 'computadora', 'escritorio', 'fuente de poder', 'fuente',
      'gabinete', 'case', 'placa madre', 'motherboard', 'procesador', 'cpu',
      'tarjeta de video', 'gpu', 'ram', 'ssd', 'hdd', 'disco', 'm.2', 'nvme',
      'cooler', 'pasta termica', 'windows', 'sistema operativo',
      'instalacion de sistema', 'formateo', 'office', 'antivirus', 'driver',
      'respaldo', 'backup', 'recuperacion de datos', 'ensamblaje', 'armado',
      'bios', 'monitor', 'teclado',
    ],
    'tablet': [
      'tablet', 'ipad', 'pantalla', 'tactil', 'glass', 'vidrio', 'bateria',
      'pin de carga', 'puerto de carga', 'boton', 'flasheo', 'frp', 'camara',
      'microfono',
    ],
    'celular': [
      'celular', 'telefono', 'movil', 'iphone', 'android', 'pantalla',
      'modulo', 'display', 'tactil', 'glass', 'bateria', 'pin de carga',
      'puerto de carga', 'zocalo', 'camara', 'microfono', 'auricular',
      'altavoz', 'senal', 'imei', 'flasheo', 'desbloqueo', 'frp',
      'bano quimico',
    ],
    'parlante': [
      'parlante', 'altavoz', 'bocina', 'woofer', 'tweeter', 'amplificador',
      'bluetooth', 'puerto de carga', 'pin de carga', 'bateria', 'audio',
      'sonido', 'membrana', 'bobina',
    ],
  };

  /// Marcas sugeridas para un tipo de equipo (los mismos valores de
  /// `equipo.tipo`). Lista vacía si el tipo no tiene sugerencias.
  static List<String> marcas(String tipo) => _marcas[tipo.toLowerCase()] ?? const [];

  /// Modelos sugeridos para una marca dentro de un tipo. La marca se compara
  /// sin distinguir mayúsculas, porque el técnico puede haberla escrito a mano.
  static List<String> modelos(String tipo, String marca) {
    final porMarca = _modelos[tipo.toLowerCase()];
    if (porMarca == null) return const [];
    final buscada = marca.trim().toLowerCase();
    if (buscada.isEmpty) return const [];
    for (final entrada in porMarca.entries) {
      if (entrada.key.toLowerCase() == buscada) return entrada.value;
    }
    return const [];
  }

  static const Map<String, List<String>> _marcas = {
    'laptop': [
      'HP', 'Lenovo', 'Dell', 'Asus', 'Acer', 'Apple', 'MSI', 'Samsung',
      'Toshiba', 'Huawei', 'Advance', 'Gigabyte', 'LG', 'Microsoft', 'Sony',
    ],
    'computadora': [
      'HP', 'Lenovo', 'Dell', 'Asus', 'Acer', 'Apple', 'MSI', 'Gigabyte',
      'Advance', 'Ensamblada',
    ],
    'impresora': [
      'Epson', 'HP', 'Canon', 'Brother', 'Samsung', 'Xerox', 'Lexmark',
      'Kyocera', 'Ricoh', 'Zebra', 'Bixolon',
    ],
    'fotocopiadora': [
      'Ricoh', 'Kyocera', 'Konica Minolta', 'Canon', 'Xerox', 'Sharp',
      'Toshiba', 'Brother', 'HP', 'Lexmark',
    ],
    'tablet': [
      'Samsung', 'Apple', 'Lenovo', 'Huawei', 'Xiaomi', 'Honor', 'Amazon',
      'Advance',
    ],
    'celular': [
      'Samsung', 'Apple', 'Xiaomi', 'Motorola', 'Huawei', 'Honor', 'Oppo',
      'Vivo', 'Realme', 'ZTE', 'Tecno', 'Infinix', 'Nokia', 'LG',
    ],
    'parlante': [
      'JBL', 'Sony', 'LG', 'Bose', 'Samsung', 'Panasonic', 'Philips',
      'Micronics',
    ],
  };

  static const Map<String, Map<String, List<String>>> _modelos = {
    'laptop': {
      'HP': [
        'Pavilion 14', 'Pavilion 15', 'Pavilion Gaming 15', 'Victus 15',
        'Victus 16', 'Omen 16', 'Envy x360', 'Spectre x360', 'ProBook 440',
        'ProBook 450', 'EliteBook 840', 'ZBook', '240 G8', '250 G8', '14',
        '15',
      ],
      'Lenovo': [
        'IdeaPad 1', 'IdeaPad 3', 'IdeaPad 5', 'IdeaPad Slim 3',
        'IdeaPad Gaming 3', 'LOQ', 'Legion 5', 'ThinkPad E14', 'ThinkPad L14',
        'ThinkPad T14', 'ThinkBook 14', 'ThinkBook 15', 'Yoga', 'V14', 'V15',
      ],
      'Dell': [
        'Inspiron 14', 'Inspiron 15', 'Vostro 14', 'Vostro 15',
        'Latitude 3420', 'Latitude 5420', 'XPS 13', 'XPS 15', 'G15',
        'Alienware',
      ],
      'Asus': [
        'VivoBook 14', 'VivoBook 15', 'ZenBook 14', 'TUF Gaming F15',
        'TUF Gaming A15', 'ROG Strix', 'ROG Zephyrus', 'ExpertBook', 'X515',
      ],
      'Acer': [
        'Aspire 3', 'Aspire 5', 'Nitro 5', 'Nitro V', 'Swift 3',
        'Predator Helios', 'TravelMate',
      ],
      'Apple': [
        'MacBook Air 13', 'MacBook Air 15', 'MacBook Pro 13', 'MacBook Pro 14',
        'MacBook Pro 16',
      ],
      'MSI': [
        'GF63 Thin', 'Katana 15', 'Cyborg 15', 'Modern 14', 'Modern 15',
        'Prestige 14',
      ],
      'Samsung': ['Galaxy Book', 'Galaxy Book Pro', 'Galaxy Book Go'],
      'Toshiba': ['Satellite', 'Tecra'],
      'Huawei': ['MateBook D14', 'MateBook D15', 'MateBook 14'],
      'Microsoft': ['Surface Laptop', 'Surface Pro'],
      'LG': ['Gram 14', 'Gram 16'],
      'Sony': ['Vaio'],
    },
    'computadora': {
      'HP': [
        'ProDesk 400', 'ProDesk 600', 'EliteDesk 800', 'Pavilion Desktop',
        'All-in-One 22', 'All-in-One 24', 'Omen',
      ],
      'Lenovo': [
        'ThinkCentre M70', 'ThinkCentre Neo', 'IdeaCentre 3',
        'IdeaCentre AIO 3', 'Legion Tower',
      ],
      'Dell': [
        'OptiPlex 3080', 'OptiPlex 5090', 'OptiPlex 7090', 'Vostro Desktop',
        'Inspiron Desktop', 'Inspiron AIO', 'Alienware Aurora',
      ],
      'Asus': ['ExpertCenter', 'AIO V241', 'ROG Strix'],
      'Acer': ['Aspire TC', 'Aspire C24', 'Veriton', 'Nitro 50'],
      'Apple': ['iMac 21.5', 'iMac 24', 'iMac 27', 'Mac mini', 'Mac Studio'],
    },
    'impresora': {
      'Epson': [
        'EcoTank L1250', 'EcoTank L3110', 'EcoTank L3150', 'EcoTank L3210',
        'EcoTank L3250', 'EcoTank L4160', 'EcoTank L4260', 'EcoTank L5190',
        'EcoTank L5290', 'EcoTank L805', 'EcoTank L8050', 'L380', 'L395',
        'TM-T20', 'LX-350', 'FX-890',
      ],
      'HP': [
        'Smart Tank 515', 'Smart Tank 580', 'Smart Tank 720', 'Ink Tank 315',
        'Ink Tank 415', 'DeskJet 2775', 'DeskJet Ink Advantage',
        'LaserJet P1102w', 'LaserJet Pro M15w', 'LaserJet M107w',
        'LaserJet M135w', 'OfficeJet Pro 9010',
      ],
      'Canon': [
        'Pixma G1110', 'Pixma G2110', 'Pixma G2160', 'Pixma G3110',
        'Pixma G3160', 'Pixma G4110', 'Pixma G6010', 'Pixma MG2510',
        'imageCLASS',
      ],
      'Brother': [
        'DCP-T220', 'DCP-T420W', 'DCP-T520W', 'DCP-T720DW', 'MFC-T920DW',
        'HL-1212W', 'HL-L2360DW', 'DCP-L2540DW',
      ],
      'Samsung': ['Xpress M2020W', 'Xpress M2070W', 'ML-2165'],
      'Xerox': ['Phaser 3020', 'WorkCentre 3025', 'B210', 'B215'],
      'Kyocera': ['Ecosys P2040dn', 'Ecosys M2040dn', 'Ecosys P3145dn'],
      'Zebra': ['ZD220', 'ZD230', 'GC420t'],
    },
    'fotocopiadora': {
      'Ricoh': [
        'MP 2014', 'MP 301', 'MP 2555', 'MP 3555', 'MP C2004', 'IM 2702',
        'IM C2000',
      ],
      'Kyocera': [
        'Ecosys M2040dn', 'Ecosys M2135dn', 'Ecosys M3145dn',
        'TASKalfa 2553ci', 'TASKalfa 3212i',
      ],
      'Konica Minolta': ['bizhub 227', 'bizhub 287', 'bizhub C258', 'bizhub C308'],
      'Canon': ['imageRUNNER 2206', 'imageRUNNER 2425', 'imageRUNNER C3226'],
      'Xerox': ['VersaLink B7025', 'WorkCentre 5325', 'AltaLink'],
      'Sharp': ['MX-M265', 'AR-6020', 'MX-3051'],
      'Toshiba': ['e-STUDIO 2303', 'e-STUDIO 2523', 'e-STUDIO 3018'],
    },
    'tablet': {
      'Samsung': [
        'Galaxy Tab A7', 'Galaxy Tab A8', 'Galaxy Tab A9', 'Galaxy Tab A9+',
        'Galaxy Tab S6 Lite', 'Galaxy Tab S9',
      ],
      'Apple': ['iPad 9', 'iPad 10', 'iPad Air', 'iPad Pro 11', 'iPad mini'],
      'Lenovo': ['Tab M8', 'Tab M10', 'Tab M11', 'Tab P11'],
      'Huawei': ['MatePad T10', 'MatePad SE', 'MatePad 11'],
      'Xiaomi': ['Redmi Pad SE', 'Pad 5', 'Pad 6'],
      'Honor': ['Pad X8', 'Pad X9'],
      'Amazon': ['Fire 7', 'Fire HD 8', 'Fire HD 10'],
    },
    'celular': {
      'Samsung': [
        'Galaxy A04', 'Galaxy A14', 'Galaxy A15', 'Galaxy A24', 'Galaxy A34',
        'Galaxy A54', 'Galaxy A55', 'Galaxy S21', 'Galaxy S22', 'Galaxy S23',
        'Galaxy S24',
      ],
      'Apple': [
        'iPhone 8', 'iPhone X', 'iPhone XR', 'iPhone 11', 'iPhone 12',
        'iPhone 13', 'iPhone 14', 'iPhone 15', 'iPhone SE',
      ],
      'Xiaomi': [
        'Redmi 12', 'Redmi 13C', 'Redmi Note 11', 'Redmi Note 12',
        'Redmi Note 13', 'Poco X5', 'Poco X6', 'Poco M5',
      ],
      'Motorola': ['Moto E13', 'Moto G14', 'Moto G24', 'Moto G54', 'Moto G84', 'Edge 40'],
      'Huawei': ['P30 Lite', 'Y9', 'Nova 9', 'Nova 11'],
      'Honor': ['X6', 'X7', 'X8', 'Magic 5 Lite', 'Magic 6 Lite'],
      'Oppo': ['A17', 'A58', 'Reno 7', 'Reno 10'],
      'Vivo': ['Y16', 'Y22', 'Y36', 'V27'],
      'Realme': ['C53', 'C55', '11 Pro'],
      'ZTE': ['Blade A53', 'Blade A72', 'Blade V40'],
    },
    'parlante': {
      'JBL': [
        'Go 3', 'Clip 4', 'Flip 5', 'Flip 6', 'Charge 5', 'Xtreme 3',
        'Boombox 3', 'PartyBox 110', 'PartyBox 310',
      ],
      'Sony': ['SRS-XB13', 'SRS-XB23', 'SRS-XG300', 'MHC-V13'],
      'LG': ['XBOOM Go', 'XBOOM XL5', 'XBOOM XL7'],
      'Bose': ['SoundLink Flex', 'SoundLink Mini', 'SoundLink Revolve'],
    },
  };
}
