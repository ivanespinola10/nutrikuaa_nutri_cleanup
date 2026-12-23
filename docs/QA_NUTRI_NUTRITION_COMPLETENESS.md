# Nutri: integridad nutricional — candidato, etapa 1

Distinguir vacío (sin alimentos), desconocido (sin valores), parcial (subtotal conocido) y completo. El cero explícito válido no equivale a un dato faltante. Un nutriente negativo, no finito, duplicado o con unidad incompatible para los códigos conocidos se considera desconocido; no se imputa ni convierte automáticamente.

La cobertura cuenta contribuciones de alimentos con gramos positivos y se conserva al sumar y escalar recetas, porciones y planes. No es un porcentaje de masa ni una medida de exactitud clínica. Los valores de origen no se reescriben. No hay migración de SQLite.

El validador Nutri IA bloquea la comparación energética o de macronutrientes con meta cuando la composición es incompleta. No cambia metas clínicas ni tolerancias existentes. El método numérico heredado value() conserva su comportamiento para consumidores anteriores; no debe usarse como prueba de completitud. Por tanto, **la interfaz, los informes PDF, la selección del asistente y la auditoría de importadores todavía requieren adaptación** antes de cerrar N/D. No activar producción ni pacientes reales.

Pruebas candidatas: cero explícito, vacío, desconocido, subtotal parcial, escala, unidades incompatibles, valores inválidos y objetivo proteico aparentemente cumplido con datos incompletos. Ejecutar CI completo y validar con fixtures sintéticos. Próxima etapa: mostrar N/D y subtotales identificados en recetas, planificador, asistente y PDF, sin indicadores engañosos de cumplimiento.


## Etapa 2: presentación y comparación

- Recetas, resumen semanal, tarjeta diaria, borrador Nutri IA y PDF utilizan el formateador común: '-' (vacío), 'N/D' (desconocido), subtotal con marca 'parcial' o valor completo, incluido cero explícito. El texto parcial está localizado ES/EN/PT.
- Las barras de objetivos se muestran solo con valores completos. Antes de generar un PDF se avisa si falta composición de algún macronutriente o nutriente con objetivo positivo; no se interpreta un subtotal como cumplimiento. El profesional puede revisar o continuar a vista previa. El PDF con resumen nutricional marca los subtotales.
- Nutri IA excluye candidatos sin energía positiva o macronutrientes básicos completos y evita reescalar usando subtotales incompletos. Revisar que el catálogo siga proporcionando suficiente variedad.
- Añadida prueba del formateador. CI y revisión visual de PDF con datos sintéticos pendientes. La pantalla histórica NutriWorkspacePage no forma parte del shell comercial; no se modificó en esta etapa.
- Auditoría pendiente: el importador de CSV/XLSX conserva opcionales vacíos como ausentes, pero su parser elimina sufijos de unidad y caracteres no numéricos; revisar rechazos/conversiones explícitas para impedir interpretaciones erróneas de unidades o calificadores (por ejemplo mg frente a g o <0.1). Revisar también procedencia y datos ausentes del catálogo USDA, así como las rutas legadas y respaldos. No marcar el gate nutricional completo hasta cerrar estos puntos.

## Etapa 3: importación profesional

Parser estricto: acepta números simples con coma o punto decimal, notación científica y sufijo compatible con la unidad de la columna. No elimina texto, signos de desigualdad, rangos o porcentajes; no convierte unidades automáticamente. Los campos básicos inválidos rechazan la fila; opcionales inválidos quedan ausentes con aviso limitado en la previsualización. Encabezados canónicos explícitos y duplicados o unidades incompatibles reconocibles se validan. Fórmulas y fechas XLSX no se interpretan como nutrientes. La base de referencia sigue siendo por 100 g, salvo porción en gramos. Los encabezados sin unidad conservan la convención documentada; el profesional debe comprobar la fuente y la base de cálculo. Se corrigen códigos de macros en la vista previa. Tres pruebas añadidas. Pendiente: CI, fixture XLSX, auditoría del catálogo oficial y restauración legada; no modifica datos existentes.
