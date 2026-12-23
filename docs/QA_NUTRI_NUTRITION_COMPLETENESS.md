# Nutri: integridad nutricional — candidato, etapa 1

Distinguir vacío (sin alimentos), desconocido (sin valores), parcial (subtotal conocido) y completo. El cero explícito válido no equivale a un dato faltante. Un nutriente negativo, no finito, duplicado o con unidad incompatible para los códigos conocidos se considera desconocido; no se imputa ni convierte automáticamente.

La cobertura cuenta contribuciones de alimentos con gramos positivos y se conserva al sumar y escalar recetas, porciones y planes. No es un porcentaje de masa ni una medida de exactitud clínica. Los valores de origen no se reescriben. No hay migración de SQLite.

El validador Nutri IA bloquea la comparación energética o de macronutrientes con meta cuando la composición es incompleta. No cambia metas clínicas ni tolerancias existentes. El método numérico heredado value() conserva su comportamiento para consumidores anteriores; no debe usarse como prueba de completitud. Por tanto, **la interfaz, los informes PDF, la selección del asistente y la auditoría de importadores todavía requieren adaptación** antes de cerrar N/D. No activar producción ni pacientes reales.

Pruebas candidatas: cero explícito, vacío, desconocido, subtotal parcial, escala, unidades incompatibles, valores inválidos y objetivo proteico aparentemente cumplido con datos incompletos. Ejecutar CI completo y validar con fixtures sintéticos. Próxima etapa: mostrar N/D y subtotales identificados en recetas, planificador, asistente y PDF, sin indicadores engañosos de cumplimiento.
