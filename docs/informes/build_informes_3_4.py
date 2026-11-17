from docx import Document
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.section import WD_SECTION
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_CELL_VERTICAL_ALIGNMENT

import os

# El script vive en docs/informes: el informe se guarda a su lado y el logo
# se busca desde la raíz del proyecto, sin importar desde dónde se ejecute.
AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(os.path.dirname(AQUI))
OUT = os.path.join(AQUI, 'Informe_3_y_4_TecrobSys.docx')

def shade(cell, color='EAF0FF'):
    tcPr = cell._tc.get_or_add_tcPr(); shd = OxmlElement('w:shd'); shd.set(qn('w:fill'), color); tcPr.append(shd)
def border(cell, color='D9D9D9'):
    tcPr = cell._tc.get_or_add_tcPr(); b = OxmlElement('w:tcBorders')
    for side in ('top','left','bottom','right'):
        e=OxmlElement(f'w:{side}'); e.set(qn('w:val'),'single'); e.set(qn('w:sz'),'6'); e.set(qn('w:color'),color); b.append(e)
    tcPr.append(b)
def add_caption(doc, num, title):
    p=doc.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.CENTER
    r=p.add_run(f'Figura {num}. {title}'); r.italic=True; r.font.size=Pt(9)
    t=doc.add_table(rows=1, cols=1); t.alignment=WD_TABLE_ALIGNMENT.CENTER
    c=t.cell(0,0); shade(c); border(c); c.vertical_alignment=WD_CELL_VERTICAL_ALIGNMENT.CENTER
    p=c.paragraphs[0]; p.alignment=WD_ALIGN_PARAGRAPH.CENTER
    r=p.add_run('EVIDENCIA VISUAL CAPTURADA DURANTE LA EJECUCIÓN DE TECROBSYS'); r.bold=True; r.font.size=Pt(10); r.font.color.rgb=RGBColor(35,82,180)
    doc.add_paragraph('Nota. Captura obtenida de la ejecución local del sistema TecrobSys.').runs[0].italic=True
def heading(doc, text, level=1):
    p=doc.add_heading(text, level=level); p.paragraph_format.space_before=Pt(14); p.paragraph_format.space_after=Pt(7)
    for r in p.runs: r.font.color.rgb=RGBColor(0,0,0)
def para(doc, text):
    p=doc.add_paragraph(text); p.paragraph_format.line_spacing=1.15; p.paragraph_format.space_after=Pt(6); return p

doc=Document(); sec=doc.sections[0]; sec.top_margin=Inches(.75); sec.bottom_margin=Inches(.75); sec.left_margin=Inches(.85); sec.right_margin=Inches(.85)
styles=doc.styles
styles['Normal'].font.name='Arial'; styles['Normal']._element.rPr.rFonts.set(qn('w:hAnsi'),'Arial'); styles['Normal'].font.size=Pt(10.5)

p=doc.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.CENTER
p.add_run('SERVICIO NACIONAL DE ADIESTRAMIENTO EN TRABAJO INDUSTRIAL').bold=True
p=doc.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.CENTER
p.add_run('FORMACIÓN PROFESIONAL DUAL').bold=True
doc.add_paragraph('')
try:
    p=doc.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.CENTER; p.add_run().add_picture(os.path.join(RAIZ, 'assets', 'images', 'logo_tecrobsys.png'), width=Inches(2.3))
except Exception: pass
p=doc.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.CENTER
r=p.add_run('INFORME DE FORMACIÓN PRÁCTICA EN EMPRESA'); r.bold=True; r.font.size=Pt(18)
p=doc.add_paragraph(); p.alignment=WD_ALIGN_PARAGRAPH.CENTER
r=p.add_run('INFORMES 3 Y 4 - IMPLEMENTACIÓN Y MÓDULOS OPERATIVOS DE TECROBSYS'); r.bold=True; r.font.size=Pt(13)
for x in ['Estudiante: Bautista Cisneros, Franck Adler','Carrera: Ingeniería de Software con Inteligencia Artificial','Empresa: Multiservicios Tecrob Sys E.I.R.L.','Periodo: Formación Profesional Dual 2026']:
    p=doc.add_paragraph(x); p.alignment=WD_ALIGN_PARAGRAPH.CENTER
doc.add_page_break()

heading(doc,'Informe 3 Preparación técnica y base de la aplicación')
para(doc,'Tarea más significativa: preparación del entorno de desarrollo e implementación de la base técnica del sistema TecrobSys. Se seleccionó esta tarea porque establece los componentes que permiten digitalizar el ciclo de vida de las órdenes de servicio y responde directamente a las causas prioritarias identificadas en el Informe 2: registro manual repetitivo, falta de trazabilidad y ausencia de control de saldos.')
heading(doc,'1. Objetivo',2)
para(doc,'Preparar y validar el entorno Flutter, estructurar la aplicación TecrobSys e integrar la autenticación, la interfaz visual, la conexión con Supabase y la administración de técnicos y roles.')
heading(doc,'2. Actividades desarrolladas',2)
for x in ['Instalación manual de Flutter 3.47.9 y Dart 3.13.7, configuración de la variable PATH y validación con flutter doctor.','Resolución de dependencias: supabase_flutter, flutter_riverpod, dio, pdf, printing, share_plus, intl y google_fonts.','Organización del código en lib/core, lib/data y lib/presentation para separar constantes, servicios, repositorios, modelos, proveedores, pantallas y widgets.','Implementación de tema claro, oscuro y del sistema; componentes visuales reutilizables y navegación principal.','Autenticación con Supabase, perfiles de usuario y roles de administrador y técnico.','Configuración de técnicos del taller y preparación de impresión de stickers/tickets.']:
    doc.add_paragraph(x, style='List Bullet')
