/// Marcas y líneas de modelo más comunes en el taller, por tipo de equipo.
///
/// Sirven de sugerencia en la recepción: el técnico elige de la lista en vez
/// de escribir, pero el campo sigue aceptando cualquier texto, porque siempre
/// llega alguna marca que no está aquí. Para agregar una marca o un modelo
/// basta con sumarlo a estas listas; no hay nada que tocar en la base.
class CatalogoEquipos {
  CatalogoEquipos._();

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