add_caption(doc,1,'Pantalla de acceso con selector de rol, credenciales y recuperación de contraseña.')
add_caption(doc,2,'Panel principal con indicadores de órdenes activas, listas para entregar, diagnósticos e ingresos.')
add_caption(doc,3,'Configuración del taller: perfil administrador, modos de apariencia y acceso a módulos de administración.')
add_caption(doc,4,'Gestión de técnicos con perfiles diferenciados de administrador y técnico.')
heading(doc,'3. Estructura técnica',2)
t=doc.add_table(rows=1, cols=2); t.alignment=WD_TABLE_ALIGNMENT.CENTER; t.style='Table Grid'
for i,v in enumerate(['Componente','Responsabilidad']): t.cell(0,i).text=v; shade(t.cell(0,i),'1F4E78')
for row in [('core','Constantes, tema, utilidades y servicios comunes.'),('data','Modelos y repositorios para Supabase.'),('presentation','Pantallas, widgets y providers de Riverpod.'),('db','Esquema SQL, seguridad RLS, técnicos y datos de prueba.')]:
    cells=t.add_row().cells; cells[0].text=row[0]; cells[1].text=row[1]
heading(doc,'4. Resultados y recomendaciones',2)
para(doc,'Se obtuvo una base funcional para ejecutar TecrobSys en Chrome y administrar las credenciales, los roles y la apariencia de la aplicación. Se recomienda mantener las credenciales y claves de Supabase fuera del repositorio público, controlar los permisos mediante políticas RLS y realizar pruebas de cada rol antes del despliegue.')

doc.add_page_break(); heading(doc,'Informe 4 Desarrollo de módulos operativos')
para(doc,'Tarea más significativa: implementación de los módulos que permiten registrar clientes, mantener el catálogo de servicios y crear órdenes de servicio mediante un asistente por pasos. Esta tarea transforma el proceso manual diagnosticado en el Informe 2 en un flujo digital trazable.')
heading(doc,'1. Objetivo',2)
para(doc,'Desarrollar y verificar las funciones operativas de TecrobSys para registrar información del cliente, administrar servicios y generar órdenes con los datos del equipo, accesorios y trabajos solicitados.')
heading(doc,'2. Actividades desarrolladas',2)
for x in ['Implementación del módulo de clientes con búsqueda por nombre, celular o DNI y formulario de registro.','Implementación del catálogo de servicios con categorías, precios base y consulta rápida.','Construcción del asistente de nueva orden: cliente, equipo, accesorios y servicios.','Registro del diagnóstico, adelantos, estados y condiciones de entrega.','Listado de órdenes con filtros por estado y visualización de órdenes activas, listas, entregadas, canceladas y sin reparación.','Pruebas de flujo de órdenes, pagos, localización, búsqueda DNI y formato monetario.']:
    doc.add_paragraph(x, style='List Bullet')
add_caption(doc,5,'Catálogo de servicios con categorías y precios de referencia.')
add_caption(doc,6,'Formulario de nuevo cliente con datos de contacto y validación de DNI.')
add_caption(doc,7,'Asistente de nueva orden: paso 1 de 4 para la identificación del cliente.')
heading(doc,'3. Proceso operativo implementado',2)
for n,x in enumerate(['Registrar o localizar al cliente mediante DNI, nombre o celular.','Ingresar la marca, modelo, serie y falla reportada del equipo.','Registrar los accesorios recibidos para preservar la trazabilidad.','Seleccionar servicios, presupuesto o adelanto y confirmar la orden.','Actualizar el estado de la orden y consultar los indicadores del panel.'],1):
    para(doc,f'{n}. {x}')
heading(doc,'4. Resultados y recomendaciones',2)
para(doc,'La aplicación permite sustituir el registro disperso en talonarios por un flujo estructurado y consultable. La trazabilidad de clientes, equipos, accesorios, servicios, pagos y estados reduce el riesgo de extravíos, cobros incompletos y consultas repetitivas. Se recomienda continuar con pruebas de aceptación junto al personal de mostrador y comparar el tiempo de recepción con la línea base de 14.5 minutos registrada en el Informe 2.')
heading(doc,'Seguridad e higiene',2)
para(doc,'Durante el desarrollo se aplicaron pausas activas y la regla 20-20-20 para prevenir fatiga visual. Para el uso de la aplicación en taller se recomienda mantener el área de recepción despejada, proteger las credenciales de acceso y realizar copias de seguridad periódicas de la base de datos.')

sec=doc.sections[0]; footer=sec.footer.paragraphs[0]; footer.alignment=WD_ALIGN_PARAGRAPH.CENTER; footer.add_run('TecrobSys - Informes 3 y 4')
doc.save(OUT)
print(OUT)
